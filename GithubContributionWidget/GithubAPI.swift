import Foundation

struct GitHubAPI {
    static let endpoint = URL(string: "https://api.github.com/graphql")!

    static func fetchContributions(accountID: String) async throws
        -> [ContributionDay]
    {
        let store = AccountStore.shared
        let token = try await store.accessToken(for: accountID)
        do {
            return try await fetchContributions(token: token)
        } catch GitHubAuthError.unauthorized {
            let newToken = try await store.accessToken(
                for: accountID,
                rejected: token
            )
            return try await fetchContributions(token: newToken)
        }
    }

    private static func fetchContributions(token: String) async throws
        -> [ContributionDay]
    {
        let query = """
            {
              viewer {
                contributionsCollection {
                  contributionCalendar {
                    weeks {
                      contributionDays {
                        date
                        contributionCount
                      }
                    }
                  }
                }
              }
            }
            """

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.addValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")

        let body = ["query": query]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await GitHubAuth.session.data(for: request)
        try GitHubAuth.validate(response)

        let decoded = try JSONDecoder().decode(GraphQLResponse.self, from: data)
        let weeks = decoded.data.viewer.contributionsCollection
            .contributionCalendar.weeks
        let days = weeks.flatMap { $0.contributionDays }

        let formatter: DateFormatter = {
            let f = DateFormatter()
            f.dateFormat = "yyyy-MM-dd"
            f.locale = Locale(identifier: "en_US_POSIX")
            return f
        }()

        return days.compactMap {
            guard let date = formatter.date(from: $0.date) else { return nil }
            return ContributionDay(
                date: date,
                contributionCount: $0.contributionCount
            )
        }
    }
}

struct GraphQLResponse: Codable {
    let data: GitHubData
}

struct GitHubData: Codable {
    let viewer: GitHubUser
}

struct GitHubUser: Codable {
    let contributionsCollection: ContributionsCollection
}

struct ContributionsCollection: Codable {
    let contributionCalendar: ContributionCalendar
}

struct ContributionCalendar: Codable {
    let weeks: [Week]
}

struct Week: Codable {
    let contributionDays: [ContributionDayData]
}

struct ContributionDayData: Codable {
    let date: String
    let contributionCount: Int
}
