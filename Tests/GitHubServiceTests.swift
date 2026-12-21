import Foundation
import Testing

struct GitHubServiceTests {
    private let service = GitHubService()

    @Test func signsInOnGitHubWithoutAScope() {
        let oauth = service.oauth

        #expect(oauth.clientID == Config.githubClientID)
        #expect(
            oauth.deviceCodeURL.absoluteString
                == "https://github.com/login/device/code"
        )
        #expect(
            oauth.tokenURL.absoluteString
                == "https://github.com/login/oauth/access_token"
        )
        #expect(oauth.scope == nil)
    }

    @Test func fetchesAccount() async throws {
        let server = FakeServer(
            FakeResponse(
                body: """
                    {
                      "id": 583231,
                      "login": "octocat",
                      "name": null,
                      "avatar_url": "https://example.com/octocat.png"
                    }
                    """
            )
        )

        let account = try await server.run {
            try await service.fetchAccount(accessToken: "token")
        }

        #expect(
            account
                == Account(
                    id: "583231",
                    provider: .github,
                    login: "octocat",
                    name: nil,
                    avatarURL: URL(string: "https://example.com/octocat.png")
                )
        )
        let request = try #require(server.requests.first)
        #expect(request.url.absoluteString == "https://api.github.com/user")
        #expect(request.bearerToken == "token")
    }

    @Test func fetchesContributionsInOrder() async throws {
        let server = FakeServer(
            FakeResponse(
                body: """
                    {"data": {"viewer": {"contributionsCollection": {
                      "contributionCalendar": {"weeks": [
                        {"contributionDays": [
                          {"date": "2026-01-03", "contributionCount": 2}
                        ]},
                        {"contributionDays": [
                          {"date": "2026-01-04", "contributionCount": 0},
                          {"date": "2026-01-05", "contributionCount": 7}
                        ]}
                      ]}
                    }}}}
                    """
            )
        )

        let days = try await server.run {
            try await service.fetchContributions(accessToken: "token")
        }

        #expect(days.map(\.contributionCount) == [2, 0, 7])
        let calendar = Calendar.current
        let first = calendar.date(
            from: DateComponents(year: 2026, month: 1, day: 3)
        )
        #expect(days.first?.date == first)

        let request = try #require(server.requests.first)
        #expect(request.method == "POST")
        #expect(request.url.absoluteString == "https://api.github.com/graphql")
        #expect(request.bearerToken == "token")
        let body = try JSONDecoder().decode(
            [String: String].self,
            from: request.body
        )
        #expect(body["query"]?.contains("contributionCalendar") == true)
    }

    @Test func rejectedTokenIsReportedAsUnauthorized() async {
        let server = FakeServer(FakeResponse(body: "{}", status: 401))

        await #expect(throws: HTTPError.unauthorized) {
            try await server.run {
                try await service.fetchContributions(accessToken: "token")
            }
        }
    }
}
