//
//  SwimStatsTests.swift
//  PMFTests
//

import Foundation
import Testing
@testable import PMF

// The app's models are main-actor isolated by default (SWIFT_DEFAULT_ACTOR_ISOLATION), so
// comparing them in #expect needs the main actor too.
@MainActor
struct SwimStatsTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        calendar.firstWeekday = 1
        return calendar
    }

    /// Wednesday 2026-11-18, noon. Its week runs Sunday Nov 15 to Saturday Nov 21.
    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 18, hour: 12))!
    }

    private func swim(_ month: Int, _ day: Int, year: Int = 2026, minutes: Int, metres: Int) -> SwimSession {
        SwimSession(
            startedAt: calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 18))!,
            items: [.exercise(SwimExercise(metres: metres, durationSeconds: minutes * 60))]
        )
    }

    // MARK: Weeks

    @Test func weeklyTotalsCoverTheLastSixWeeksOldestFirst() {
        let swims = [
            swim(11, 16, minutes: 30, metres: 1000),  // this week
            swim(11, 18, minutes: 45, metres: 1500),  // this week
            swim(11, 10, minutes: 60, metres: 2000),  // last week (Nov 8 to 14)
            swim(10, 11, minutes: 40, metres: 1400),  // 5 weeks ago (Oct 11 to 17)
            swim(10, 4, minutes: 50, metres: 1800),   // 6 weeks ago: not shown
        ]
        let weeks = SwimStats.weeklyTotals(swims, through: now, calendar: calendar)

        #expect(weeks.count == 6)
        #expect(weeks.map(\.id) == [
            "2026-10-11", "2026-10-18", "2026-10-25", "2026-11-01", "2026-11-08", "2026-11-15",
        ])
        #expect(weeks.map(\.minutes) == [40, 0, 0, 0, 60, 75])
        #expect(weeks.map(\.metres) == [1400, 0, 0, 0, 2000, 2500])
        #expect(weeks.map(\.isCurrent) == [false, false, false, false, false, true])
    }

    @Test func weeklyTotalsAreZerosWithNoSwims() {
        let weeks = SwimStats.weeklyTotals([], through: now, calendar: calendar)
        #expect(weeks.count == 6)
        #expect(weeks.allSatisfy { $0.minutes == 0 && $0.metres == 0 })
    }

    // MARK: Months

    @Test func monthlyTotalsFillEmptyMonthsThroughNow() {
        let swims = [
            swim(9, 3, minutes: 30, metres: 1000),
            swim(9, 10, minutes: 45, metres: 1500),
            swim(11, 2, minutes: 60, metres: 2000),
        ]
        let months = SwimStats.monthlyTotals(swims, through: now, calendar: calendar)

        #expect(months.map(\.id) == ["2026-09", "2026-10", "2026-11"])
        #expect(months.map(\.minutes) == [75, 0, 60])
        #expect(months.map(\.metres) == [2500, 0, 2000])
        #expect(months.map(\.isCurrent) == [false, false, true])
        #expect(months[0].hours == 1.25)
        #expect(months[0].kilometers == 2.5)
    }

    @Test func monthlyTotalsAreEmptyWithNoSwims() {
        #expect(SwimStats.monthlyTotals([], through: now, calendar: calendar).isEmpty)
    }

    @Test func monthsKeepTheirYear() {
        let months = SwimStats.monthlyTotals(
            [swim(12, 28, year: 2025, minutes: 30, metres: 1000)], through: now, calendar: calendar
        )
        #expect(months.first?.id == "2025-12")
        #expect(months.count == 12)
        #expect(months.map(\.id).contains("2026-01"))
    }

    @Test func graphTopIsBestPeriodPlusFifteenPercent() {
        #expect(SwimStats.yMax(for: [2, 9.2, 4]) == 11)
        #expect(SwimStats.yMax(for: []) == 1)
    }

    // MARK: Accomplishments

    @Test func accomplishmentsTotalEverythingAndFindTheBests() {
        let swims = [
            swim(11, 16, minutes: 30, metres: 1000),  // week of Nov 15: 2500 m
            swim(11, 18, minutes: 45, metres: 1500),
            swim(11, 10, minutes: 95, metres: 3200),  // week of Nov 8: 3200 m
            swim(10, 11, minutes: 40, metres: 1400),
        ]
        let result = SwimStats.accomplishments(swims, calendar: calendar)

        #expect(result.swims == 4)
        #expect(result.metres == 7100)
        #expect(result.minutes == 210)
        #expect(result.farthestSwimMetres == 3200)
        #expect(result.longestSwimMinutes == 95)
        #expect(result.bestWeekMetres == 3200)
        #expect(result.firstSwim == swims[3].startedAt)
        #expect(result.hasPersonalBests)
    }

    @Test func accomplishmentsWithNoSwimsAreEmpty() {
        let result = SwimStats.accomplishments([], calendar: calendar)
        #expect(result == SwimAccomplishments())
        #expect(!result.hasPersonalBests)
    }

    @Test func swimsWithoutDistanceOrTimeHaveNoBestForThem() {
        let onlyTime = SwimSession(startedAt: now, items: [.exercise(SwimExercise(durationSeconds: 1_800))])
        let result = SwimStats.accomplishments([onlyTime], calendar: calendar)
        #expect(result.farthestSwimMetres == 0)
        #expect(result.bestWeekMetres == 0)
        #expect(result.longestSwimMinutes == 30)
    }

    // MARK: Text

    @Test func distanceAndHoursText() {
        #expect(SwimTimeText.distance(850) == "850 m")
        #expect(SwimTimeText.distance(12_400).hasSuffix(" km"))
        #expect(SwimTimeText.hours(minutes: 445) == "7:25 hrs")
        #expect(SwimTimeText.hours(minutes: 0) == "0:00 hrs")
    }
}
