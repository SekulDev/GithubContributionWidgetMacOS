import Foundation
import Testing

extension SecureEnclaveTests {
    @MainActor
    struct AccountsModelTests {
        @Test func signingInSavesTheAccount() async throws {
            let server = FakeServer { request in
                request.url.path() == "/oauth/token"
                    ? .tokens(access: "access")
                    : FakeResponse(body: #"{"id": 1, "username": "tanuki"}"#)
            }

            try await withTemporaryStore { store in
                let model = AccountsModel(store: store)

                let account = try await server.run {
                    try await model.signIn(
                        to: Account.gitlab.provider,
                        with: .fixture()
                    )
                }

                #expect(account == .gitlab)
                #expect(model.accounts == [.gitlab])
                #expect(try store.accounts() == [.gitlab])
                #expect(
                    try await store.accessToken(for: account.id) == "access"
                )
                #expect(server.requests.last?.bearerToken == "access")
            }
        }

        @Test func failedSignInSavesNothing() async throws {
            let server = FakeServer { request in
                request.url.path() == "/oauth/token"
                    ? .tokens(access: "access")
                    : FakeResponse(body: "{}", status: 500)
            }

            try await withTemporaryStore { store in
                let model = AccountsModel(store: store)

                await #expect(throws: HTTPError(status: 500)) {
                    try await server.run {
                        try await model.signIn(
                            to: Account.gitlab.provider,
                            with: .fixture()
                        )
                    }
                }

                #expect(model.accounts.isEmpty)
                let saved = try store.accounts()
                #expect(saved.isEmpty)
            }
        }

        @Test func removingAnAccountUpdatesTheList() async throws {
            try await withTemporaryStore { store in
                try await store.save(.github, tokens: .fixture())
                try await store.save(.gitlab, tokens: .fixture())
                let model = AccountsModel(store: store)
                model.reload()

                await model.remove(.github)

                #expect(model.accounts == [.gitlab])
                #expect(model.errorMessage == nil)
            }
        }

        @Test func remembersTheApplicationIDOfAnInstance() async throws {
            try await withTemporaryStore { store in
                try await store.save(.github, tokens: .fixture())
                try await store.save(.gitlab, tokens: .fixture())
                let model = AccountsModel(store: store)
                model.reload()

                #expect(model.gitlabClientID(for: .selfHosted) == "app-id")
                #expect(
                    model.gitlabClientID(for: GitLabService.defaultInstance)
                        == nil
                )
            }
        }

        @Test func unreadableAccountsShowAnError() async throws {
            try await withTemporaryStore { store in
                try await store.save(.github, tokens: .fixture())
                let model = AccountsModel(store: store)
                model.reload()
                try Data("{}".utf8).write(
                    to: store.directory.appending(path: "accounts.sealed")
                )

                model.reload()

                #expect(model.accounts.isEmpty)
                #expect(model.errorMessage != nil)
            }
        }
    }
}
