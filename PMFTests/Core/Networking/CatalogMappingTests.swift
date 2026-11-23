//
//  CatalogMappingTests.swift
//  PMFTests
//
//  The catalog contract's JSON (here, the fixture pools on their reference day) mapped to
//  the app's `Pool`.
//

import Foundation
import Testing
@testable import PMF

@MainActor
struct CatalogMappingTests {
    private let calendar = WireFormat.montreal

    /// The fixtures' reference day, Sunday 2026-11-22, at noon in Montréal.
    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 22, hour: 12))!
    }

    private func pools() -> [Pool] {
        PMFFixtures.pools(now: now, calendar: calendar)
    }

    private func pool(_ id: Int) throws -> Pool {
        try #require(pools().first { $0.id == CatalogMapping.appPoolID(id) })
    }

    private func day(_ number: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: number))!
    }

    @Test func wireFormats() {
        #expect(WireFormat.dayOfWeek("sunday") == 1)
        #expect(WireFormat.dayOfWeek("saturday") == 7)
        #expect(WireFormat.dayOfWeek("someday") == nil)
        #expect(WireFormat.minutes(fromTime: "17:05:00") == 1025)
        #expect(WireFormat.minutes(fromTime: "late") == nil)
        #expect(WireFormat.day("2026-11-23", calendar: calendar) == day(23))
        #expect(WireFormat.dayString(day(23), calendar: calendar) == "2026-11-23")
    }

    @Test func poolIDsRoundTrip() {
        #expect(CatalogMapping.appPoolID(12).uuidString == "00000000-0000-0000-0000-000000000012")
        #expect(CatalogMapping.backendPoolID(CatalogMapping.appPoolID(12)) == 12)
        #expect(CatalogMapping.backendPoolID(UUID()) == nil)
    }

    @Test func onlyFreePoolsAreShown() {
        let ids = Set(pools().map(\.id))
        #expect(ids.count == 12)
        #expect(!ids.contains(CatalogMapping.appPoolID(13))) // paid
        #expect(!ids.contains(CatalogMapping.appPoolID(14))) // unknown
    }

    @Test func mapsThePoolFields() throws {
        let villeMarie = try pool(1)
        #expect(villeMarie.name == "Piscine Test Ville-Marie")
        #expect(villeMarie.address == "100 Rue du Test")
        #expect(villeMarie.region.name == "Ville-Marie")
        #expect(villeMarie.types == [.indoor])
        #expect(villeMarie.latitude == 45.5017)
        #expect(villeMarie.sourceURL == URL(string: "https://montreal.ca/"))
        #expect(villeMarie.isStale(at: now, calendar: calendar) == false)
        #expect(try pool(3).types == [.outdoor])
        #expect(try pool(3).isStale(at: now, calendar: calendar))
    }

    @Test func slotsUseAppNumbering() throws {
        let slots = try pool(1).slots
        // Every day at 12:00–13:30 (everyone) and 17:00–18:25 (adults); the holiday period
        // that starts in December isn't current yet.
        #expect(slots.count == 14)
        #expect(slots.contains(FreeSwimSlot(dayOfWeek: 1, startMinutes: 720, endMinutes: 810, audience: .allAges)))
        #expect(slots.contains(FreeSwimSlot(dayOfWeek: 7, startMinutes: 1020, endMinutes: 1105, audience: .adultsOnly)))
        #expect(!slots.contains { $0.startMinutes == 600 })
    }

    @Test func audiencesWithoutAnAppTypeMapToNil() throws {
        #expect(CatalogMapping.swimmerType("families") == .family)
        #expect(CatalogMapping.swimmerType("seniors") == .seniors)
        #expect(CatalogMapping.swimmerType("children") == nil)
        #expect(CatalogMapping.swimmerType("lane_swimming") == nil)
        #expect(CatalogMapping.swimmerType("other") == nil)
        #expect(try pool(11).slots.contains { $0.dayOfWeek == 1 && $0.audience == nil }) // children
    }

    @Test func cancelledSlotBecomesAClosedTimeRangeOnItsDate() throws {
        let cancelled = try pool(1).exceptions.filter { !$0.isAllDay }
        #expect(cancelled.count == 1)
        #expect(cancelled.first?.date == day(25))
        #expect(cancelled.first?.startMinutes == 720)
        #expect(cancelled.first?.endMinutes == 810)
        #expect(cancelled.first?.kind == .closed)
    }

    @Test func datedClosedHoursBecomeClosedDays() throws {
        let closedDays = try pool(1).exceptions.filter(\.isAllDay).map(\.date)
        #expect(closedDays.contains(day(23)))
        #expect(closedDays.contains(calendar.date(from: DateComponents(year: 2026, month: 12, day: 2))!))
    }

    @Test func poolClosureClosesTheNextTwoWeeks() throws {
        let ahuntsic = try pool(8)
        #expect(ahuntsic.slots.isEmpty)
        #expect(ahuntsic.exceptions.count == CatalogMapping.closureDays)
        #expect(ahuntsic.exceptions.first?.date == day(22))
        #expect(ahuntsic.exceptions.allSatisfy { $0.isAllDay && $0.reason?.contains("rénovations") == true })
    }

    @Test func idsAreStableBetweenLoads() {
        #expect(pools() == pools())
    }
}
