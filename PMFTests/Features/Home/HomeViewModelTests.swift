//
//  HomeViewModelTests.swift
//  PMFTests
//
//  Fictional swims and C.Flo scores. "Now" is fixed at Friday 2026-11-20, 1:00 pm, Montréal time.
//

import Foundation
import Testing
@testable import PMF

private struct FixedHomeRepository: HomeRepository {
    let dashboard: HomeDashboard
    func fetchDashboard() async throws -> HomeDashboard { dashboard }
}

@MainActor
struct HomeViewModelTests {
    private func calendar(firstWeekday: Int = 1) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        calendar.locale = Locale(identifier: "en_US")
        calendar.firstWeekday = firstWeekday
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 18) -> Date {
        calendar().date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private var now: Date { date(2026, 11, 20, hour: 13) }

    private func entries(_ ratings: [Int]) -> [CFloEntry] {
        ratings.enumerated().map { index, rating in
            CFloEntry(weekStart: date(2026, 10, 5 + index * 7, hour: 0), rating: rating)
        }
    }

    private func loaded(_ dashboard: HomeDashboard) async -> HomeViewModel {
        let viewModel = HomeViewModel(repository: FixedHomeRepository(dashboard: dashboard))
        await viewModel.load()
        return viewModel
    }

    // MARK: C.Flo and phrase

    @Test func noPhraseWithoutHistory() {
        #expect(CFloPhrases.phrase(for: []) == "")
        #expect(CFloPhrases.phrase(for: entries([1000])) == "")
        #expect(CFloPhrases.trend(for: entries([1000])) == nil)
    }

    @Test func trendFollowsTheLatestChange() {
        #expect(CFloPhrases.trend(for: entries([1000, 1020, 1030])) == .rising)
        #expect(CFloPhrases.trend(for: entries([1030, 1020])) == .falling)
        #expect(CFloPhrases.trend(for: entries([1020, 1020])) == .steady)
    }

    @Test func phraseComesFromTheTrendsCollection() {
        let phrase = CFloPhrases.phrase(for: entries([1000, 1020]), calendar: calendar())
        #expect(CFloPhrases.placeholders[.rising]?.contains(phrase) == true)
        #expect(CFloPhrases.phrase(for: entries([1000, 1020]), calendar: calendar()) == phrase)
    }

    @Test func scoreAndPhraseHiddenWithoutAGoal() async {
        let viewModel = await loaded(HomeDashboard(hasGoal: false, cfloHistory: entries([1000, 1020]), swims: []))
        #expect(viewModel.cflo == nil)
        #expect(viewModel.phrase == "")
    }

    @Test func scoreIsTheLatestWeek() async {
        let viewModel = await loaded(HomeDashboard(hasGoal: true, cfloHistory: entries([1000, 1040, 1032]), swims: []))
        #expect(viewModel.cflo == 1032)
        #expect(!viewModel.phrase.isEmpty)
    }

    @Test func trackerStartsOnMonth() async {
        let viewModel = await loaded(.empty)
        #expect(viewModel.trackerTab == .month)
    }

    // MARK: Next and upcoming swims

    private func swim(_ day: Int, hour: Int, status: ScheduledSwim.Status = .planned) -> ScheduledSwim {
        let start = date(2026, 11, day, hour: hour)
        return ScheduledSwim(
            poolID: UUID(),
            poolName: "Piscine Test \(day)-\(hour)",
            startsAt: start,
            endsAt: start.addingTimeInterval(3600),
            status: status
        )
    }

    @Test func nextSwimSkipsEndedAndCancelledSwims() async {
        let ended = swim(20, hour: 9)          // 9:00 to 10:00, before "now" (1:00 pm)
        let cancelled = swim(20, hour: 17, status: .cancelled)
        let later = swim(25, hour: 12)
        let soon = swim(21, hour: 12)
        let viewModel = await loaded(HomeDashboard(
            hasGoal: true, cfloHistory: [], swims: [],
            scheduledSwims: [later, ended, cancelled, soon]
        ))

        #expect(viewModel.nextSwim(at: now) == soon)
        #expect(viewModel.upcomingSwims(at: now) == [later])
    }

    @Test func swimInProgressIsTheNextSwim() async {
        let endsNow = swim(20, hour: 12)       // 12:00 to 1:00 pm: ends exactly at "now"
        let current = ScheduledSwim(
            poolID: UUID(), poolName: "Piscine Test En cours",
            startsAt: date(2026, 11, 20, hour: 12), endsAt: date(2026, 11, 20, hour: 14)
        )
        let viewModel = await loaded(HomeDashboard(
            hasGoal: true, cfloHistory: [], swims: [], scheduledSwims: [endsNow, current]
        ))

        #expect(viewModel.nextSwim(at: now) == current)
        #expect(current.dayLabel(at: now, calendar: calendar()) == "Now")
    }

    @Test func noSwimsMeansNoNextOrUpcoming() async {
        let viewModel = await loaded(.empty)
        #expect(viewModel.nextSwim(at: now) == nil)
        #expect(viewModel.upcomingSwims(at: now).isEmpty)
    }

    @Test func dayLabels() {
        let cal = calendar()
        #expect(swim(20, hour: 17).dayLabel(at: now, calendar: cal) == "Today")
        #expect(swim(21, hour: 9).dayLabel(at: now, calendar: cal) == "Tomorrow")
        #expect(swim(24, hour: 9).dayLabel(at: now, calendar: cal) != "Tomorrow")
    }

    // MARK: Month grid

    @Test func monthGridLaysOutNovember2026() async {
        let swims = [date(2026, 11, 2), date(2026, 11, 2, hour: 7), date(2026, 11, 19), date(2026, 10, 31)]
        let viewModel = await loaded(HomeDashboard(hasGoal: true, cfloHistory: [], swims: swims))

        // Nov 1, 2026 is a Sunday.
        let sundayFirst = viewModel.month(containing: now, calendar: calendar(firstWeekday: 1))
        #expect(sundayFirst.weekdaySymbols.first == "S")
        #expect(sundayFirst.cells.count == 30)
        #expect(sundayFirst.cells.first??.day == 1)

        let mondayFirst = viewModel.month(containing: now, calendar: calendar(firstWeekday: 2))
        #expect(mondayFirst.weekdaySymbols.first == "M")
        #expect(mondayFirst.cells.prefix(6).allSatisfy { $0 == nil })
        #expect(mondayFirst.cells[6]?.day == 1)

        let days = sundayFirst.cells.compactMap { $0 }
        #expect(days.filter(\.swam).map(\.day) == [2, 19])
        #expect(sundayFirst.swimDayCount == 2)
        #expect(days.filter(\.isToday).map(\.day) == [20])
    }

    // MARK: All Time

    @Test func monthlyCountsFillEmptyMonthsThroughNow() async {
        let swims = [date(2026, 9, 3), date(2026, 9, 10), date(2026, 9, 10, hour: 7), date(2026, 11, 2)]
        let viewModel = await loaded(HomeDashboard(hasGoal: true, cfloHistory: [], swims: swims))
        let counts = viewModel.monthlyCounts(through: now, calendar: calendar())

        #expect(counts.map(\.id) == ["2026-09", "2026-10", "2026-11"])
        #expect(counts.map(\.count) == [3, 0, 1])
        #expect(counts.map(\.isCurrent) == [false, false, true])
    }

    @Test func monthlyCountsEmptyWithNoSwims() async {
        let viewModel = await loaded(.empty)
        #expect(viewModel.monthlyCounts(through: now, calendar: calendar()).isEmpty)
    }

    @Test func chartTopIsOneAboveTheBestMonth() async {
        let swims = [date(2026, 9, 3), date(2026, 9, 10), date(2026, 9, 17), date(2026, 11, 2)]
        let viewModel = await loaded(HomeDashboard(hasGoal: true, cfloHistory: [], swims: swims))
        let counts = viewModel.monthlyCounts(through: now, calendar: calendar())

        #expect(HomeViewModel.chartYMax(for: counts) == 4)
        #expect(HomeViewModel.chartYMax(for: []) == 1)
    }
}

@MainActor
struct HomeWelcomeTests {
    private func loaded(_ dashboard: HomeDashboard) async -> HomeViewModel {
        struct Fixed: HomeRepository {
            let dashboard: HomeDashboard
            func fetchDashboard() async throws -> HomeDashboard { dashboard }
        }
        let viewModel = HomeViewModel(repository: Fixed(dashboard: dashboard))
        await viewModel.load()
        return viewModel
    }

    @Test func welcomeBackWhenThereIsHistory() async {
        let entry = CFloEntry(weekStart: .now, rating: 1000)
        let viewModel = await loaded(HomeDashboard(hasGoal: true, cfloHistory: [entry], swims: [], firstName: "Test"))
        #expect(viewModel.welcomeText == "Welcome back Test")
    }

    @Test func welcomeForNewcomersAndUnknownNames() async {
        let newcomer = await loaded(HomeDashboard(hasGoal: false, cfloHistory: [], swims: [], firstName: "Test"))
        #expect(newcomer.welcomeText == "Welcome Test")
        let noName = await loaded(HomeDashboard(hasGoal: false, cfloHistory: [], swims: []))
        #expect(noName.welcomeText == "Welcome")
    }

    @Test func noteCardExplainsMissingScore() async {
        let noGoal = await loaded(HomeDashboard(hasGoal: false, cfloHistory: [], swims: []))
        #expect(noGoal.cfloNote == "Set a weekly swim goal to start your C.Flo.")
        let noHistory = await loaded(HomeDashboard(hasGoal: true, cfloHistory: [], swims: []))
        #expect(noHistory.cfloNote == "Your C.Flo appears after your first week with a goal.")
    }
}
