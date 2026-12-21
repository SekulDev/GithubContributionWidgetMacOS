import Foundation

nonisolated struct HTTPError: LocalizedError, Equatable {
    static let unauthorized = HTTPError(status: 401)

    let status: Int

    var errorDescription: String? {
        "The server responded with an error (\(status))."
    }
}

nonisolated enum HTTP {
    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 30
        return URLSession(configuration: configuration)
    }()

    @TaskLocal static var transport:
        @Sendable (URLRequest) async throws -> (Data, URLResponse) = {
            try await session.data(for: $0)
        }

    static func send(_ request: URLRequest) async throws
        -> (data: Data, response: HTTPURLResponse)
    {
        let (data, response) = try await transport(request)
        guard let response = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        return (data, response)
    }

    static func sendAuthorized(_ request: URLRequest, accessToken: String)
        async throws -> (data: Data, response: HTTPURLResponse)
    {
        var request = request
        request.setValue(
            "Bearer \(accessToken)",
            forHTTPHeaderField: "Authorization"
        )
        let result = try await send(request)
        try validate(result.response)
        return result
    }

    static func validate(_ response: HTTPURLResponse) throws {
        guard (200..<300).contains(response.statusCode) else {
            throw HTTPError(status: response.statusCode)
        }
    }

    static func decode<Value: Decodable>(_ type: Value.Type, from data: Data)
        throws -> Value
    {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(type, from: data)
    }
}
