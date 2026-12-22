import SwiftUI
import WidgetKit

struct Provider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> SimpleEntry {
        SimpleEntry(
            date: Date(),
            configuration: ConfigurationAppIntent(),
            contributions: []
        )
    }

    func snapshot(
        for configuration: ConfigurationAppIntent,
        in context: Context
    ) async -> SimpleEntry {
        SimpleEntry(
            date: Date(),
            configuration: configuration,
            contributions: []
        )
    }

    func timeline(
        for configuration: ConfigurationAppIntent,
        in context: Context
    ) async -> Timeline<SimpleEntry> {
        let currentDate = Date()
        var contributions: [ContributionDay] = []
        var profileURL: URL?
        var message: String?
        var minutes = 30

        let labels = configuration.accountLabels
        if labels.isEmpty {
            message = missingAccountMessage(for: configuration)
        } else {
            do {
                contributions = try await ContributionAPI.fetchContributions(
                    accountLabels: labels
                )
                if !configuration.combinesAccounts {
                    profileURL = try AccountStore.shared
                        .account(label: labels[0]).profileURL
                }
            } catch let error as AccountFetchError {
                switch error.reason {
                case AccountStoreError.reauthorizationRequired:
                    message = "Open the app to reconnect \(error.label)"
                case AccountStoreError.accountNotFound:
                    message =
                        "\(error.label) was removed. Edit the widget to choose another account"
                default:
                    message = "Couldn't load \(error.label). Trying again soon"
                    minutes = 5
                }
            } catch {
                message = "Couldn't load contributions. Trying again soon"
                minutes = 5
            }
        }

        await AccountStore.shared.renewIdleTokens()

        let entry = SimpleEntry(
            date: currentDate,
            configuration: configuration,
            contributions: contributions,
            profileURL: profileURL,
            message: message
        )
        let refreshDate = Calendar.current.date(
            byAdding: .minute,
            value: minutes,
            to: currentDate
        )!

        return Timeline(entries: [entry], policy: .after(refreshDate))
    }

    private func missingAccountMessage(
        for configuration: ConfigurationAppIntent
    ) -> String {
        if let accounts = try? AccountStore.shared.accounts(), accounts.isEmpty
        {
            return "Open the app to add an account"
        }
        return configuration.combinesAccounts
            ? "Edit the widget to choose the accounts to combine"
            : "Edit the widget to choose an account"
    }
}

struct SimpleEntry: TimelineEntry {
    let date: Date
    let configuration: ConfigurationAppIntent
    let contributions: [ContributionDay]
    var profileURL: URL?
    var message: String?
}

struct GithubContributionWidgetEntryView: View {
    let entry: Provider.Entry
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let appearanceColorScheme = entry.configuration.appearance.colorScheme(
            for: colorScheme
        )
        let palette = entry.configuration.theme.palette(
            for: appearanceColorScheme,
            on: entry.date
        )

        GithubContributionWidgetContent(entry: entry, palette: palette)
            .environment(\.colorScheme, appearanceColorScheme)
            .containerBackground(palette.background, for: .widget)
    }
}

private struct GithubContributionWidgetContent: View {
    let entry: Provider.Entry
    let palette: ThemePalette
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.showsWidgetContainerBackground) private var showsBackground

    var body: some View {
        let isMonochrome = renderingMode != .fullColor || !showsBackground

        Group {
            if entry.contributions.isEmpty {
                ZStack {
                    Color.clear
                    Text(entry.message ?? "No Data")
                        .foregroundColor(
                            isMonochrome ? .gray : Color.primary.opacity(0.7)
                        )
                        .font(.caption)
                        .multilineTextAlignment(.center)
                        .padding()
                }
            } else {
                ContributionGrid(
                    contributions: entry.contributions,
                    isMonochrome: isMonochrome,
                    palette: palette
                )
                .widgetURL(entry.profileURL)
            }
        }
        .background {
            if !isMonochrome {
                palette.background
            }
        }
    }
}

struct GithubContributionWidget: Widget {
    let kind: String = "GithubContributionWidget"

    #if DEBUG
        private let displayName = "GitHub Activity (Dev)"
    #else
        private let displayName = "GitHub Activity"
    #endif

    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: kind,
            intent: ConfigurationAppIntent.self,
            provider: Provider()
        ) { entry in
            GithubContributionWidgetEntryView(entry: entry)
        }
        .configurationDisplayName(displayName)
        .description("Track your GitHub or GitLab contribution activity.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}
