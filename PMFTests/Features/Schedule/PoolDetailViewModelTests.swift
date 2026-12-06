//
//  PoolDetailViewModelTests.swift
//  PMFTests
//
//  Uses a fictional "Piscine Test" pool. "Now" is fixed at Friday 2026-11-20, 1:00 pm, Montréal time.
//

import Foundation
import Testing
@testable import PMF

@MainActor
struct PoolDetailViewModelTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        return calendar
    }()

    /// Friday 2026-11-20 at 1:00 pm.
    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: 13))!
    }

    private func day(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now))!
    }

    /// Every day: 9:00–10:00, 12:30–1:30 pm, 5:00–6:00 pm.
    private func pool(
        exceptions: [ScheduleException] = [],
        latitude: Double? = nil,
        longitude: Double? = nil
    ) -> Pool {
        let slots = (1...7).flatMap { weekday in
            [
                FreeSwimSlot(dayOfWeek: weekday, startMinutes: 9 * 60, endMinutes: 10 * 60, audience: nil),
                FreeSwimSlot(dayOfWeek: weekday, startMinutes: 12 * 60 + 30, endMinutes: 13 * 60 + 30, audience: .adultsOnly),
                FreeSwimSlot(dayOfWeek: weekday, startMinutes: 17 * 60, endMinutes: 18 * 60, audience: nil),
            ]
        }
        return Pool(
            name: "Piscine Test Détail",
            address: "1 Rue du Test",
            region: Region(name: "Verdun"),
            types: [.indoor],
            slots: slots,
            lastVerified: now,
            latitude: latitude,
            longitude: longitude,
            exceptions: exceptions
        )
    }

    @Test func weekHasSevenDaysStartingToday() {
        let week = PoolDetailViewModel(pool: pool()).week(from: now, calendar: calendar)

        #expect(week.count == 7)
        #expect(week.map(\.date) == (0..<7).map { day($0) })
        #expect(week[0].isToday && !week[0].isTomorrow)
        #expect(week[1].isTomorrow && !week[1].isToday)
        #expect(week.allSatisfy { $0.slots.count == 3 })
    }

    @Test func slotsAreSortedByStartTime() {
        var unsorted = pool()
        unsorted.slots.reverse()
        let week = PoolDetailViewModel(pool: unsorted).week(from: now, calendar: calendar)

        #expect(week[2].slots.map(\.slot.startMinutes) == [9 * 60, 12 * 60 + 30, 17 * 60])
    }

    @Test func todaysSlotsAreEndedNowOrUpcoming() {
        let today = PoolDetailViewModel(pool: pool()).week(from: now, calendar: calendar)[0]

        #expect(today.slots.map(\.state) == [.ended, .now, .upcoming])
        #expect(today.slots.map(\.isPlannable) == [false, true, true])
    }

    @Test func laterDaysAreAllUpcoming() {
        let tomorrow = PoolDetailViewModel(pool: pool()).week(from: now, calendar: calendar)[1]

        #expect(tomorrow.slots.allSatisfy { $0.state == .upcoming })
        #expect(tomorrow.slots.allSatisfy { $0.date == day(1) })
    }

    @Test func allDayClosureHidesTheDaysSlots() {
        let closure = ScheduleException(date: day(2), kind: .closed, reason: "Maintenance")
        let week = PoolDetailViewModel(pool: pool(exceptions: [closure])).week(from: now, calendar: calendar)

        #expect(week[2].closure == closure)
        #expect(week[2].slots.isEmpty)
        #expect(week[2].notices.isEmpty)
        #expect(week[1].closure == nil && week[3].closure == nil)
    }

    @Test func partialClosureCancelsOnlyOverlappingSlots() {
        let closure = ScheduleException(
            date: day(3), startMinutes: 12 * 60, endMinutes: 13 * 60, kind: .closed, reason: "Swim meet"
        )
        let week = PoolDetailViewModel(pool: pool(exceptions: [closure])).week(from: now, calendar: calendar)

        #expect(week[3].closure == nil)
        #expect(week[3].notices == [closure])
        #expect(week[3].slots.map(\.state) == [.upcoming, .cancelled, .upcoming])
        #expect(week[3].slots[1].isPlannable == false)
    }

    @Test func changedHoursShowAsNoticeAndKeepSlots() {
        let change = ScheduleException(
            date: day(1), startMinutes: 9 * 60 + 30, endMinutes: 10 * 60, kind: .modified, reason: "Shorter session"
        )
        let week = PoolDetailViewModel(pool: pool(exceptions: [change])).week(from: now, calendar: calendar)

        #expect(week[1].notices == [change])
        #expect(week[1].closure == nil)
        #expect(week[1].slots.allSatisfy { $0.state == .upcoming })
    }

    @Test func laterChangesListOnlyExceptionsAfterTheWeek() {
        let inWeek = ScheduleException(date: day(6), kind: .closed)
        let past = ScheduleException(date: day(-1), kind: .closed)
        let later = ScheduleException(date: day(10), kind: .closed, reason: "Holiday")
        let soonerLater = ScheduleException(date: day(7), kind: .modified)
        let viewModel = PoolDetailViewModel(pool: pool(exceptions: [later, inWeek, past, soonerLater]))

        #expect(viewModel.laterChanges(from: now, calendar: calendar) == [soonerLater, later])
    }

    @Test func directionsUseCoordinatesWhenKnown() throws {
        let viewModel = PoolDetailViewModel(pool: pool(latitude: 45.5, longitude: -73.6))
        let url = try #require(viewModel.directionsURL)
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []

        #expect(url.host == "maps.apple.com")
        #expect(items.first { $0.name == "daddr" }?.value == "45.5,-73.6")
    }

    @Test func directionsFallBackToAddress() throws {
        let viewModel = PoolDetailViewModel(pool: pool())
        let url = try #require(viewModel.directionsURL)
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []

        #expect(items.first { $0.name == "daddr" }?.value == "1 Rue du Test, Montréal, QC")
    }

    @Test func typeLabelCoversIndoorOutdoorAndBoth() {
        var both = pool()
        both.types = [.indoor, .outdoor]
        var outdoor = pool()
        outdoor.types = [.outdoor]

        #expect(PoolDetailViewModel(pool: pool()).typeLabel == "Indoor")
        #expect(PoolDetailViewModel(pool: outdoor).typeLabel == "Outdoor")
        #expect(PoolDetailViewModel(pool: both).typeLabel == "Indoor & outdoor")
    }
}

@MainActor
struct FixturePoolIDTests {
    @Test func fixturePoolIDsAreStableBetweenCalls() {
        let first = PMFFixtures.pools().map(\.id)
        let second = PMFFixtures.pools().map(\.id)
        #expect(first == second)
        #expect(Set(first).count == first.count)
    }
}

@MainActor
struct PoolDetailHighlightTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        return calendar
    }()

    /// Friday 2026-11-20 at 1:00 pm.
    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: 13))!
    }

    /// Every day: 9:00–10:00 (all ages) and 5:00–6:00 pm (adults only).
    private var pool: Pool {
        let slots = (1...7).flatMap { weekday in
            [
                FreeSwimSlot(dayOfWeek: weekday, startMinutes: 9 * 60, endMinutes: 10 * 60, audience: nil),
                FreeSwimSlot(dayOfWeek: weekday, startMinutes: 17 * 60, endMinutes: 18 * 60, audience: .adultsOnly),
            ]
        }
        return Pool(name: "Piscine Test", address: "1 Rue du Test", region: Region(name: "Verdun"),
                    types: [.indoor], slots: slots, lastVerified: now)
    }

    @Test func hiddenWithoutAFilter() {
        #expect(PoolDetailViewModel(pool: pool).highlightedDays(from: now, calendar: calendar).isEmpty)
        #expect(PoolDetailViewModel(pool: pool, filter: ScheduleFilter())
            .highlightedDays(from: now, calendar: calendar).isEmpty)
    }

    @Test func hiddenForPoolLevelFiltersOnly() {
        var filter = ScheduleFilter()
        filter.poolTypes = [.indoor]
        filter.boroughs = ["Verdun"]
        #expect(PoolDetailViewModel(pool: pool, filter: filter).highlightedDays(from: now, calendar: calendar).isEmpty)
    }

    @Test func swimmerTypeHighlightsMatchingSlotsAcrossTheWeek() {
        var filter = ScheduleFilter()
        filter.swimmerTypes = [.adultsOnly]
        let days = PoolDetailViewModel(pool: pool, filter: filter).highlightedDays(from: now, calendar: calendar)
        #expect(days.count == 7)
        #expect(days.allSatisfy { $0.slots.map(\.slot.startMinutes) == [17 * 60] })
    }

    @Test func pickedDaysAreTheOnlyOnesHighlighted() {
        var filter = ScheduleFilter()
        filter.days = [2, 4] // Monday, Wednesday
        let days = PoolDetailViewModel(pool: pool, filter: filter).highlightedDays(from: now, calendar: calendar)
        #expect(days.map { calendar.component(.weekday, from: $0.date) } == [2, 4])
    }

    @Test func endedSlotsAreLeftOut() {
        var filter = ScheduleFilter()
        filter.days = [6] // Friday: the 9:00 slot ended before 1:00 pm
        let days = PoolDetailViewModel(pool: pool, filter: filter).highlightedDays(from: now, calendar: calendar)
        #expect(days.count == 1)
        #expect(days[0].slots.map(\.slot.startMinutes) == [17 * 60])
    }

    @Test func hiddenWhenNothingMatches() {
        var filter = ScheduleFilter()
        filter.swimmerTypes = [.seniors]
        #expect(PoolDetailViewModel(pool: pool, filter: filter).highlightedDays(from: now, calendar: calendar).isEmpty)
    }

    // MARK: Slot cards on the pool card

    @Test func todayHasEachSlotWithItsState() throws {
        let today = try #require(PoolDetailViewModel(pool: pool()).today(from: now, calendar: calendar))

        #expect(today.date == day(0))
        #expect(today.slots.map(\.state) == [.ended, .now, .upcoming])
        // Only the slots that haven't ended can open Plan a swim.
        #expect(today.slots.map(\.isPlannable) == [false, true, true])
    }

    @Test func pickedWeekdaysComeMondayFirstOnTheirNextDate() {
        // Sunday, Monday and Friday, asked for in no particular order.
        let days = PoolDetailViewModel(pool: pool()).days(onWeekdays: [1, 6, 2], from: now, calendar: calendar)

        // Friday 20 Nov is today, so it is today's date and not next Friday's.
        #expect(days.map { calendar.component(.weekday, from: $0.date) } == [2, 6, 1])
        #expect(days.map(\.date) == [day(3), day(0), day(2)])
    }

    @Test func pickedDaysCarryThePlanDateAndStates() throws {
        let monday = try #require(
            PoolDetailViewModel(pool: pool()).days(onWeekdays: [2], from: now, calendar: calendar).first
        )

        #expect(monday.date == day(3))
        // Not today, so nothing has ended and every slot can be planned.
        #expect(monday.slots.map(\.state) == [.upcoming, .upcoming, .upcoming])
        #expect(monday.slots.allSatisfy(\.isPlannable))
    }

    @Test func aClosedPickedDayHasNoSlotsToPlan() throws {
        let closure = ScheduleException(date: day(3), kind: .closed, reason: "Maintenance")
        let monday = try #require(
            PoolDetailViewModel(pool: pool(exceptions: [closure]))
                .days(onWeekdays: [2], from: now, calendar: calendar).first
        )

        #expect(monday.closure == closure)
        #expect(monday.slots.isEmpty)
    }

    @Test func noPickedWeekdaysGivesNoDays() {
        #expect(PoolDetailViewModel(pool: pool()).days(onWeekdays: [], from: now, calendar: calendar).isEmpty)
    }

    // MARK: Today's past swim times (pool card)

    @Test func pastSlotsGoInTheirOwnGroup() {
        let today = PoolDetailViewModel(pool: pool()).week(from: now, calendar: calendar)[0]
        let split = TodaySlots.split(today.slots, at: now, calendar: calendar)

        // 1:00 pm: 9:00 is over, 12:30 to 1:30 still has more than 15 minutes, 5:00 pm is ahead.
        #expect(split.past.map(\.slot.startMinutes) == [9 * 60])
        #expect(split.current.map(\.slot.startMinutes) == [12 * 60 + 30, 17 * 60])
    }

    @Test func aSlotEndingWithinFifteenMinutesCountsAsPast() {
        let later = calendar.date(byAdding: .minute, value: 20, to: now)!
        let today = PoolDetailViewModel(pool: pool()).week(from: later, calendar: calendar)[0]
        let split = TodaySlots.split(today.slots, at: later, calendar: calendar)

        // 1:20 pm: the 12:30 to 1:30 slot ends in 10 minutes.
        #expect(split.past.map(\.slot.startMinutes) == [9 * 60, 12 * 60 + 30])
        #expect(split.current.map(\.slot.startMinutes) == [17 * 60])
    }

    @Test func aSlotEndingInExactlyFifteenMinutesCountsAsPast() {
        let later = calendar.date(byAdding: .minute, value: 15, to: now)!
        let today = PoolDetailViewModel(pool: pool()).week(from: later, calendar: calendar)[0]
        #expect(TodaySlots.split(today.slots, at: later, calendar: calendar).past.count == 2)
    }

    // MARK: Hours last confirmed

    @Test func hoursConfirmedTodayShowTheTime() {
        let text = PoolDetailViewModel(pool: pool()).verifiedDescription(at: now, calendar: calendar)
        #expect(text.hasPrefix("today at "))
    }

    @Test func hoursConfirmedEarlierShowTheDate() {
        let nextDay = calendar.date(byAdding: .day, value: 1, to: now)!
        let text = PoolDetailViewModel(pool: pool()).verifiedDescription(at: nextDay, calendar: calendar)
        #expect(!text.hasPrefix("today"))
        #expect(text.contains("20"))
    }
}
