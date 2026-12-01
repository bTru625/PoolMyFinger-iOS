//
//  AppCalendarTests.swift
//  PMFTests
//

import Foundation
import Testing
@testable import PMF

@MainActor
struct AppCalendarTests {
    @Test func backendWeeksRunMondayToSunday() throws {
        let calendar = Calendar.backendWeeks
        #expect(calendar.firstWeekday == 2)
        // Sunday 2026-11-29 belongs to the week that started Monday 2026-11-23.
        let sunday = try #require(calendar.date(from: DateComponents(year: 2026, month: 11, day: 29, hour: 12)))
        let week = try #require(calendar.dateInterval(of: .weekOfYear, for: sunday))
        #expect(calendar.component(.weekday, from: week.start) == 2)
        #expect(calendar.component(.day, from: week.start) == 23)
        // Monday 2026-11-30 starts a new week.
        let monday = try #require(calendar.date(byAdding: .day, value: 1, to: sunday))
        #expect(calendar.dateInterval(of: .weekOfYear, for: monday)?.start == week.end)
    }
}
