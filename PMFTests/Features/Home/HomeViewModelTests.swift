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

    // MARK: Lifetime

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
