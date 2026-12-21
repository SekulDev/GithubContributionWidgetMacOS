import Foundation

nonisolated enum AccountProvider: Codable, Hashable, Sendable {
    case github
    case gitlab(instance: URL, clientID: String)

    var service: any ContributionService {
        switch self {
        case .github:
            GitHubService()
        case .gitlab(let instance, let clientID):
            GitLabService(instance: instance, clientID: clientID)
        }
    }
}
