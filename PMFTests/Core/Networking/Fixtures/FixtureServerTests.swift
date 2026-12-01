//
//  FixtureServerTests.swift
//  PMFTests
//
//  The JSON fixtures decode through the real `APIClient` and `JSONCoding`, and the fixture
//  server answers like the backend would (routes, writes, errors, date shift).
//

import Foundation
import Testing
@testable import PMF

@MainActor
struct FixtureServerTests {
    private func client(_ scenario: FixtureScenario = .regular) -> APIClient {
        .fixtures(FixtureServer(scenario: scenario, latency: .zero))
    }

    @Test(arguments: [FixtureScenario.regular, .distanceGoal, .durationGoal, .newUser, .noGoal, .empty])
    func everyFixtureDecodes(scenario: FixtureScenario) async throws {
        let api = client(scenario)
        _ = try await api.send(.pools())
        _ = try await api.send(.pool(id: 1))
        _ = try await api.send(.myProfile)
        _ = try await api.send(.mySwims())
        _ = try await api.send(.myPlannedSwims())
        _ = try await api.send(.myGoal)
        _ = try await api.send(.myCFlo())
        _ = try await api.send(.myBuddies)
    }

    @Test func regularFixturesHaveData() async throws {
        let api = client()
        #expect(try await api.send(.pools()).count == 14)
        #expect(try await api.send(.pools()).allSatisfy { $0.days.count == 7 })
        #expect(try await api.send(.mySwims()).items.count > 100)
        #expect(try await api.send(.myPlannedSwims()).items.count == 15)
        #expect(try await api.send(.myGoal).goal?.type == "frequency")
        #expect(try await api.send(.myGoal).goal?.goalValue == 5)
        #expect(try await api.send(.myCFlo()).count == 30)
        #expect(try await api.send(.myBuddies).count == 4)
    }

    @Test func scenariosSwapFiles() async throws {
        #expect(try await client(.noGoal).send(.myGoal).goal == nil)
        #expect(try await client(.noGoal).send(.mySwims()).items.isEmpty)
        #expect(try await client(.distanceGoal).send(.myGoal).goal?.type == "distance_meters")
        #expect(try await client(.empty).send(.myBuddies).isEmpty)
    }

    @Test func poolByID() async throws {
        let api = client()
        let detail = try await api.send(.pool(id: 1))
        #expect(detail.pool.name == "Piscine Test Ville-Marie")
        #expect(!detail.periods.isEmpty)
        #expect(detail.upcoming.count == 1)
        await #expect(throws: APIError.http(status: 404, code: "not_found", detail: "not_found")) {
            try await api.send(.pool(id: 999))
        }
    }

    @Test func savingAndDeletingASwim() async throws {
        let repository = APIMySwimsRepository(client: client(.empty))
        let start = try #require(Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: 7)))
        let swim = SwimSession(
            startedAt: start,
            location: .pool(id: CatalogMapping.appPoolID(3), name: "Piscine Test Rosemont (extérieure)"),
            items: [.exercise(SwimExercise(stroke: .frontCrawl, metres: 1000, durationSeconds: 1200))]
        )

        try await repository.saveSession(swim)
        #expect(try await repository.fetchSessions() == [swim])

        var edited = swim
        edited.notes = "Edited"
        try await repository.saveSession(edited)
        #expect(try await repository.fetchSessions() == [edited])

        try await repository.deleteSession(id: swim.id)
        #expect(try await repository.fetchSessions().isEmpty)
    }

    @Test func workoutStepsKeepTheAppsIDs() async throws {
        let repository = APIMySwimsRepository(client: client(.empty))
        let start = try #require(Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: 7)))
        let swim = SwimSession(
            startedAt: start,
            items: [.set(SwimSet(rounds: 2, items: [
                .exercise(SwimExercise(stroke: .kick, metres: 50)),
                .rest(SwimRest(seconds: 15)),
            ]))]
        )

        try await repository.saveSession(swim)
        #expect(try await repository.fetchSessions().first == swim)
    }

    @Test func theServerWorksOutTotals() async throws {
        let api = client(.empty)
        let id = UUID()
        let body = SwimSaveDTO(
            startedAt: Date(timeIntervalSinceNow: -3600), poolLengthMeters: 25,
            workout: WorkoutDTO(items: [
                WorkoutItemDTO(type: "exercise", id: UUID(), stroke: "front_crawl", distanceMeters: 100,
                               durationSeconds: 120, repeatCount: 2, restAfterSeconds: 30),
            ])
        )
        let stored = try await api.send(try .saveSwim(id: id, body))
        // 2 × 100 m; 2 × 120 s plus the rest between them (the last rest ends the swim).
        #expect(stored.totalMeters == 200)
        #expect(stored.totalSeconds == 270)
        #expect(stored.id == id)
    }

    @Test func otherPoolWithoutANameIsSavedAsNoPool() async throws {
        let repository = APIMySwimsRepository(client: client(.empty))
        let start = try #require(Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: 7)))
        let swim = SwimSession(
            startedAt: start,
            location: .other(name: "  "),
            items: [.exercise(SwimExercise(metres: 500))]
        )

        try await repository.saveSession(swim)
        #expect(try await repository.fetchSessions().first?.location == nil)
    }

    @Test func declinedRequestsAreKeptButNotShown() async throws {
        let repository = APISwimBuddyRepository(client: client())
        let incoming = try #require(try await repository.fetchBuddies().first { $0.status == .pendingIncoming })

        try await repository.decline(incoming.id)

        #expect(try await !repository.fetchBuddies().contains { $0.id == incoming.id })
        // Asking them afterwards starts over with a new request.
        let request = try await repository.sendRequest(toUsername: incoming.username)
        #expect(request.status == .pendingOutgoing)
    }

    @Test func savingAGoalReplacesIt() async throws {
        let repository = APIGoalRepository(client: client(.noGoal))
        #expect(try await repository.fetchGoal() == nil)
        try await repository.saveGoal(WeeklyGoal(kind: .duration, target: 90))
        #expect(try await repository.fetchGoal() == WeeklyGoal(kind: .duration, target: 90))
    }

    @Test func unknownRouteIs404() async {
        await #expect(throws: APIError.http(status: 404, code: "Not Found", detail: "Not Found")) {
            try await client().send(Endpoint<EmptyResponse>(.get, "me/nothing-here"))
        }
    }
}

struct FixtureShiftTests {
    private let montreal = WireFormat.montreal

    private func noon(_ day: Int) -> Date {
        montreal.date(from: DateComponents(year: 2026, month: 11, day: day, hour: 12))!
    }

    @Test func countsWholeDaysFromTheReferenceDay() {
        #expect(FixtureShift(referenceDay: "2026-11-22", now: noon(22)).days == 0)
        #expect(FixtureShift(referenceDay: "2026-11-22", now: noon(25)).days == 3)
        #expect(FixtureShift(referenceDay: "2026-11-22", now: noon(20)).days == -2)
    }

    @Test func movesDatesTimestampsAndWeekdaysTogether() throws {
        let shift = FixtureShift(referenceDay: "2026-11-22", now: noon(25))
        let input: [String: Any] = [
            "weekday": "wednesday",
            "cancelled_on": "2026-11-25",
            "last_verified_at": "2026-11-21T12:00:00-05:00",
            "week_start": "2026-11-22",
            "start_time": "17:00:00",
            "name": "Piscine Test",
        ]
        let output = try #require(shift.apply(to: input) as? [String: Any])

        #expect(output["weekday"] as? String == "saturday")
        #expect(output["cancelled_on"] as? String == "2026-11-28")
        #expect(output["last_verified_at"] as? String == "2026-11-24T12:00:00-05:00")
        #expect(output["week_start"] as? String == "2026-11-22") // 3 days is less than a week
        #expect(output["start_time"] as? String == "17:00:00")
        #expect(output["name"] as? String == "Piscine Test")
    }

    @Test func weekStartsMoveByWholeWeeks() throws {
        let shift = FixtureShift(referenceDay: "2026-11-22", now: noon(22).addingTimeInterval(10 * 86_400))
        let output = try #require(shift.apply(to: ["week_start": "2026-11-22"]) as? [String: Any])
        #expect(output["week_start"] as? String == "2026-11-29")
    }

    @Test func keepsWallClockTimeAcrossDaylightSaving() throws {
        // 2026-11-01 is the end of daylight saving time in Montréal.
        let shift = FixtureShift(referenceDay: "2026-10-30", now: noon(2))
        let output = try #require(shift.apply(to: ["t": "2026-10-30T18:00:00-04:00"]) as? [String: Any])
        #expect(output["t"] as? String == "2026-11-02T18:00:00-05:00")
    }
}
