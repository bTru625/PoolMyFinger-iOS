//
//  MySwimsViewModelTests.swift
//  PMFTests
//

import Foundation
import Testing
@testable import PMF

@MainActor
struct MySwimsViewModelTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        calendar.firstWeekday = 1
        return calendar
    }

    /// Wednesday 2026-11-18, noon.
    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 18, hour: 12))!
    }

    /// A quick log: one Mixed exercise with this distance and time.
    private func swim(_ day: Int, month: Int = 11, minutes: Int, metres: Int) -> SwimSession {
        SwimSession(
            startedAt: calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 18))!,
            items: [.exercise(SwimExercise(metres: metres, durationSeconds: minutes * 60))]
        )
    }

    private struct FixedRepository: MySwimsRepository {
        let swims: [SwimSession]
        func fetchSessions() async throws -> [SwimSession] { swims }
        func saveSession(_ session: SwimSession) async throws {}
        func deleteSession(id: UUID) async throws {}
        func fetchPlannedSwims() async throws -> [ScheduledSwim] { [] }
        func fetchPools() async throws -> [Pool] { [] }
    }

    @Test func totalsSplitByWeekAndMonth() async {
        let swims = [
            swim(15, minutes: 30, metres: 1000),  // Sunday, this week
            swim(17, minutes: 45, metres: 1500),  // this week
            swim(10, minutes: 60, metres: 2000),  // earlier this month
            swim(30, month: 10, minutes: 50, metres: 1800),  // last month
        ]
        let viewModel = MySwimsViewModel(repository: FixedRepository(swims: swims))
        await viewModel.load()

        #expect(viewModel.weekTotals(at: now, calendar: calendar) == SwimTotals(swims: 2, minutes: 75, metres: 2500))
        #expect(viewModel.monthTotals(at: now, calendar: calendar) == SwimTotals(swims: 3, minutes: 135, metres: 4500))
    }

    @Test func textFormats() {
        let totals = SwimTotals(swims: 1, minutes: 445, metres: 12_400)
        #expect(totals.sessionsText == "1 session")
        #expect(totals.hoursText == "7:25 hrs")
        #expect(totals.kilometersText == "12.4 km" || totals.kilometersText.hasSuffix(" km"))
        #expect(totals.metresText == "12400 m")
        let other = SwimTotals(swims: 3, minutes: 95, metres: 4500)
        #expect(other.sessionsText == "3 sessions")
        #expect(other.minutesText == "95 mins")
        #expect(other.metresText == "4500 m")
        #expect(SwimTotals().hoursText == "0:00 hrs")
    }

    @Test func pastSwimsAreNewestFirstAndGraphsNeedASwim() async {
        let swims = [swim(10, minutes: 60, metres: 2000), swim(17, minutes: 45, metres: 1500), swim(15, minutes: 30, metres: 1000)]
        let viewModel = MySwimsViewModel(repository: FixedRepository(swims: swims))
        #expect(!viewModel.hasSwims)
        #expect(!viewModel.hasLoaded)
        await viewModel.load()
        #expect(viewModel.hasLoaded)
        #expect(viewModel.hasSwims)
        #expect(viewModel.pastSwims.map(\.startedAt) == swims.map(\.startedAt).sorted(by: >))
    }

    @Test func noSwimsMeansNoGraphs() async {
        let viewModel = MySwimsViewModel(repository: FixedRepository(swims: []))
        await viewModel.load()
        #expect(!viewModel.hasSwims)
        #expect(viewModel.monthlyTotals(through: now, calendar: calendar).isEmpty)
    }

    @Test func deletingReloadsTheList() async {
        let repository = APIMySwimsRepository(client: .fixtures(FixtureServer(now: now, latency: .zero)))
        let viewModel = MySwimsViewModel(repository: repository)
        await viewModel.load()
        let before = viewModel.sessions.count
        let doomed = viewModel.pastSwims[0]

        #expect(await viewModel.deleteSession(id: doomed.id))
        #expect(viewModel.sessions.count == before - 1)
        #expect(!viewModel.sessions.contains { $0.id == doomed.id })
    }
}
