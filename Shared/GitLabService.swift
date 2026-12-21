import Foundation

nonisolated struct GitLabService: ContributionService {
    static let defaultInstance = URL(string: "https://gitlab.com")!

    private static let fullWeeks = 20
    private static let pageSize = 100
    private static let maxPages = 100
    private static let maxConcurrentRequests = 6

    let instance: URL
    let clientID: String

    var name: String {
        instance == Self.defaultInstance
            ? "GitLab"
            : instance.absoluteString.replacing("https://", with: "")
    }

    var webURL: URL { instance }

    var oauth: OAuthClient {
        OAuthClient(
            clientID: clientID,
            deviceCodeURL: instance.appending(path: "oauth/authorize_device"),
            tokenURL: instance.appending(path: "oauth/token"),
            scope: "read_user"
        )
    }

    static func instanceURL(from input: String) -> URL? {
        let input = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let address = input.contains("://") ? input : "https://\(input)"
        guard var components = URLComponents(string: address),
            components.scheme?.lowercased() == "https",
            let host = components.host, !host.isEmpty
        else { return nil }

        components.scheme = "https"
        components.host = host.lowercased()
        if components.port == 443 { components.port = nil }
        components.user = nil
        components.password = nil
        components.query = nil
        components.fragment = nil
        while components.path.hasSuffix("/") {
            components.path.removeLast()
        }
        return components.url
    }

    func fetchAccount(accessToken: String) async throws -> Account {
        struct User: Decodable {
            let id: Int
            let username: String
            let name: String?
            let avatarUrl: URL?
        }
        let (data, _) = try await HTTP.sendAuthorized(
            URLRequest(url: instance.appending(path: "api/v4/user")),
            accessToken: accessToken
        )
        let user = try HTTP.decode(User.self, from: data)
        return Account(
            id: "gitlab:\(instance.absoluteString):\(user.id)",
            provider: .gitlab(instance: instance, clientID: clientID),
            login: user.username,
            name: user.name,
            avatarURL: user.avatarUrl
        )
    }

    func fetchContributions(accessToken: String) async throws
        -> [ContributionDay]
    {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let dayCount =
            Self.fullWeeks * 7 + calendar.component(.weekday, from: today)
        let days = (0..<dayCount).reversed().compactMap {
            calendar.date(byAdding: .day, value: -$0, to: today)
                .map(calendar.startOfDay)
        }

        let events = try await fetchEvents(
            since: days[0],
            accessToken: accessToken
        )
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [
            .withInternetDateTime, .withFractionalSeconds,
        ]

        var counts: [Date: Int] = [:]
        for event in events where event.isContribution {
            guard let date = formatter.date(from: event.createdAt) else {
                continue
            }
            counts[calendar.startOfDay(for: date), default: 0] += 1
        }
        return days.map {
            ContributionDay(date: $0, contributionCount: counts[$0] ?? 0)
        }
    }

    private struct Event: Decodable, Hashable {
        let id: Int
        let actionName: String
        let targetType: String?
        let createdAt: String

        var isContribution: Bool {
            switch actionName {
            case "pushed to", "pushed new", "deleted", "commented on":
                return true
            case "opened", "closed", "accepted", "approved", "added",
                "updated", "removed":
                return [
                    "Issue", "WorkItem", "MergeRequest",
                    "DesignManagement::Design",
                ].contains(targetType)
            default:
                return false
            }
        }
    }

    private func fetchEvents(since start: Date, accessToken: String)
        async throws -> Set<Event>
    {
        // `after` excludes its own day and uses the server's time zone.
        let dayBeforeLast = start.addingTimeInterval(-2 * 24 * 60 * 60)
        let after = dayBeforeLast.formatted(
            Date.ISO8601FormatStyle(timeZone: .current).year().month().day()
        )
        let fetchPage = { @Sendable (page: Int) in
            try await fetchEvents(
                after: after,
                page: page,
                accessToken: accessToken
            )
        }

        let first = try await fetchPage(1)
        var events = first.events
        var pages = stride(from: 2, through: first.totalPages, by: 1)
            .makeIterator()

        try await withThrowingTaskGroup(of: Set<Event>.self) { group in
            for _ in 0..<Self.maxConcurrentRequests {
                guard let page = pages.next() else { break }
                group.addTask { try await fetchPage(page).events }
            }
            for try await pageEvents in group {
                events.formUnion(pageEvents)
                if let page = pages.next() {
                    group.addTask { try await fetchPage(page).events }
                }
            }
        }
        return events
    }

    private func fetchEvents(after: String, page: Int, accessToken: String)
        async throws -> (events: Set<Event>, totalPages: Int)
    {
        let url = instance.appending(path: "api/v4/events").appending(
            queryItems: [
                URLQueryItem(name: "after", value: after),
                URLQueryItem(name: "page", value: String(page)),
                URLQueryItem(name: "per_page", value: String(Self.pageSize)),
            ]
        )
        let (data, response) = try await HTTP.sendAuthorized(
            URLRequest(url: url),
            accessToken: accessToken
        )

        let nextPage = response.value(forHTTPHeaderField: "X-Next-Page")
        let totalPages = response.value(forHTTPHeaderField: "X-Total-Pages")
            .flatMap(Int.init)
        return (
            events: try HTTP.decode(Set<Event>.self, from: data),
            totalPages: (nextPage ?? "").isEmpty
                ? 1 : min(totalPages ?? Self.maxPages, Self.maxPages)
        )
    }
}
