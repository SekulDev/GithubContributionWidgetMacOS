import Foundation

nonisolated struct Account: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let provider: AccountProvider
    let login: String
    let name: String?
    let avatarURL: URL?
    var needsReauthorization = false

    var serviceName: String { provider.service.name }

    var label: String { "\(login) (\(serviceName))" }

    var profileURL: URL {
        provider.service.webURL.appending(path: login)
    }
}

nonisolated extension Account {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try container.decode(String.self, forKey: .id),
            provider: try container.decodeIfPresent(
                AccountProvider.self,
                forKey: .provider
            ) ?? .github,
            login: try container.decode(String.self, forKey: .login),
            name: try container.decodeIfPresent(String.self, forKey: .name),
            avatarURL: try container.decodeIfPresent(
                URL.self,
                forKey: .avatarURL
            ),
            needsReauthorization: try container.decode(
                Bool.self,
                forKey: .needsReauthorization
            )
        )
    }
}
