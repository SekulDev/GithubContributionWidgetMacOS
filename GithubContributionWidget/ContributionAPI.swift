import Foundation

enum ContributionAPI {
    static func fetchContributions(accountID: String) async throws
        -> [ContributionDay]
    {
        let store = AccountStore.shared
        let service = try store.account(id: accountID).provider.service
        let token = try await store.accessToken(for: accountID)
        do {
            return try await service.fetchContributions(accessToken: token)
        } catch let error as HTTPError where error == .unauthorized {
            let newToken = try await store.accessToken(
                for: accountID,
                rejected: token
            )
            return try await service.fetchContributions(accessToken: newToken)
        }
    }
}
