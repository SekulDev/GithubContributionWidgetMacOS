import Foundation
import Testing

extension SecureEnclaveTests {
    struct ContributionAPITests {
        @Test func usesTheSavedToken() async throws {
            let server = FakeServer(FakeResponse(body: "[]"))

            try await fetch(from: server)

            #expect(server.requests.map(\.bearerToken) == ["access"])
        }

        @Test func refreshesARejectedTokenAndTriesAgain() async throws {
            let server = FakeServer { request in
                if request.url.path() == "/oauth/token" {
                    return .tokens(access: "new")
                }
                return request.bearerToken == "new"
                    ? FakeResponse(body: "[]")
                    : FakeResponse(body: "{}", status: 401)
            }

            try await fetch(from: server)

            #expect(
                server.requests.map(\.bearerToken) == ["access", nil, "new"])
        }

        @Test func givesUpWhenTheNewTokenIsRejectedToo() async {
            let server = FakeServer { request in
                request.url.path() == "/oauth/token"
                    ? .tokens(access: "new")
                    : FakeResponse(body: "{}", status: 401)
            }

            await #expect(throws: HTTPError.unauthorized) {
                try await fetch(from: server)
            }
            #expect(server.requests.count == 3)
        }

        @Test func otherErrorsDoNotRefreshTheToken() async {
            let server = FakeServer(FakeResponse(body: "{}", status: 500))

            await #expect(throws: HTTPError(status: 500)) {
                try await fetch(from: server)
            }
            #expect(server.requests.count == 1)
        }

        @Test func removedAccountIsReported() async throws {
            try await withTemporaryStore { store in
                await #expect(throws: AccountStoreError.accountNotFound) {
                    try await ContributionAPI.fetchContributions(
                        accountID: "missing",
                        store: store
                    )
                }
            }
        }

        @Test func combinesTheChosenAccounts() async throws {
            let today = Calendar.current.startOfDay(for: Date())
            let server = FakeServer { request in
                request.url.path() == "/graphql"
                    ? .githubCalendar(date: today, count: 3)
                    : .gitlabEvent(date: today)
            }

            let days = try await combine(
                [Account.github.label, Account.gitlab.label],
                from: server
            )

            #expect(days.map(\.date) == [today])
            #expect(days.map(\.contributionCount) == [4])
        }

        @Test func anAccountChosenTwiceCountsOnce() async throws {
            let today = Calendar.current.startOfDay(for: Date())
            let server = FakeServer(.githubCalendar(date: today, count: 3))

            let days = try await combine(
                [Account.github.label, Account.github.label],
                from: server
            )

            #expect(days.map(\.contributionCount) == [3])
            #expect(server.requests.count == 1)
        }

        @Test func aFailingAccountIsNamedInsteadOfLeftOut() async throws {
            let server = FakeServer { request in
                request.url.path() == "/graphql"
                    ? .githubCalendar(date: Date(), count: 3)
                    : FakeResponse(body: "{}", status: 500)
            }

            let error = await #expect(throws: AccountFetchError.self) {
                try await combine(
                    [Account.github.label, Account.gitlab.label],
                    from: server
                )
            }

            #expect(error?.label == Account.gitlab.label)
            #expect(error?.reason as? HTTPError == HTTPError(status: 500))
        }

        @Test func aRemovedAccountIsNamed() async throws {
            let server = FakeServer(.githubCalendar(date: Date(), count: 3))

            let error = await #expect(throws: AccountFetchError.self) {
                try await combine(
                    [Account.github.label, "missing"],
                    from: server
                )
            }

            #expect(error?.label == "missing")
            #expect(
                error?.reason as? AccountStoreError == .accountNotFound
            )
        }

        private func combine(_ labels: [String], from server: FakeServer)
            async throws -> [ContributionDay]
        {
            try await withTemporaryStore { store in
                try await store.save(.github, tokens: .fixture())
                try await store.save(.gitlab, tokens: .fixture())
                return try await server.run {
                    try await ContributionAPI.fetchContributions(
                        accountLabels: labels,
                        store: store
                    )
                }
            }
        }

        private func fetch(from server: FakeServer) async throws {
            try await withTemporaryStore { store in
                try await store.save(.gitlab, tokens: .fixture())
                _ = try await server.run {
                    try await ContributionAPI.fetchContributions(
                        accountID: Account.gitlab.id,
                        store: store
                    )
                }
            }
        }
    }
}

struct ContributionSumTests {
    private let start = Date(timeIntervalSinceReferenceDate: 0)

    @Test func addsUpTheSameDays() {
        let sum = ContributionAPI.sum([
            history([1, 0, 2]), history([4, 0, 0]),
        ])

        #expect(sum.map(\.contributionCount) == [5, 0, 2])
        #expect(sum.map(\.date) == history([0, 0, 0]).map(\.date))
    }

    @Test func startsWithTheShortestHistory() {
        let sum = ContributionAPI.sum([
            history([9, 9, 1, 2]), history([3, 4], firstDay: 2),
        ])

        #expect(sum.map(\.contributionCount) == [4, 6])
        #expect(sum.first?.date == day(2))
    }

    @Test func keepsADayThatOnlyOneAccountHasReached() {
        let sum = ContributionAPI.sum([history([1, 2, 3]), history([1, 2])])

        #expect(sum.map(\.contributionCount) == [2, 4, 3])
    }

    @Test func nothingToAddUp() {
        #expect(ContributionAPI.sum([]).isEmpty)
    }

    private func history(_ counts: [Int], firstDay: Int = 0)
        -> [ContributionDay]
    {
        counts.enumerated().map { index, count in
            ContributionDay(
                date: day(firstDay + index),
                contributionCount: count
            )
        }
    }

    private func day(_ number: Int) -> Date {
        start.addingTimeInterval(Double(number) * 24 * 60 * 60)
    }
}

extension FakeResponse {
    fileprivate static func githubCalendar(date: Date, count: Int)
        -> FakeResponse
    {
        let day = date.formatted(
            Date.ISO8601FormatStyle(timeZone: .current).year().month().day()
        )
        return FakeResponse(
            body: """
                {"data": {"viewer": {"contributionsCollection": {
                  "contributionCalendar": {"weeks": [{"contributionDays": [
                    {"date": "\(day)", "contributionCount": \(count)}
                  ]}]}
                }}}}
                """
        )
    }

    fileprivate static func gitlabEvent(date: Date) -> FakeResponse {
        let createdAt = date.formatted(
            Date.ISO8601FormatStyle(includingFractionalSeconds: true)
        )
        return FakeResponse(
            body: """
                [{
                  "id": 1,
                  "action_name": "pushed to",
                  "target_type": null,
                  "created_at": "\(createdAt)"
                }]
                """
        )
    }
}
