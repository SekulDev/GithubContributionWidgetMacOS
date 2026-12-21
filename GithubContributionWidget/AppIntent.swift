import AppIntents
import Foundation
import WidgetKit

struct AccountEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation =
        "GitHub Account"
    static var defaultQuery = AccountQuery()

    let id: String
    let login: String
    let name: String?

    init(_ account: GitHubAccount) {
        id = account.id
        login = account.login
        name = account.name
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(login)",
            subtitle: name.map { "\($0)" }
        )
    }
}

struct AccountQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [AccountEntity] {
        try AccountStore.shared.accounts()
            .filter { identifiers.contains($0.id) }
            .map(AccountEntity.init)
    }

    func suggestedEntities() async throws -> [AccountEntity] {
        try AccountStore.shared.accounts().map(AccountEntity.init)
    }

    func defaultResult() async -> AccountEntity? {
        try? AccountStore.shared.accounts().first.map(AccountEntity.init)
    }
}

struct ConfigurationAppIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Configuration"
    static var description = IntentDescription("Configure your GitHub widget")

    @Parameter(title: "GitHub Account")
    var account: AccountEntity?
}
