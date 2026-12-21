import Foundation
import Testing

extension SecureEnclaveTests {
    struct TokenRefreshTests {
        private let id = Account.gitlab.id

        @Test(arguments: [nil, 60 * 60] as [TimeInterval?])
        func validTokenIsUsedWithoutRefreshing(expiresIn: TimeInterval?)
            async throws
        {
            let server = FakeServer(.tokens(access: "new"))

            try await withSavedAccount(.fixture(expiresIn: expiresIn)) {
                store in
                try await server.run {
                    let token = try await store.accessToken(for: id)
                    #expect(token == "access")
                }
            }
            #expect(server.requests.isEmpty)
        }

        @Test(arguments: [-60, 4 * 60] as [TimeInterval])
        func expiringTokenIsRefreshedAndSaved(expiresIn: TimeInterval)
            async throws
        {
            let server = FakeServer(.tokens(access: "new"))

            try await withSavedAccount(.fixture(expiresIn: expiresIn)) {
                store in
                try await server.run {
                    let refreshed = try await store.accessToken(for: id)
                    let saved = try await store.accessToken(for: id)
                    #expect(refreshed == "new")
                    #expect(saved == "new")
                    _ = try await store.accessToken(for: id, rejected: "new")
                }
            }

            #expect(
                server.requests.map(\.form["refresh_token"])
                    == ["refresh", "new-refresh"]
            )
            #expect(
                server.requests.first?.url.absoluteString
                    == "https://gitlab.example.com/oauth/token"
            )
        }

        @Test func onlyTheCurrentTokenIsRefreshedAfterARejection() async throws
        {
            let server = FakeServer(.tokens(access: "new"))

            try await withSavedAccount(.fixture()) { store in
                try await server.run {
                    let current = try await store.accessToken(
                        for: id,
                        rejected: "older"
                    )
                    #expect(current == "access")
                    #expect(server.requests.isEmpty)

                    let refreshed = try await store.accessToken(
                        for: id,
                        rejected: "access"
                    )
                    #expect(refreshed == "new")
                }
            }
            #expect(server.requests.count == 1)
        }

        @Test func concurrentCallersShareOneRefresh() async throws {
            let server = FakeServer { _ in
                try await Task.sleep(for: .milliseconds(200))
                return .tokens(access: "new")
            }

            try await withSavedAccount(.fixture(expiresIn: 0)) { store in
                try await server.run {
                    async let first = store.accessToken(for: id)
                    async let second = store.accessToken(for: id)
                    async let third = store.accessToken(for: id)
                    let tokens = try await [first, second, third]
                    #expect(tokens == ["new", "new", "new"])
                }
            }
            #expect(server.requests.count == 1)
        }

        @Test(arguments: ["refresh", nil])
        func accountNeedsReauthorizationWhenItCannotBeRefreshed(
            refreshToken: String?
        ) async throws {
            let server = FakeServer(.error("invalid_grant"))
            let tokens = OAuthTokens.fixture(
                expiresIn: 0, refresh: refreshToken)

            try await withSavedAccount(tokens) { store in
                await server.run {
                    for _ in 1...2 {
                        await #expect(
                            throws: AccountStoreError.reauthorizationRequired
                        ) {
                            try await store.accessToken(for: id)
                        }
                    }
                }
                let account = try store.account(id: id)
                #expect(account.needsReauthorization)
            }
            #expect(server.requests.count == (refreshToken == nil ? 0 : 1))
        }

        @Test func temporaryFailureKeepsTheAccountConnected() async throws {
            let server = FakeServer(replies: [
                .failure(URLError(.notConnectedToInternet)),
                .success(FakeResponse(body: "", status: 500)),
                .success(.tokens(access: "new")),
            ])

            try await withSavedAccount(.fixture(expiresIn: 0)) { store in
                try await server.run {
                    await #expect(throws: URLError.self) {
                        try await store.accessToken(for: id)
                    }
                    await #expect(throws: HTTPError(status: 500)) {
                        try await store.accessToken(for: id)
                    }
                    let account = try store.account(id: id)
                    #expect(!account.needsReauthorization)
                    let token = try await store.accessToken(for: id)
                    #expect(token == "new")
                }
            }
        }

        @Test func refreshedTokensAreSavedEvenWhenTheCallerIsCancelled()
            async throws
        {
            let (started, start) = AsyncStream.makeStream(of: Void.self)
            let server = FakeServer { _ in
                start.finish()
                try await Task.sleep(for: .milliseconds(200))
                return .tokens(access: "new")
            }

            try await withSavedAccount(.fixture(expiresIn: 0)) { store in
                try await server.run {
                    let caller = Task { try await store.accessToken(for: id) }
                    for await _ in started {}
                    caller.cancel()
                    _ = await caller.result

                    let token = try await store.accessToken(for: id)
                    #expect(token == "new")
                }
            }
            #expect(server.requests.count == 1)
        }

        @Test func accountRemovedDuringRefreshStaysRemoved() async throws {
            let (started, start) = AsyncStream.makeStream(of: Void.self)
            let server = FakeServer { _ in
                start.finish()
                try await Task.sleep(for: .milliseconds(200))
                return .tokens(access: "new")
            }

            try await withSavedAccount(.fixture(expiresIn: 0)) { store in
                try await server.run {
                    let caller = Task { try await store.accessToken(for: id) }
                    for await _ in started {}
                    try await store.remove(id: id)
                    _ = await caller.result
                }
                #expect(try store.accounts().isEmpty)
            }
        }

        @Test func renewsAccountBeforeItsRefreshTokenExpires() async throws {
            #expect(try await renewals(refreshExpiresInDays: 149) == 1)
        }

        @Test(arguments: [151, nil] as [Double?])
        func doesNotRenewAccountWithoutNeed(refreshExpiresInDays: Double?)
            async throws
        {
            #expect(
                try await renewals(refreshExpiresInDays: refreshExpiresInDays)
                    == 0
            )
        }

        @Test func doesNotRenewDisconnectedAccount() async throws {
            var account = Account.gitlab
            account.needsReauthorization = true

            #expect(
                try await renewals(of: account, refreshExpiresInDays: 149) == 0
            )
        }

        private func renewals(
            of account: Account = .gitlab,
            refreshExpiresInDays days: Double?
        ) async throws -> Int {
            let server = FakeServer(.tokens(access: "new"))
            let tokens = OAuthTokens.fixture(
                expiresIn: 0,
                refreshExpiresIn: days.map { $0 * 24 * 60 * 60 }
            )
            try await withSavedAccount(tokens, account: account) { store in
                await server.run { await store.renewIdleTokens() }
            }
            return server.requests.count
        }

        private func withSavedAccount(
            _ tokens: OAuthTokens,
            account: Account = .gitlab,
            _ operation: (AccountStore) async throws -> Void
        ) async throws {
            try await withTemporaryStore { store in
                try await store.save(account, tokens: tokens)
                try await operation(store)
            }
        }
    }
}
