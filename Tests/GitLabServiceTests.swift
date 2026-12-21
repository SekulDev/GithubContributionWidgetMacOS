import Foundation
import Testing

struct GitLabServiceTests {
    private let service = GitLabService(
        instance: .selfHosted,
        clientID: "app-id"
    )

    @Test(arguments: [
        ("gitlab.com", "https://gitlab.com"),
        ("  https://GitLab.com/ \n", "https://gitlab.com"),
        ("HTTPS://gitlab.com", "https://gitlab.com"),
        ("https://gitlab.com:443", "https://gitlab.com"),
        ("gitlab.example.com:8443", "https://gitlab.example.com:8443"),
        ("https://example.com/gitlab//", "https://example.com/gitlab"),
        ("https://user:pass@example.com/?a=b#c", "https://example.com"),
    ])
    func normalizesInstanceAddress(input: String, expected: String) {
        #expect(
            GitLabService.instanceURL(from: input)?.absoluteString == expected
        )
    }

    @Test(arguments: ["", "  ", "https://", "http://gitlab.com", "ftp://a.b"])
    func rejectsInvalidInstanceAddress(input: String) {
        #expect(GitLabService.instanceURL(from: input) == nil)
    }

    @Test func nameShowsTheHostOfSelfHostedInstances() {
        let gitlabCom = GitLabService(
            instance: GitLabService.defaultInstance,
            clientID: "app-id"
        )

        #expect(gitlabCom.name == "GitLab")
        #expect(service.name == "gitlab.example.com")
    }

    @Test func signsInOnTheInstance() {
        let oauth = GitLabService(
            instance: URL(string: "https://example.com/gitlab")!,
            clientID: "app-id"
        ).oauth

        #expect(oauth.clientID == "app-id")
        #expect(
            oauth.deviceCodeURL.absoluteString
                == "https://example.com/gitlab/oauth/authorize_device"
        )
        #expect(
            oauth.tokenURL.absoluteString
                == "https://example.com/gitlab/oauth/token"
        )
        #expect(oauth.scope == "read_user")
    }

    @Test func accountIDIncludesTheInstance() async throws {
        let server = FakeServer(
            FakeResponse(
                body: """
                    {
                      "id": 1,
                      "username": "tanuki",
                      "name": "Tanuki",
                      "avatar_url": null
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
                    id: "gitlab:https://gitlab.example.com:1",
                    provider: .gitlab(
                        instance: .selfHosted,
                        clientID: "app-id"
                    ),
                    login: "tanuki",
                    name: "Tanuki",
                    avatarURL: nil
                )
        )
        let request = try #require(server.requests.first)
        #expect(
            request.url.absoluteString
                == "https://gitlab.example.com/api/v4/user"
        )
        #expect(request.bearerToken == "token")
    }
}
