import AppIntents
import WidgetKit

// Parameters must be plain strings. macOS doesn't restore a saved AppEntity or
// AppEnum in this widget and silently uses the default value instead.
struct AccountOptionsProvider: DynamicOptionsProvider {
    func results() async throws -> [String] {
        try AccountStore.shared.accounts().map(\.label)
    }

    func defaultResult() async -> String? {
        try? AccountStore.shared.accounts().first?.label
    }
}

struct ThemeOptionsProvider: DynamicOptionsProvider {
    func results() async -> [String] {
        ThemeOption.allCases.map(\.rawValue)
    }

    func defaultResult() async -> String? {
        ThemeOption.auto.rawValue
    }
}

struct ConfigurationAppIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Configuration"
    static var description = IntentDescription(
        "Configure your contribution widget"
    )

    @Parameter(title: "Account", optionsProvider: AccountOptionsProvider())
    var account: String?

    @Parameter(title: "Theme", optionsProvider: ThemeOptionsProvider())
    var themeName: String?

    var theme: any Theme {
        let option = themeName.flatMap(ThemeOption.init) ?? .auto
        return option.theme
    }
}
