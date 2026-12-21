import Foundation
import Testing

extension SecureEnclaveTests {
    struct ContributionAPITests {
        @Test func usesTheSavedToken() async throws {
            let server = FakeServer(FakeResponse(body: "[]"))

            try await fetch(from: server)

            #expect(server.requests.map(\.bearerToken) == ["access"])
        }

        @Test func refreshesARejectedTokenAndTriesAgain() async throws {
            let server = FakeServer { request in
                if request.url.path() == "/oauth/token" {
                    return .tokens(access: "new")
                }
                return request.bearerToken == "new"
                    ? FakeResponse(body: "[]")
                    : FakeResponse(body: "{}", status: 401)
            }

            try await fetch(from: server)

            #expect(
                server.requests.map(\.bearerToken) == ["access", nil, "new"])
        }

        @Test func givesUpWhenTheNewTokenIsRejectedToo() async {
            let server = FakeServer { request in
                request.url.path() == "/oauth/token"
                    ? .tokens(access: "new")
                    : FakeResponse(body: "{}", status: 401)
            }

            await #expect(throws: HTTPError.unauthorized) {
                try await fetch(from: server)
            }
            #expect(server.requests.count == 3)
        }

        @Test func otherErrorsDoNotRefreshTheToken() async {
            let server = FakeServer(FakeResponse(body: "{}", status: 500))

            await #expect(throws: HTTPError(status: 500)) {
                try await fetch(from: server)
            }
            #expect(server.requests.count == 1)
        }

        @Test func removedAccountIsReported() async throws {
            try await withTemporaryStore { store in
                await #expect(throws: AccountStoreError.accountNotFound) {
                    try await ContributionAPI.fetchContributions(
                        accountID: "missing",
                        store: store
                    )
                }
            }
        }

        private func fetch(from server: FakeServer) async throws {
            try await withTemporaryStore { store in
                try await store.save(.gitlab, tokens: .fixture())
                _ = try await server.run {
                    try await ContributionAPI.fetchContributions(
                        accountID: Account.gitlab.id,
                        store: store
                    )
                }
            }
        }
    }
}
