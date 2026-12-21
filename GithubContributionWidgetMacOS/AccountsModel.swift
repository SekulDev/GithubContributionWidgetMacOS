import Foundation
import Observation
import WidgetKit

@Observable
final class AccountsModel {
    private(set) var accounts: [GitHubAccount] = []
    var errorMessage: String?

    private let store = AccountStore.shared

    func reload() {
        do {
            accounts = try store.accounts()
        } catch {
            accounts = []
            errorMessage =
                "Saved accounts couldn't be read.\n\n\(error.localizedDescription)"
        }
    }

    func renewIdleTokens() async {
        await store.renewIdleTokens()
        reload()
    }

    func signIn(with code: DeviceCode) async throws -> GitHubAccount {
        let tokens = try await GitHubAuth.waitForAuthorization(code)
        let account = try await GitHubAuth.fetchAccount(
            accessToken: tokens.accessToken
        )
        try await store.save(account, tokens: tokens)
        accountsChanged()
        return account
    }

    func remove(_ account: GitHubAccount) async {
        do {
            try await store.remove(id: account.id)
            accountsChanged()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func accountsChanged() {
        reload()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
