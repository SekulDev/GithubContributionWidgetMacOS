import Foundation
import Observation
import WidgetKit

@MainActor
@Observable
final class AccountsModel {
    private(set) var accounts: [Account] = []
    var errorMessage: String?

    private let store: AccountStore

    init(store: AccountStore = .shared) {
        self.store = store
    }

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

    func gitlabClientID(for instance: URL) -> String? {
        for account in accounts {
            if case .gitlab(instance, let clientID) = account.provider {
                return clientID
            }
        }
        return nil
    }

    func signIn(to provider: AccountProvider, with code: DeviceCode)
        async throws -> Account
    {
        let service = provider.service
        let tokens = try await service.oauth.waitForAuthorization(code)
        let account = try await service.fetchAccount(
            accessToken: tokens.accessToken
        )
        try await store.save(account, tokens: tokens)
        accountsChanged()
        return account
    }

    func remove(_ account: Account) async {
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
