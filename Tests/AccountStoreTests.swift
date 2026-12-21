import Foundation
import Testing

extension SecureEnclaveTests {
    struct AccountStoreTests {
        @Test func startsEmpty() async throws {
            try await withTemporaryStore { store in
                let accounts = try store.accounts()
                #expect(accounts.isEmpty)
            }
        }

        @Test func savesAndFindsAccounts() async throws {
            try await withTemporaryStore { store in
                try await store.save(.github, tokens: .fixture())
                try await store.save(.gitlab, tokens: .fixture())

                let reopened = AccountStore(directory: store.directory)
                #expect(try reopened.accounts() == [.github, .gitlab])
                #expect(try reopened.account(id: Account.gitlab.id) == .gitlab)
                #expect(
                    try reopened.account(label: "octocat (GitHub)") == .github
                )
                #expect(throws: AccountStoreError.accountNotFound) {
                    try reopened.account(id: "missing")
                }
            }
        }

        @Test func savingAgainReplacesTheAccount() async throws {
            try await withTemporaryStore { store in
                var disconnected = Account.github
                disconnected.needsReauthorization = true
                try await store.save(
                    disconnected, tokens: .fixture(access: "old"))
                try await store.save(.gitlab, tokens: .fixture())

                try await store.save(.github, tokens: .fixture(access: "new"))

                #expect(try store.accounts() == [.github, .gitlab])
                #expect(
                    try await store.accessToken(for: Account.github.id) == "new"
                )
            }
        }

        @Test func removesOnlyTheGivenAccount() async throws {
            try await withTemporaryStore { store in
                try await store.save(.github, tokens: .fixture())
                try await store.save(.gitlab, tokens: .fixture())

                try await store.remove(id: Account.github.id)

                #expect(try store.accounts() == [.gitlab])
                await #expect(throws: AccountStoreError.accountNotFound) {
                    try await store.accessToken(for: Account.github.id)
                }
            }
        }

        @Test func concurrentSavesKeepEveryAccount() async throws {
            try await withTemporaryStore { store in
                let ids = (0..<8).map(String.init)
                try await withThrowingTaskGroup(of: Void.self) { group in
                    for id in ids {
                        group.addTask {
                            let account = Account(
                                id: id,
                                provider: .github,
                                login: id,
                                name: nil,
                                avatarURL: nil
                            )
                            try await store.save(account, tokens: .fixture())
                        }
                    }
                    try await group.waitForAll()
                }

                #expect(try store.accounts().map(\.id).sorted() == ids)
            }
        }

        @Test func fileIsEncryptedAndPrivateToTheUser() async throws {
            try await withTemporaryStore { store in
                try await store.save(
                    .github,
                    tokens: .fixture(access: "secret-access")
                )

                let file = store.directory.appending(path: "accounts.sealed")
                let sealed = try JSONDecoder().decode(
                    [String: Data].self,
                    from: Data(contentsOf: file)
                )
                #expect(!sealed.isEmpty)
                for value in sealed.values {
                    #expect(value.range(of: Data("secret-access".utf8)) == nil)
                    #expect(value.range(of: Data("octocat".utf8)) == nil)
                }
                #expect(try permissions(of: file) == 0o600)
                #expect(try permissions(of: store.directory) == 0o700)
            }
        }

        @Test func damagedFileIsAnErrorInsteadOfAnEmptyList() async throws {
            try await withTemporaryStore { store in
                try await store.save(.github, tokens: .fixture())
                try Data("{}".utf8).write(
                    to: store.directory.appending(path: "accounts.sealed")
                )

                #expect(throws: DecodingError.self) { try store.accounts() }
                await #expect(throws: DecodingError.self) {
                    try await store.save(.gitlab, tokens: .fixture())
                }
            }
        }

        private func permissions(of url: URL) throws -> Int? {
            try FileManager.default.attributesOfItem(atPath: url.path)[
                .posixPermissions
            ] as? Int
        }
    }
}
