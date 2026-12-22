import AppIntents
import WidgetKit

// Parameters must be plain values like String or Bool. macOS doesn't restore a
// saved AppEntity or AppEnum in this widget and silently uses the default value
// instead.
struct AccountOptionsProvider: DynamicOptionsProvider {
    func results() async throws -> [String] {
        try AccountStore.shared.accounts().map(\.label)
    }

    func defaultResult() async -> String? {
        try? AccountStore.shared.accounts().first?.label
    }
}

struct CombinedAccountsOptionsProvider: DynamicOptionsProvider {
    func results() async throws -> [String] {
        try AccountStore.shared.accounts().map(\.label)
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

struct AppearanceOptionsProvider: DynamicOptionsProvider {
    func results() async -> [String] {
        WidgetAppearance.allCases.map(\.rawValue)
    }

    func defaultResult() async -> String? {
        WidgetAppearance.system.rawValue
    }
}

struct ConfigurationAppIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Configuration"
    static var description = IntentDescription(
        "Configure your contribution widget"
    )

    @Parameter(title: "Theme", optionsProvider: ThemeOptionsProvider())
    var themeName: String?

    @Parameter(
        title: "Appearance", optionsProvider: AppearanceOptionsProvider())
    var appearanceName: String?

    @Parameter(title: "Account", optionsProvider: AccountOptionsProvider())
    var account: String?

    @Parameter(
        title: "Accounts to Combine",
        optionsProvider: CombinedAccountsOptionsProvider()
    )
    var combinedAccounts: [String]?

    @Parameter(title: "Combine Accounts", default: false)
    var combinesAccounts: Bool

    static var parameterSummary: some ParameterSummary {
        When(\.$combinesAccounts, .equalTo, true) {
            Summary {
                \.$themeName
                \.$appearanceName
                \.$combinedAccounts
                \.$combinesAccounts
            }
        } otherwise: {
            Summary {
                \.$themeName
                \.$appearanceName
                \.$account
                \.$combinesAccounts
            }
        }
    }

    var accountLabels: [String] {
        combinesAccounts ? combinedAccounts ?? [] : account.map { [$0] } ?? []
    }

    var theme: any Theme {
        let option = themeName.flatMap(ThemeOption.init) ?? .auto
        return option.theme
    }

    var appearance: WidgetAppearance {
        appearanceName.flatMap(WidgetAppearance.init) ?? .system
    }
}
