//
//  LogSwimRulesTests.swift
//  PMFTests
//

import CoreLocation
import Foundation
import Testing
@testable import PMF

@MainActor
struct LogSwimRulesTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        return calendar
    }

    /// Saturday 2026-11-21, 5 pm.
    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 21, hour: 17))!
    }

    private func planned(daysAgo: Int, hour: Int = 18, status: ScheduledSwim.Status = .planned) -> ScheduledSwim {
        let day = calendar.date(byAdding: .day, value: -daysAgo, to: calendar.startOfDay(for: now))!
        let start = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day)!
        return ScheduledSwim(poolID: UUID(), poolName: "Piscine Test", startsAt: start,
                             endsAt: start.addingTimeInterval(3600), status: status)
    }

    @Test func plannedSwimsToLog() {
        let yesterday = planned(daysAgo: 1)
        let laterToday = planned(daysAgo: 0, hour: 19)       // hasn't started
        let threeWeeks = planned(daysAgo: 21)                 // still inside the window
        let tooOld = planned(daysAgo: 22)
        let cancelled = planned(daysAgo: 2, status: .cancelled)
        let logged = planned(daysAgo: 3)
        let session = SwimSession(startedAt: logged.startsAt, scheduledSwimID: logged.id)

        let result = LogSwimRules.loggablePlannedSwims(
            [threeWeeks, laterToday, yesterday, tooOld, cancelled, logged],
            sessions: [session], now: now, calendar: calendar
        )
        #expect(result.map(\.id) == [yesterday.id, threeWeeks.id])
    }

    private func pool(_ name: String, latitude: Double? = nil, longitude: Double? = nil) -> Pool {
        Pool(name: name, address: "1 Rue Test", region: Region(name: "Test"), types: [.indoor],
             slots: [], lastVerified: now, latitude: latitude, longitude: longitude)
    }

    @Test func poolListSectionsWithoutSearch() {
        let used = pool("Piscine Zed")
        let near = (0..<6).map { pool("Piscine Near \($0)", latitude: 45.5 + Double($0) * 0.01, longitude: -73.6) }
        let noLocation = pool("Piscine Alpha")
        let pools = [used, noLocation] + near.reversed()
        let origin = CLLocation(latitude: 45.5, longitude: -73.6)

        let list = PoolPickerList(pools: pools, usedPoolIDs: [used.id], origin: origin, query: "a")
        #expect(!list.isSearching)
        #expect(list.sections.map(\.kind) == [.yours, .nearYou, .all])
        #expect(list.sections[0].pools.map(\.name) == ["Piscine Zed"])
        #expect(list.sections[1].pools.map(\.name) == (0..<5).map { "Piscine Near \($0)" })
        #expect(list.sections[2].pools.count == pools.count)
        #expect(list.sections[2].pools.first?.name == "Piscine Alpha")
    }

    @Test func poolListWithoutPostalCodeOrHistory() {
        let list = PoolPickerList(pools: [pool("B"), pool("A")], usedPoolIDs: [], origin: nil, query: "")
        #expect(list.sections.map(\.kind) == [.all])
        #expect(list.sections[0].pools.map(\.name) == ["A", "B"])
    }

    @Test func searchFromTwoLettersIgnoringCaseAndAccents() {
        let pools = [pool("Piscine Émile"), pool("Piscine Rosemont"), pool("Piscine Emard")]
        let list = PoolPickerList(pools: pools, usedPoolIDs: [pools[1].id], origin: nil, query: "em")
        #expect(list.isSearching)
        #expect(list.sections.map(\.kind) == [.matches])
        #expect(list.sections[0].pools.map(\.name) == ["Piscine Emard", "Piscine Émile", "Piscine Rosemont"])
    }

    @Test func timeText() {
        #expect(SwimTimeText.clock(485) == "8:05")
        #expect(SwimTimeText.clock(3725) == "1:02:05")
        #expect(SwimTimeText.summary(2700) == "45 min")
        #expect(SwimTimeText.summary(3600) == "1 hr")
        #expect(SwimTimeText.summary(3900) == "1 hr 5 min")
    }
}
