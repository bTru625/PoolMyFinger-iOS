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
        let viewModel = await loaded(HomeDashboard(weeklyGoal: nil, cfloHistory: entries([1000, 1020]), swims: []))
        #expect(viewModel.cflo == nil)
        #expect(viewModel.phrase == "")
    }

    @Test func scoreIsTheLatestWeek() async {
        let viewModel = await loaded(HomeDashboard(weeklyGoal: WeeklyGoal(kind: .swims, target: 3), cfloHistory: entries([1000, 1040, 1032]), swims: []))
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
            weeklyGoal: WeeklyGoal(kind: .swims, target: 3), cfloHistory: [], swims: [],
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
            weeklyGoal: WeeklyGoal(kind: .swims, target: 3), cfloHistory: [], swims: [], scheduledSwims: [endsNow, current]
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
        let viewModel = await loaded(HomeDashboard(weeklyGoal: WeeklyGoal(kind: .swims, target: 3), cfloHistory: [], swims: swims))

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
        let viewModel = await loaded(HomeDashboard(weeklyGoal: WeeklyGoal(kind: .swims, target: 3), cfloHistory: [], swims: swims))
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
        let viewModel = await loaded(HomeDashboard(weeklyGoal: WeeklyGoal(kind: .swims, target: 3), cfloHistory: [], swims: swims))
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
        let viewModel = await loaded(HomeDashboard(weeklyGoal: WeeklyGoal(kind: .swims, target: 3), cfloHistory: [entry], swims: [], firstName: "Test"))
        #expect(viewModel.welcomeText == "Welcome back Test")
    }

    @Test func welcomeForNewcomersAndUnknownNames() async {
        let newcomer = await loaded(HomeDashboard(weeklyGoal: nil, cfloHistory: [], swims: [], firstName: "Test"))
        #expect(newcomer.welcomeText == "Welcome Test")
        let noName = await loaded(HomeDashboard(weeklyGoal: nil, cfloHistory: [], swims: []))
        #expect(noName.welcomeText == "Welcome")
    }

    @Test func noteCardExplainsMissingScore() async {
        let noGoal = await loaded(HomeDashboard(weeklyGoal: nil, cfloHistory: [], swims: []))
        #expect(noGoal.cfloNote == "Set a weekly swim goal to start your C.Flo.")
        let noHistory = await loaded(HomeDashboard(weeklyGoal: WeeklyGoal(kind: .swims, target: 3), cfloHistory: [], swims: []))
        #expect(noHistory.cfloNote == "Your C.Flo appears after your first week with a goal.")
    }
}

struct WeeklyGoalProgressTests {
    @Test func swimGoalText() {
        let progress = WeeklyGoalProgress(
            goal: WeeklyGoal(kind: .swims, target: 5),
            progress: WeekProgress(swims: 3, metres: 0, minutes: 0)
        )
        #expect(progress.lines == ["Completed", "3/5 swims"])
        #expect(progress.fraction == 0.6)
        #expect(progress.percent == 60)
    }

    @Test func distanceGoalTextUsesKilometres() {
        let progress = WeeklyGoalProgress(
            goal: WeeklyGoal(kind: .distance, target: 11_000),
            progress: WeekProgress(swims: 3, metres: 3_000, minutes: 0)
        )
        #expect(progress.text == "Swam 3 / 11 km so far")
        let decimal = WeeklyGoalProgress(
            goal: WeeklyGoal(kind: .distance, target: 11_000),
            progress: WeekProgress(swims: 3, metres: 7_400, minutes: 0)
        )
        #expect(decimal.lines[1] == "7.4 / 11 km")
    }

    @Test func durationGoalTextUsesHours() {
        let progress = WeeklyGoalProgress(
            goal: WeeklyGoal(kind: .duration, target: 360),
            progress: WeekProgress(swims: 1, metres: 0, minutes: 90)
        )
        #expect(progress.text == "Swam 1.5 / 6 hrs so far")
    }

    @Test func ringStopsAtFullAndHandlesNoTarget() {
        let met = WeeklyGoalProgress(
            goal: WeeklyGoal(kind: .swims, target: 2),
            progress: WeekProgress(swims: 4, metres: 0, minutes: 0)
        )
        #expect(met.fraction == 1)
        let none = WeeklyGoalProgress(
            goal: WeeklyGoal(kind: .swims, target: 0),
            progress: WeekProgress(swims: 4, metres: 0, minutes: 0)
        )
        #expect(none.fraction == 0)
    }
}

@MainActor
struct HomeGoalTests {
    @Test func viewModelExposesGoalOnlyWhenThereIsOne() async {
        struct Fixed: HomeRepository {
            let dashboard: HomeDashboard
            func fetchDashboard() async throws -> HomeDashboard { dashboard }
        }
        let noGoal = HomeViewModel(repository: Fixed(dashboard: HomeDashboard(weeklyGoal: nil, cfloHistory: [], swims: [])))
        await noGoal.load()
        #expect(noGoal.weeklyGoal == nil)

        let withGoal = HomeViewModel(repository: Fixed(dashboard: HomeDashboard(
            weeklyGoal: WeeklyGoal(kind: .swims, target: 4),
            cfloHistory: [], swims: [],
            weekProgress: WeekProgress(swims: 1)
        )))
        await withGoal.load()
        #expect(withGoal.weeklyGoal?.fraction == 0.25)
    }
}

@MainActor
struct AllTimeChartTests {
    private func loaded(_ dashboard: HomeDashboard) async -> HomeViewModel {
        struct Fixed: HomeRepository {
            let dashboard: HomeDashboard
            func fetchDashboard() async throws -> HomeDashboard { dashboard }
        }
        let viewModel = HomeViewModel(repository: Fixed(dashboard: dashboard))
        await viewModel.load()
        return viewModel
    }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        return calendar
    }

    private func date(_ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 18))!
    }

    @Test func defaultChartFollowsTheGoal() async {
        func chart(_ goal: WeeklyGoal?) async -> AllTimeChart {
            await loaded(HomeDashboard(weeklyGoal: goal, cfloHistory: [], swims: [])).allTimeChart
        }
        #expect(await chart(nil) == .frequency)
        #expect(await chart(WeeklyGoal(kind: .swims, target: 3)) == .frequency)
        #expect(await chart(WeeklyGoal(kind: .duration, target: 360)) == .time)
        #expect(await chart(WeeklyGoal(kind: .distance, target: 11_000)) == .distance)
    }

    @Test func monthlyTotalsSumTimeAndDistancePerMonth() async {
        let now = date(11, 20)
        let swims = [date(9, 3), date(9, 10), date(11, 2)]
        let amounts = [
            SwimAmount(date: date(9, 3), minutes: 30, metres: 1000),
            SwimAmount(date: date(9, 10), minutes: 45, metres: 1500),
            SwimAmount(date: date(11, 2), minutes: 60, metres: 2000),
        ]
        let viewModel = await loaded(HomeDashboard(
            weeklyGoal: nil, cfloHistory: [], swims: swims, swimAmounts: amounts
        ))
        let totals = viewModel.monthlyTotals(through: now, calendar: calendar)

        #expect(totals.map(\.id) == ["2026-09", "2026-10", "2026-11"])
        #expect(totals.map(\.minutes) == [75, 0, 60])
        #expect(totals.map(\.metres) == [2500, 0, 2000])
        #expect(totals.map(\.isCurrent) == [false, false, true])
        #expect(totals[0].hours == 1.25)
        #expect(totals[0].kilometers == 2.5)
    }

    @Test func amountChartTopIsBestMonthPlusFifteenPercent() {
        #expect(HomeViewModel.amountYMax(for: [2, 9.2, 4]) == 11)
        #expect(HomeViewModel.amountYMax(for: []) == 1)
    }
}

@MainActor
struct MonthTotalsTests {
    @Test func monthGridSumsTimeAndDistanceForThatMonthOnly() async {
        struct Fixed: HomeRepository {
            let dashboard: HomeDashboard
            func fetchDashboard() async throws -> HomeDashboard { dashboard }
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        func date(_ month: Int, _ day: Int) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 18))!
        }
        let amounts = [
            SwimAmount(date: date(10, 28), minutes: 50, metres: 1800),
            SwimAmount(date: date(11, 2), minutes: 30, metres: 1000),
            SwimAmount(date: date(11, 9), minutes: 45, metres: 1500),
        ]
        let viewModel = HomeViewModel(repository: Fixed(dashboard: HomeDashboard(
            weeklyGoal: nil, cfloHistory: [], swims: amounts.map(\.date), swimAmounts: amounts
        )))
        await viewModel.load()
        let month = viewModel.month(containing: date(11, 20), calendar: calendar)

        #expect(month.minutes == 75)
        #expect(month.metres == 2500)
    }
}

struct CFloPhraseLengthTests {
    @Test func everyPlaceholderPhraseFitsTheCard() {
        let phrases = CFloPhrases.placeholders.values.flatMap { $0 }
        #expect(!phrases.isEmpty)
        #expect(phrases.allSatisfy { $0.count <= CFloPhrases.maxLength })
    }
}
