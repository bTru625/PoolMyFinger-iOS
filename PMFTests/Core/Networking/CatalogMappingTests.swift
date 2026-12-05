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
        // The 7 days from the reference day: every day at 12:00–13:30 (everyone) and
        // 17:00–18:25 (adults), except Monday the 23rd, when the pool is closed.
        #expect(slots.count == 12)
        #expect(slots.allSatisfy { $0.backendID != nil })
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
        let cancelled = try pool(1).exceptions.filter { !$0.isAllDay && $0.kind == .closed }
        #expect(cancelled.count == 1)
        #expect(cancelled.first?.date == day(25))
        #expect(cancelled.first?.startMinutes == 720)
        #expect(cancelled.first?.endMinutes == 810)
        #expect(cancelled.first?.kind == .closed)
    }

    @Test func datedClosedHoursBecomeClosedDays() throws {
        let closedDays = try pool(1).exceptions.filter { $0.isAllDay && $0.kind == .closed }.map(\.date)
        #expect(closedDays == [day(23)])
    }

    @Test func closedDaysCarryTheirNotice() throws {
        let ahuntsic = try pool(8)
        #expect(ahuntsic.slots.isEmpty)
        #expect(ahuntsic.exceptions.count == 7)
        #expect(ahuntsic.exceptions.first?.date == day(22))
        #expect(ahuntsic.exceptions.allSatisfy { $0.isAllDay && $0.kind == .closed && $0.reason?.contains("rénovations") == true })
    }

    @Test func sessionStatesBecomeExceptions() throws {
        let json = #"""
        {"id": 77, "source_id": "test", "name": "Piscine Test", "source_url": "https://montreal.ca/",
         "region": {"id": 1, "code": "VM", "name": "Ville-Marie"}, "pool_type": {"code": "PISI", "name": "Indoor"},
         "street_address": "1 Rue du Test", "postal_code": null, "latitude": 45.5, "longitude": -73.6,
         "phone": null, "access": "free", "fees_note": null, "external_schedule_url": null, "closure": null,
         "last_verified_at": "2026-11-21T12:00:00Z",
         "days": [{"date": "2026-11-22", "weekday": "sunday", "closed": false, "notice": null, "sessions": [
           {"slot_id": 1, "start_time": "12:00:00", "end_time": "13:00:00", "audience": "adults", "lanes": "yes",
            "audience_label": "Adults", "min_age": 18, "max_age": null, "lane_count": 4, "state": "cancelled",
            "notice": null, "original_start_time": null, "original_end_time": null, "source": "page"},
           {"slot_id": 2, "start_time": "14:30:00", "end_time": "16:00:00", "audience": "everyone", "lanes": "unknown",
            "audience_label": "All", "min_age": null, "max_age": null, "lane_count": null, "state": "changed",
            "notice": "New times", "original_start_time": "14:00:00", "original_end_time": "16:00:00", "source": "llm"},
           {"slot_id": 3, "start_time": "18:00:00", "end_time": "19:00:00", "audience": "children", "lanes": "no",
            "audience_label": "Kids", "min_age": null, "max_age": 12, "lane_count": null, "state": "partial_closure",
            "notice": "Half the pool is closed", "original_start_time": null, "original_end_time": null, "source": "llm"}]}]}
        """#
        let dto = try JSONCoding.decoder.decode(PoolDTO.self, from: Data(json.utf8))
        let pool = try #require(CatalogMapping.pool(from: dto, now: now, calendar: calendar))
        #expect(pool.slots.map(\.backendID) == [1, 2, 3])
        #expect(pool.slots[0].lanes == true && pool.slots[1].lanes == nil && pool.slots[2].lanes == false)
        #expect(pool.slots[1].startMinutes == 14 * 60 + 30) // the changed times
        let kinds = pool.exceptions.map(\.kind)
        #expect(kinds == [.closed, .modified, .notice])
        #expect(pool.exceptions[0].reason == CatalogMapping.cancelledReason)
        #expect(pool.exceptions[2].reason == "Half the pool is closed")
    }

    @Test func daysBeforeTodayAreSkipped() throws {
        // A copy saved yesterday, shown offline today: yesterday's slot must not come back as
        // next week's.
        let json = #"""
        {"id": 78, "source_id": "test", "name": "Piscine Test", "source_url": "https://montreal.ca/",
         "region": {"id": 1, "code": "VM", "name": "Ville-Marie"}, "pool_type": {"code": "PISI", "name": "Indoor"},
         "street_address": "1 Rue du Test", "postal_code": null, "latitude": 45.5, "longitude": -73.6,
         "phone": null, "access": "free", "fees_note": null, "external_schedule_url": null, "closure": null,
         "last_verified_at": "2026-11-21T12:00:00Z",
         "days": [
          {"date": "2026-11-21", "weekday": "saturday", "closed": false, "notice": null, "sessions": [
           {"slot_id": 1, "start_time": "12:00:00", "end_time": "13:00:00", "audience": "everyone", "lanes": "unknown",
            "audience_label": "All", "min_age": null, "max_age": null, "lane_count": null, "state": "on",
            "notice": null, "original_start_time": null, "original_end_time": null, "source": "page"}]},
          {"date": "2026-11-22", "weekday": "sunday", "closed": false, "notice": null, "sessions": [
           {"slot_id": 2, "start_time": "14:00:00", "end_time": "15:00:00", "audience": "everyone", "lanes": "unknown",
            "audience_label": "All", "min_age": null, "max_age": null, "lane_count": null, "state": "on",
            "notice": null, "original_start_time": null, "original_end_time": null, "source": "page"}]}]}
        """#
        let dto = try JSONCoding.decoder.decode(PoolDTO.self, from: Data(json.utf8))
        let pool = try #require(CatalogMapping.pool(from: dto, now: now, calendar: calendar))
        #expect(pool.slots.map(\.backendID) == [2])
    }

    // MARK: Duplicate sessions (temporary, 2026-12-05)

    private func session(_ id: Int, _ start: String = "17:00:00", _ end: String = "18:00:00",
                         audience: String = "everyone", state: String = "on", lanes: String = "unknown") -> SessionDTO {
        let json = """
        {"slot_id": \(id), "start_time": "\(start)", "end_time": "\(end)", "audience": "\(audience)", "lanes": "\(lanes)",
         "audience_label": "Test", "min_age": null, "max_age": null, "lane_count": null, "state": "\(state)",
         "notice": null, "original_start_time": null, "original_end_time": null, "source": "page"}
        """
        return try! JSONCoding.decoder.decode(SessionDTO.self, from: Data(json.utf8))
    }

    @Test func aDuplicateTimeShowsOnce() {
        let kept = CatalogMapping.withoutDuplicates([session(7), session(3, "17:00"), session(9, "19:00:00", "20:00:00")])
        #expect(kept.map(\.slotId) == [3, 9])
    }

    @Test func theSameTimeForAnotherAudienceIsNotADuplicate() {
        let kept = CatalogMapping.withoutDuplicates([session(1), session(2, audience: "adults"), session(3, "17:00:00", "18:30:00")])
        #expect(kept.map(\.slotId) == [1, 2, 3])
    }

    @Test func aCancelledCopyWins() {
        let kept = CatalogMapping.withoutDuplicates([session(1, lanes: "yes"), session(5, state: "cancelled")])
        #expect(kept.map(\.slotId) == [5])
        #expect(kept[0].state == "cancelled")
    }

    @Test func thenLaneInformationThenTheLowestId() {
        #expect(CatalogMapping.withoutDuplicates([session(1), session(4, lanes: "yes")]).map(\.slotId) == [4])
        #expect(CatalogMapping.withoutDuplicates([session(8), session(2)]).map(\.slotId) == [2])
    }

    @Test func aPoolWithADuplicateShowsOneSlot() throws {
        let json = #"""
        {"id": 79, "source_id": "test", "name": "Piscine Test", "source_url": "https://montreal.ca/",
         "region": {"id": 1, "code": "VM", "name": "Ville-Marie"}, "pool_type": {"code": "PISI", "name": "Indoor"},
         "street_address": "1 Rue du Test", "postal_code": null, "latitude": 45.5, "longitude": -73.6,
         "phone": null, "access": "free", "fees_note": null, "external_schedule_url": null, "closure": null,
         "last_verified_at": "2026-11-21T12:00:00Z",
         "days": [{"date": "2026-11-22", "weekday": "sunday", "closed": false, "notice": null, "sessions": [
           {"slot_id": 11, "start_time": "12:00:00", "end_time": "13:00:00", "audience": "everyone", "lanes": "unknown",
            "audience_label": "All", "min_age": null, "max_age": null, "lane_count": null, "state": "on",
            "notice": null, "original_start_time": null, "original_end_time": null, "source": "page"},
           {"slot_id": 12, "start_time": "12:00:00", "end_time": "13:00:00", "audience": "everyone", "lanes": "unknown",
            "audience_label": "All", "min_age": null, "max_age": null, "lane_count": null, "state": "on",
            "notice": null, "original_start_time": null, "original_end_time": null, "source": "llm"}]}]}
        """#
        let dto = try JSONCoding.decoder.decode(PoolDTO.self, from: Data(json.utf8))
        let pool = try #require(CatalogMapping.pool(from: dto, now: now, calendar: calendar))
        #expect(pool.slots.map(\.backendID) == [11])
    }

    @Test func poolDetailAddsTheAnnouncedChanges() async throws {
        let detail = try await APIClient.fixtures(.regular).send(.pool(id: 1))
        let pool = try #require(CatalogMapping.pool(from: detail, calendar: calendar))
        #expect(pool.exceptions.contains { $0.kind == .closed && $0.isAllDay && $0.reason?.contains("entretien") == true })
    }

    @Test func idsAreStableBetweenLoads() {
        #expect(pools() == pools())
    }
}
