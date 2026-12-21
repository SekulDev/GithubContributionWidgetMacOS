import Foundation
import Testing

struct AccountTests {
    @Test func accountSavedBeforeProvidersExistedBelongsToGitHub() throws {
        let json = """
            {
              "id": "1",
              "login": "octocat",
              "needsReauthorization": false
            }
            """

        let account = try JSONDecoder().decode(
            Account.self,
            from: Data(json.utf8)
        )

        #expect(account.provider == .github)
        #expect(account.login == "octocat")
    }

    @Test(arguments: [Account.github, .gitlab])
    func survivesEncoding(account: Account) throws {
        let data = try JSONEncoder().encode(account)

        #expect(try JSONDecoder().decode(Account.self, from: data) == account)
    }

    @Test func labelTellsServicesApart() {
        #expect(Account.github.label == "octocat (GitHub)")
        #expect(Account.gitlab.label == "tanuki (gitlab.example.com)")
    }

    @Test func profileURLPointsToTheAccountsInstance() {
        #expect(
            Account.github.profileURL.absoluteString
                == "https://github.com/octocat"
        )
        #expect(
            Account.gitlab.profileURL.absoluteString
                == "https://gitlab.example.com/tanuki"
        )
    }
}
