import AppIntents
import WidgetKit

// Not an AppEntity: macOS fails to restore the saved entity ("not a registered
// AppEntity identifier") and silently uses the default account instead.
struct AccountOptionsProvider: DynamicOptionsProvider {
    func results() async throws -> [String] {
        try AccountStore.shared.accounts().map(\.label)
    }

    func defaultResult() async -> String? {
        try? AccountStore.shared.accounts().first?.label
    }
}

struct ConfigurationAppIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Configuration"
    static var description = IntentDescription(
        "Configure your contribution widget"
    )

    @Parameter(title: "Account", optionsProvider: AccountOptionsProvider())
    var account: String?

    @Parameter(title: "Theme", default: .auto)
    var theme: ThemeOption
}
