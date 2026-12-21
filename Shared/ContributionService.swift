import Foundation

nonisolated struct ContributionDay: Sendable {
    let date: Date
    let contributionCount: Int?
}

nonisolated protocol ContributionService: Sendable {
    var name: String { get }
    var webURL: URL { get }
    var oauth: OAuthClient { get }

    func fetchAccount(accessToken: String) async throws -> Account

    /// Returns consecutive days that start on a Sunday and end today.
    func fetchContributions(accessToken: String) async throws
        -> [ContributionDay]
}
