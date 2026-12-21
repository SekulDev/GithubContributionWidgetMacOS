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
        var message: String?
        var minutes = 30

        if let account = configuration.account {
            do {
                contributions = try await GitHubAPI.fetchContributions(
                    accountID: account.id
                )
            } catch AccountStoreError.reauthorizationRequired {
                message = "Open the app to reconnect \(account.login)"
            } catch AccountStoreError.accountNotFound {
                message = "\(account.login) was removed. Edit the widget to choose another account"
            } catch {
                minutes = 5
            }
        } else if let accounts = try? AccountStore.shared.accounts(),
            accounts.isEmpty
        {
            message = "Open the app to add a GitHub account"
        } else {
            message = "Edit the widget to choose a GitHub account"
        }

        await AccountStore.shared.renewIdleTokens()

        let entry = SimpleEntry(
            date: currentDate,
            configuration: configuration,
            contributions: contributions,
            message: message
        )
        let refreshDate = Calendar.current.date(
            byAdding: .minute,
            value: minutes,
            to: currentDate
        )!

        return Timeline(entries: [entry], policy: .after(refreshDate))
    }
}

struct SimpleEntry: TimelineEntry {
    let date: Date
    let configuration: ConfigurationAppIntent
    let contributions: [ContributionDay]
    var message: String? = nil
}

struct GithubContributionWidgetEntryView: View {
    var entry: Provider.Entry
    @Environment(\.widgetFamily) var family

    var body: some View {
        if entry.contributions.isEmpty {
            ZStack {
                Color.clear
                Text(entry.message ?? "No Data")
                    .foregroundColor(.gray)
                    .font(.caption)
                    .multilineTextAlignment(.center)
                    .padding()
            }
            .containerBackground(.black, for: .widget)
        } else {
            ContributionGrid(contributions: entry.contributions, family: family)
                .containerBackground(.black, for: .widget)
                .widgetURL(
                    entry.configuration.account.flatMap {
                        URL(string: "https://github.com/\($0.login)")
                    }
                )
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
        .description("Track your GitHub contribution activity.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}
