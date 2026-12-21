import Foundation
import os

struct FakeRequest: Sendable {
    let method: String?
    let url: URL
    let headers: [String: String]
    let body: Data

    init(_ request: URLRequest) {
        method = request.httpMethod
        url = request.url!
        headers = request.allHTTPHeaderFields ?? [:]
        body = request.httpBody ?? Data()
    }

    var bearerToken: String? {
        headers["Authorization"]?.replacing("Bearer ", with: "")
    }

    var query: [String: String] {
        items(of: URLComponents(url: url, resolvingAgainstBaseURL: false))
    }

    var form: [String: String] {
        var components = URLComponents()
        components.percentEncodedQuery = String(data: body, encoding: .utf8)
        return items(of: components)
    }

    private func items(of components: URLComponents?) -> [String: String] {
        Dictionary(
            uniqueKeysWithValues: (components?.queryItems ?? []).map {
                ($0.name, $0.value ?? "")
            }
        )
    }
}

struct FakeResponse: Sendable {
    let body: String
    var status = 200
    var headers: [String: String] = [:]

    static func error(_ code: String, status: Int = 400) -> FakeResponse {
        FakeResponse(body: #"{"error": "\#(code)"}"#, status: status)
    }

    static func tokens(
        access: String,
        refresh: String = "new-refresh"
    ) -> FakeResponse {
        FakeResponse(
            body: """
                {
                  "access_token": "\(access)",
                  "expires_in": 7200,
                  "refresh_token": "\(refresh)"
                }
                """
        )
    }
}

final class FakeServer: Sendable {
    typealias Handler =
        @Sendable (FakeRequest) async throws -> FakeResponse

    private let received = OSAllocatedUnfairLock(initialState: [FakeRequest]())
    private let handler: Handler

    var requests: [FakeRequest] { received.withLock { $0 } }

    init(_ handler: @escaping Handler) {
        self.handler = handler
    }

    convenience init(replies: [Result<FakeResponse, URLError>]) {
        let remaining = OSAllocatedUnfairLock(initialState: replies)
        self.init { _ in
            let reply = remaining.withLock {
                $0.isEmpty ? nil : $0.removeFirst()
            }
            guard let reply else { throw URLError(.resourceUnavailable) }
            return try reply.get()
        }
    }

    convenience init(_ reply: FakeResponse) {
        self.init { _ in reply }
    }

    func run<T>(
        isolation: isolated (any Actor)? = #isolation,
        _ operation: () async throws -> T
    ) async rethrows -> T {
        try await HTTP.$transport.withValue(
            { try await self.respond(to: $0) },
            operation: operation
        )
    }

    private func respond(to request: URLRequest) async throws
        -> (Data, URLResponse)
    {
        let request = FakeRequest(request)
        received.withLock { $0.append(request) }
        let reply = try await handler(request)
        let response = HTTPURLResponse(
            url: request.url,
            statusCode: reply.status,
            httpVersion: nil,
            headerFields: reply.headers
        )!
        return (Data(reply.body.utf8), response)
    }
}
