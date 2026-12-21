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
}
