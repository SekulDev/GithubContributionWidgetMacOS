import Foundation
import Testing

struct OAuthClientTests {
    private let client = OAuthClient(
        clientID: "app-id",
        deviceCodeURL: .selfHosted.appending(path: "device"),
        tokenURL: .selfHosted.appending(path: "token"),
        scope: "read_user"
    )

    private static let deviceCode = FakeResponse(
        body: """
            {
              "device_code": "device",
              "user_code": "ABCD-1234",
              "verification_uri": "https://gitlab.example.com/device",
              "expires_in": 900,
              "interval": 5
            }
            """
    )

    @Test func requestsDeviceCode() async throws {
        let server = FakeServer(Self.deviceCode)

        let code = try await server.run {
            try await client.requestDeviceCode()
        }

        #expect(code.deviceCode == "device")
        #expect(code.userCode == "ABCD-1234")
        #expect(code.expiresIn == 900)
        #expect(code.interval == 5)
        #expect(code.verificationUriComplete == nil)

        let request = try #require(server.requests.first)
        #expect(request.method == "POST")
        #expect(request.url == client.deviceCodeURL)
        #expect(request.headers["Accept"] == "application/json")
        #expect(
            request.form == ["client_id": "app-id", "scope": "read_user"]
        )
    }

    @Test func omitsScopeWhenThereIsNone() async throws {
        let server = FakeServer(Self.deviceCode)
        var client = client
        client.scope = nil

        _ = try await server.run { [client] in
            try await client.requestDeviceCode()
        }

        #expect(server.requests.first?.form == ["client_id": "app-id"])
    }

    @Test func missingClientIDFailsWithoutContactingTheServer() async {
        let server = FakeServer(Self.deviceCode)
        let client = OAuthClient(
            clientID: "",
            deviceCodeURL: .selfHosted,
            tokenURL: .selfHosted
        )

        await #expect(throws: OAuthError.missingClientID) {
            try await server.run { try await client.requestDeviceCode() }
        }
        #expect(server.requests.isEmpty)
    }

    @Test(
        arguments: [
            (FakeResponse(body: "<html>", status: 404), .unsupportedServer),
            (FakeResponse(body: "<html>"), .unsupportedServer),
            (.error("invalid_client", status: 401), .applicationNotAccepted),
            (.error("unauthorized_client"), .applicationNotAccepted),
            (.error("invalid_scope"), .rejected("invalid_scope")),
            (
                FakeResponse(
                    body: #"{"error": "x", "error_description": "Details"}"#
                ),
                .rejected("Details")
            ),
        ] as [(FakeResponse, OAuthError)])
    func explainsDeviceCodeFailure(
        response: FakeResponse,
        expected: OAuthError
    ) async {
        await #expect(throws: expected) {
            try await FakeServer(response).run {
                try await client.requestDeviceCode()
            }
        }
    }

    @Test func serverFailureIsNotReportedAsUnsupportedServer() async {
        await #expect(throws: HTTPError(status: 503)) {
            try await FakeServer(FakeResponse(body: "", status: 503)).run {
                try await client.requestDeviceCode()
            }
        }
    }

    @Test func pollsThroughTemporaryFailuresUntilAuthorized() async throws {
        let server = FakeServer(replies: [
            .success(.error("authorization_pending")),
            .success(
                FakeResponse(body: #"{"error": "slow_down", "interval": 0}"#)
            ),
            .failure(URLError(.notConnectedToInternet)),
            .success(FakeResponse(body: "", status: 502)),
            .success(
                FakeResponse(
                    body: """
                        {
                          "access_token": "access",
                          "expires_in": 100,
                          "refresh_token": "refresh",
                          "refresh_token_expires_in": 1000
                        }
                        """
                )
            ),
        ])

        let tokens = try await server.run {
            try await client.waitForAuthorization(.fixture())
        }

        #expect(tokens.accessToken == "access")
        #expect(tokens.refreshToken == "refresh")
        expect(tokens.accessTokenExpiresAt, isInSeconds: 100)
        expect(tokens.refreshTokenExpiresAt, isInSeconds: 1000)
        #expect(server.requests.count == 5)
        #expect(
            server.requests.allSatisfy {
                $0.url == client.tokenURL
                    && $0.form == [
                        "client_id": "app-id",
                        "grant_type":
                            "urn:ietf:params:oauth:grant-type:device_code",
                        "device_code": "device",
                    ]
            }
        )
    }

    @Test(
        arguments: [
            ("expired_token", .codeExpired),
            ("access_denied", .accessDenied),
            ("invalid_client", .applicationNotAccepted),
            ("invalid_grant", .rejected("invalid_grant")),
        ] as [(String, OAuthError)])
    func stopsPollingOnFinalError(code: String, expected: OAuthError) async {
        let server = FakeServer(.error(code))

        await #expect(throws: expected) {
            try await server.run {
                try await client.waitForAuthorization(.fixture())
            }
        }
        #expect(server.requests.count == 1)
    }

    @Test func stopsPollingWhenTheCodeRunsOut() async {
        let server = FakeServer(.error("authorization_pending"))

        await #expect(throws: OAuthError.codeExpired) {
            try await server.run {
                try await client.waitForAuthorization(.fixture(expiresIn: 0))
            }
        }
        #expect(server.requests.isEmpty)
    }

    @Test func slowsDownAndStopsWhenCancelled() async throws {
        let server = FakeServer(.error("slow_down"))
        let polling = await server.run {
            Task { try await client.waitForAuthorization(.fixture()) }
        }

        try await Task.sleep(for: .milliseconds(500))
        #expect(server.requests.count == 1)
        polling.cancel()

        await #expect(throws: CancellationError.self) {
            try await polling.value
        }
        #expect(server.requests.count == 1)
    }

    @Test func refreshesTokens() async throws {
        let server = FakeServer(
            FakeResponse(body: #"{"access_token": "new"}"#)
        )

        let tokens = try await server.run {
            try await client.refresh("old-refresh")
        }

        #expect(tokens.accessToken == "new")
        #expect(tokens.accessTokenExpiresAt == nil)
        #expect(tokens.refreshToken == nil)
        #expect(tokens.refreshTokenExpiresAt == nil)
        #expect(
            server.requests.map(\.form) == [
                [
                    "client_id": "app-id",
                    "grant_type": "refresh_token",
                    "refresh_token": "old-refresh",
                ]
            ]
        )
    }

    @Test(arguments: [
        FakeResponse.error("bad_refresh_token", status: 200),
        .error("incorrect_client_credentials", status: 200),
        .error("invalid_grant", status: 400),
        .error("invalid_client", status: 401),
    ])
    func recognizesRejectedRefreshToken(response: FakeResponse) async {
        await #expect(throws: OAuthError.badRefreshToken) {
            try await FakeServer(response).run {
                try await client.refresh("refresh")
            }
        }
    }

    @Test func otherRefreshErrorsDoNotRejectTheToken() async {
        await #expect(throws: OAuthError.rejected("server_error")) {
            try await FakeServer(.error("server_error")).run {
                try await client.refresh("refresh")
            }
        }
        await #expect(throws: HTTPError(status: 500)) {
            try await FakeServer(FakeResponse(body: "", status: 500)).run {
                try await client.refresh("refresh")
            }
        }
    }

    private func expect(
        _ date: Date?,
        isInSeconds seconds: TimeInterval,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let difference = date.map { $0.timeIntervalSinceNow - seconds }
        #expect(
            abs(difference ?? .infinity) < 10,
            sourceLocation: sourceLocation
        )
    }
}
