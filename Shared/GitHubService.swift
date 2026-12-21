import Foundation

nonisolated struct GitHubService: ContributionService {
    let name = "GitHub"
    let webURL = URL(string: "https://github.com")!
    private let apiURL = URL(string: "https://api.github.com")!

    var oauth: OAuthClient {
        OAuthClient(
            clientID: Config.githubClientID,
            deviceCodeURL: webURL.appending(path: "login/device/code"),
            tokenURL: webURL.appending(path: "login/oauth/access_token")
        )
    }

    func fetchAccount(accessToken: String) async throws -> Account {
        struct User: Decodable {
            let id: Int
            let login: String
            let name: String?
            let avatarUrl: URL?
        }
        let (data, _) = try await HTTP.sendAuthorized(
            URLRequest(url: apiURL.appending(path: "user")),
            accessToken: accessToken
        )
        let user = try HTTP.decode(User.self, from: data)
        return Account(
            id: String(user.id),
            provider: .github,
            login: user.login,
            name: user.name,
            avatarURL: user.avatarUrl
        )
    }

    func fetchContributions(accessToken: String) async throws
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

        var request = URLRequest(url: apiURL.appending(path: "graphql"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(["query": query])

        let (data, _) = try await HTTP.sendAuthorized(
            request,
            accessToken: accessToken
        )
        let weeks = try HTTP.decode(GraphQLResponse.self, from: data)
            .data.viewer.contributionsCollection.contributionCalendar.weeks

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")

        return weeks.flatMap(\.contributionDays).compactMap { day in
            formatter.date(from: day.date).map {
                ContributionDay(
                    date: $0,
                    contributionCount: day.contributionCount
                )
            }
        }
    }

    private struct GraphQLResponse: Decodable {
        let data: Payload

        struct Payload: Decodable {
            let viewer: Viewer
        }

        struct Viewer: Decodable {
            let contributionsCollection: ContributionsCollection
        }

        struct ContributionsCollection: Decodable {
            let contributionCalendar: ContributionCalendar
        }

        struct ContributionCalendar: Decodable {
            let weeks: [Week]
        }

        struct Week: Decodable {
            let contributionDays: [Day]
        }

        struct Day: Decodable {
            let date: String
            let contributionCount: Int
        }
    }
}
