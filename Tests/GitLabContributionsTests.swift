import Foundation
import Testing

struct GitLabContributionsTests {
    private let service = GitLabService(
        instance: .selfHosted,
        clientID: "app-id"
    )
    private let calendar = Calendar.current
    private let today = Calendar.current.startOfDay(for: Date())

    @Test func returnsConsecutiveDaysFromSundayToToday() async throws {
        let days = try await contributions(from: FakeServer(page([])))

        let first = try #require(days.first)
        #expect(calendar.component(.weekday, from: first.date) == 1)
        #expect(days.last?.date == today)
        #expect((141...147).contains(days.count))
        #expect(days.allSatisfy { $0.contributionCount == 0 })
        for (day, next) in zip(days, days.dropFirst()) {
            #expect(
                calendar.date(byAdding: .day, value: 1, to: day.date)
                    .map(calendar.startOfDay) == next.date
            )
        }
    }

    @Test func requestsEventsWithAMarginBeforeTheFirstDay() async throws {
        let server = FakeServer(page([]))

        let days = try await contributions(from: server)

        let request = try #require(server.requests.first)
        #expect(server.requests.count == 1)
        #expect(request.url.path() == "/api/v4/events")
        #expect(request.bearerToken == "token")
        #expect(request.query["page"] == "1")
        #expect(request.query["per_page"] == "100")
        let after = try Date(
            #require(request.query["after"]),
            strategy: Date.ISO8601FormatStyle(timeZone: .current)
                .year().month().day()
        )
        let margin = calendar.dateComponents(
            [.day],
            from: after,
            to: try #require(days.first).date
        )
        #expect(margin.day == 2)
    }

    @Test func countsEventsOnTheirLocalDay() async throws {
        let yesterday = try #require(
            calendar.date(byAdding: .day, value: -1, to: today)
        )
        let longAgo = try #require(
            calendar.date(byAdding: .day, value: -200, to: today)
        )
        let server = FakeServer(
            page([
                event(1, at: today),
                event(2, at: today.addingTimeInterval(-0.5)),
                event(3, at: calendar.startOfDay(for: yesterday)),
                event(4, at: longAgo),
            ])
        )

        let days = try await contributions(from: server)

        #expect(days.suffix(3).map(\.contributionCount) == [0, 2, 1])
        #expect(total(days) == 3)
    }

    @Test(
        arguments: [
            ("pushed to", nil),
            ("pushed new", nil),
            ("deleted", nil),
            ("commented on", "Note"),
            ("opened", "Issue"),
            ("opened", "WorkItem"),
            ("accepted", "MergeRequest"),
            ("approved", "MergeRequest"),
            ("added", "DesignManagement::Design"),
        ] as [(String, String?)])
    func countsContributions(action: String, target: String?) async throws {
        let server = FakeServer(
            page([event(1, action: action, target: target, at: today)])
        )

        #expect(total(try await contributions(from: server)) == 1)
    }

    @Test(
        arguments: [
            ("opened", "Milestone"),
            ("closed", nil),
            ("joined", nil),
            ("created", "Project"),
        ] as [(String, String?)])
    func ignoresOtherEvents(action: String, target: String?) async throws {
        let server = FakeServer(
            page([event(1, action: action, target: target, at: today)])
        )

        #expect(total(try await contributions(from: server)) == 0)
    }

    @Test func countsEventsRepeatedAcrossPagesOnce() async throws {
        let pages = [
            "1": page([event(1, at: today), event(2, at: today)], of: 3),
            "2": page([event(2, at: today), event(3, at: today)], of: 3),
            "3": page([event(3, at: today), event(4, at: today)], of: 3),
        ]
        let server = FakeServer { request in
            try #require(pages[request.query["page"] ?? ""])
        }

        let days = try await contributions(from: server)

        #expect(total(days) == 4)
        #expect(requestedPages(server) == [1, 2, 3])
    }

    @Test(arguments: ["250", nil])
    func stopsAtOneHundredPages(totalPages: String?) async throws {
        var headers = ["X-Next-Page": "2"]
        headers["X-Total-Pages"] = totalPages
        let server = FakeServer(FakeResponse(body: "[]", headers: headers))

        _ = try await contributions(from: server)

        #expect(requestedPages(server) == Array(1...100))
    }

    @Test func failedPageFailsTheWholeRequest() async {
        let first = page([event(1, at: today)], of: 3)
        let server = FakeServer { request in
            request.query["page"] == "3"
                ? FakeResponse(body: "{}", status: 401) : first
        }

        await #expect(throws: HTTPError.unauthorized) {
            try await contributions(from: server)
        }
    }

    private func contributions(from server: FakeServer) async throws
        -> [ContributionDay]
    {
        try await server.run {
            try await service.fetchContributions(accessToken: "token")
        }
    }

    private func total(_ days: [ContributionDay]) -> Int {
        days.compactMap(\.contributionCount).reduce(0, +)
    }

    private func requestedPages(_ server: FakeServer) -> [Int] {
        server.requests.compactMap { $0.query["page"].flatMap(Int.init) }
            .sorted()
    }

    private func page(_ events: [String], of total: Int = 1) -> FakeResponse {
        FakeResponse(
            body: "[\(events.joined(separator: ","))]",
            headers: [
                "X-Next-Page": total > 1 ? "2" : "",
                "X-Total-Pages": String(total),
            ]
        )
    }

    private func event(
        _ id: Int,
        action: String = "pushed to",
        target: String? = nil,
        at date: Date
    ) -> String {
        let createdAt = date.formatted(
            .iso8601.year().month().day().time(includingFractionalSeconds: true)
                .timeZone(separator: .omitted)
        )
        return """
            {
              "id": \(id),
              "action_name": "\(action)",
              "target_type": \(target.map { "\"\($0)\"" } ?? "null"),
              "created_at": "\(createdAt)"
            }
            """
    }
}
