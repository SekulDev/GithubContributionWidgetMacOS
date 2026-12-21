import Foundation

nonisolated struct OAuthTokens: Codable, Sendable {
    let accessToken: String
    let accessTokenExpiresAt: Date?
    let refreshToken: String?
    let refreshTokenExpiresAt: Date?
}

nonisolated struct DeviceCode: Decodable, Sendable {
    let deviceCode: String
    let userCode: String
    let verificationUri: URL
    let verificationUriComplete: URL?
    let expiresIn: Int
    let interval: Int
}

nonisolated enum OAuthError: LocalizedError, Equatable {
    case missingClientID
    case unsupportedServer
    case applicationNotAccepted
    case codeExpired
    case accessDenied
    case badRefreshToken
    case rejected(String)

    var errorDescription: String? {
        switch self {
        case .missingClientID:
            "The OAuth application ID is missing. See the README to configure it."
        case .unsupportedServer:
            "This server doesn't support signing in with a device code. Check the address. Self-hosted GitLab has to be version 17.2 or later."
        case .applicationNotAccepted:
            "The server doesn't accept this application ID. Check that it's correct, that the application isn't confidential and that it allows the device authorization grant."
        case .codeExpired:
            "The code expired before it was used. Please try again."
        case .accessDenied:
            "The authorization request was declined."
        case .badRefreshToken:
            "The server no longer accepts this sign-in."
        case .rejected(let reason):
            "The server rejected the request: \(reason)"
        }
    }
}

nonisolated struct OAuthClient: Sendable {
    let clientID: String
    let deviceCodeURL: URL
    let tokenURL: URL
    var scope: String?

    func requestDeviceCode() async throws -> DeviceCode {
        guard !clientID.isEmpty else { throw OAuthError.missingClientID }
        do {
            return try await post(
                deviceCodeURL,
                scope.map { ["scope": $0] } ?? [:]
            )
        } catch let error as ErrorResponse {
            throw error.asOAuthError
        } catch is DecodingError {
            throw OAuthError.unsupportedServer
        } catch let error as HTTPError where error.status == 404 {
            throw OAuthError.unsupportedServer
        }
    }

    func waitForAuthorization(_ code: DeviceCode) async throws -> OAuthTokens {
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
            } catch let error as ErrorResponse {
                switch error.error {
                case "authorization_pending": continue
                case "slow_down": interval = error.interval ?? interval + 5
                case "expired_token": throw OAuthError.codeExpired
                case "access_denied": throw OAuthError.accessDenied
                default: throw error.asOAuthError
                }
            } catch let error where error is URLError || error is HTTPError {
                try Task.checkCancellation()
            }
        }
        throw OAuthError.codeExpired
    }

    func refresh(_ refreshToken: String) async throws -> OAuthTokens {
        do {
            return try await requestTokens([
                "grant_type": "refresh_token",
                "refresh_token": refreshToken,
            ])
        } catch let error as ErrorResponse {
            switch error.error {
            case "bad_refresh_token", "incorrect_client_credentials",
                "invalid_grant", "invalid_client":
                throw OAuthError.badRefreshToken
            default: throw error.asOAuthError
            }
        }
    }

    private struct ErrorResponse: Decodable, Error {
        let error: String
        let errorDescription: String?
        let interval: Int?

        var asOAuthError: OAuthError {
            switch error {
            case "invalid_client", "unauthorized_client":
                .applicationNotAccepted
            default: .rejected(errorDescription ?? error)
            }
        }
    }

    private struct TokenResponse: Decodable {
        let accessToken: String
        let expiresIn: Int?
        let refreshToken: String?
        let refreshTokenExpiresIn: Int?
    }

    private func requestTokens(_ parameters: [String: String]) async throws
        -> OAuthTokens
    {
        let requestedAt = Date()
        let response: TokenResponse = try await post(tokenURL, parameters)
        return OAuthTokens(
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

    private func post<Response: Decodable>(
        _ url: URL,
        _ parameters: [String: String]
    ) async throws -> Response {
        var form = URLComponents()
        form.queryItems = [URLQueryItem(name: "client_id", value: clientID)]
        form.queryItems! += parameters.map {
            URLQueryItem(name: $0.key, value: $0.value)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = form.percentEncodedQuery.map { Data($0.utf8) }
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(
            "application/x-www-form-urlencoded",
            forHTTPHeaderField: "Content-Type"
        )

        let (data, response) = try await HTTP.send(request)
        if let error = try? HTTP.decode(ErrorResponse.self, from: data) {
            throw error
        }
        try HTTP.validate(response)
        return try HTTP.decode(Response.self, from: data)
    }
}
