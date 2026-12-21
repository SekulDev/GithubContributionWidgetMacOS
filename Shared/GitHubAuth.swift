import Foundation

nonisolated struct GitHubTokens: Codable, Sendable {
    let accessToken: String
    let accessTokenExpiresAt: Date?
    let refreshToken: String?
    let refreshTokenExpiresAt: Date?
}

nonisolated struct DeviceCode: Decodable, Sendable {
    let deviceCode: String
    let userCode: String
    let verificationUri: URL
    let expiresIn: Int
    let interval: Int
}

nonisolated enum GitHubAuthError: LocalizedError, Equatable {
    case missingClientID
    case codeExpired
    case accessDenied
    case badRefreshToken
    case unauthorized
    case rejected(String)

    var errorDescription: String? {
        switch self {
        case .missingClientID:
            "This build has no GitHub App client ID. See the README to configure it."
        case .codeExpired:
            "The code expired before it was used. Please try again."
        case .accessDenied:
            "The authorization request was declined on GitHub."
        case .badRefreshToken, .unauthorized:
            "GitHub no longer accepts this sign-in."
        case .rejected(let reason):
            "GitHub rejected the request: \(reason)"
        }
    }
}

nonisolated enum GitHubAuth {
    static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 30
        return URLSession(configuration: configuration)
    }()

    static func requestDeviceCode() async throws -> DeviceCode {
        guard !Config.githubClientID.isEmpty else {
            throw GitHubAuthError.missingClientID
        }
        do {
            return try await post("login/device/code", [:])
        } catch let error as OAuthErrorResponse {
            throw error.asAuthError
        }
    }

    static func waitForAuthorization(_ code: DeviceCode) async throws
        -> GitHubTokens
    {
        let deadline = Date(timeIntervalSinceNow: TimeInterval(code.expiresIn))
        var interval = code.interval

        while Date() < deadline {
            try await Task.sleep(for: .seconds(interval))
            do {
                return try await requestTokens([
                    "grant_type":
                        "urn:ietf:params:oauth:grant-type:device_code",
                    "device_code": code.deviceCode,
                ])
            } catch let error as OAuthErrorResponse {
                switch error.error {
                case "authorization_pending": continue
                case "slow_down": interval = error.interval ?? interval + 5
                case "expired_token": throw GitHubAuthError.codeExpired
                case "access_denied": throw GitHubAuthError.accessDenied
                default: throw error.asAuthError
                }
            } catch is URLError {
                try Task.checkCancellation()
            }
        }
        throw GitHubAuthError.codeExpired
    }

    static func refresh(_ refreshToken: String) async throws -> GitHubTokens {
        do {
            return try await requestTokens([
                "grant_type": "refresh_token",
                "refresh_token": refreshToken,
            ])
        } catch let error as OAuthErrorResponse {
            switch error.error {
            case "bad_refresh_token", "incorrect_client_credentials":
                throw GitHubAuthError.badRefreshToken
            default: throw error.asAuthError
            }
        }
    }

    static func fetchAccount(accessToken: String) async throws -> GitHubAccount
    {
        var request = URLRequest(
            url: URL(string: "https://api.github.com/user")!
        )
        request.setValue(
            "Bearer \(accessToken)",
            forHTTPHeaderField: "Authorization"
        )
        let (data, response) = try await session.data(for: request)
        try validate(response)

        struct User: Decodable {
            let id: Int
            let login: String
            let name: String?
            let avatarUrl: URL?
        }
        let user = try decoder.decode(User.self, from: data)
        return GitHubAccount(
            id: String(user.id),
            login: user.login,
            name: user.name,
            avatarURL: user.avatarUrl
        )
    }

    static func validate(_ response: URLResponse) throws {
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 401 { throw GitHubAuthError.unauthorized }
        guard (200..<300).contains(status) else {
            throw URLError(.badServerResponse)
        }
    }

    private struct OAuthErrorResponse: Decodable, Error {
        let error: String
        let errorDescription: String?
        let interval: Int?

        var asAuthError: GitHubAuthError {
            .rejected(errorDescription ?? error)
        }
    }

    private struct TokenResponse: Decodable {
        let accessToken: String
        let expiresIn: Int?
        let refreshToken: String?
        let refreshTokenExpiresIn: Int?
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }

    private static func requestTokens(_ parameters: [String: String])
        async throws -> GitHubTokens
    {
        let requestedAt = Date()
        let response: TokenResponse = try await post(
            "login/oauth/access_token",
            parameters
        )
        return GitHubTokens(
            accessToken: response.accessToken,
            accessTokenExpiresAt: response.expiresIn.map {
                requestedAt.addingTimeInterval(TimeInterval($0))
            },
            refreshToken: response.refreshToken,
            refreshTokenExpiresAt: response.refreshTokenExpiresIn.map {
                requestedAt.addingTimeInterval(TimeInterval($0))
            }
        )
    }

    private static func post<Response: Decodable>(
        _ path: String,
        _ parameters: [String: String]
    ) async throws -> Response {
        var form = URLComponents()
        form.queryItems = [
            URLQueryItem(name: "client_id", value: Config.githubClientID)
        ]
        form.queryItems! += parameters.map {
            URLQueryItem(name: $0.key, value: $0.value)
        }

        var request = URLRequest(url: URL(string: "https://github.com/\(path)")!)
        request.httpMethod = "POST"
        request.httpBody = form.percentEncodedQuery.map { Data($0.utf8) }
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(
            "application/x-www-form-urlencoded",
            forHTTPHeaderField: "Content-Type"
        )

        let (data, response) = try await session.data(for: request)
        if let error = try? decoder.decode(OAuthErrorResponse.self, from: data)
        {
            throw error
        }
        try validate(response)
        return try decoder.decode(Response.self, from: data)
    }
}
