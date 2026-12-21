import Foundation

struct AccountFetchError: Error {
    let label: String
    let reason: any Error
}

enum ContributionAPI {
    static func fetchContributions(
        accountLabels: [String],
        store: AccountStore = .shared
    ) async throws -> [ContributionDay] {
        try await withThrowingTaskGroup(of: [ContributionDay].self) { group in
            for label in Set(accountLabels) {
                group.addTask {
                    do {
                        return try await fetchContributions(
                            accountID: store.account(label: label).id,
                            store: store
                        )
                    } catch {
                        throw AccountFetchError(label: label, reason: error)
                    }
                }
            }
            return try await sum(group.reduce(into: []) { $0.append($1) })
        }
    }

    /// Leaves out the days before the shortest history starts, because their
    /// sum would be missing an account.
    static func sum(_ histories: [[ContributionDay]]) -> [ContributionDay] {
        guard let start = histories.compactMap(\.first?.date).max() else {
            return []
        }
        let days = histories.joined().filter { $0.date >= start }
        return Dictionary(grouping: days, by: \.date)
            .map { date, days in
                ContributionDay(
                    date: date,
                    contributionCount: days.compactMap(\.contributionCount)
                        .reduce(0, +)
                )
            }
            .sorted { $0.date < $1.date }
    }

    static func fetchContributions(
        accountID: String,
        store: AccountStore = .shared
    ) async throws -> [ContributionDay] {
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
