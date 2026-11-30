//
//  PlanSwimRulesTests.swift
//  PMFTests
//
//  Fictional "Piscine Test" pools. "Now" is Friday 2026-11-20, 1:02 pm, Montréal time.
//

import Foundation
import Testing
@testable import PMF

struct PlanSwimRulesTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        return calendar
    }()

    private var now: Date { calendar.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: 13, minute: 2))! }

    private func day(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now))!
    }

    private func pool(_ name: String, slots: [FreeSwimSlot] = []) -> Pool {
        Pool(name: name, address: "1 Rue du Test", region: Region(name: "Verdun"), types: [.indoor],
             slots: slots, lastVerified: now)
    }

    private let noon = FreeSwimSlot(dayOfWeek: 6, startMinutes: 12 * 60, endMinutes: 13 * 60 + 30, audience: .adultsOnly, backendID: 1)
    private let evening = FreeSwimSlot(dayOfWeek: 6, startMinutes: 17 * 60, endMinutes: 18 * 60, audience: nil, backendID: 2)

    // MARK: Pools

    @Test func recentPoolsAreTheLastTwoMonthsMostRecentFirst() {
        let a = pool("Piscine Test A"), b = pool("Piscine Test B"), c = pool("Piscine Test C")
        let visits = [
            PoolVisit(poolID: a.id, date: day(-50)),
            PoolVisit(poolID: b.id, date: day(-3)),
            PoolVisit(poolID: a.id, date: day(-10)),
            PoolVisit(poolID: c.id, date: day(-70)), // more than two months ago
        ]
        let recent = PlanSwimRules.recentPools([a, b, c], visits: visits, now: now, calendar: calendar)
        #expect(recent.map(\.name) == ["Piscine Test B", "Piscine Test A"])
    }

    @Test func otherPoolsAreAlphabeticalWithoutTheRecentOnes() {
        let pools = [pool("Piscine Test Zeta"), pool("Piscine Test Alpha"), pool("Piscine Test Mu")]
        let others = PlanSwimRules.otherPools(pools, excluding: [pools[2]])
        #expect(others.map(\.name) == ["Piscine Test Alpha", "Piscine Test Zeta"])
    }

    @Test func searchIgnoresCaseAndAccents() {
        let pools = [pool("Piscine Test Côte-des-Neiges"), pool("Piscine Test Verdun")]
        #expect(PlanSwimRules.search(pools, text: "cote").map(\.name) == ["Piscine Test Côte-des-Neiges"])
        #expect(PlanSwimRules.search(pools, text: "  ").count == 2)
    }

    // MARK: Dates and slots

    @Test func availableDaysAreEveryPlannableDay() {
        let days = PlanSwimRules.availableDays([1: [day(0), day(7)], 2: [day(7), day(14)]])
        #expect(days == [day(0), day(7), day(14)])
    }

    @Test func slotsOnADateComeFromTheBackendDates() {
        let p = pool("Piscine Test", slots: [evening, noon])
        // The noon slot isn't plannable next Friday (cancelled there, say).
        let choices = PlanSwimRules.slots(
            on: day(7), pool: p, datesBySlot: [1: [day(0)], 2: [day(0), day(7)]],
            planned: [], now: now, calendar: calendar
        )
        #expect(choices.map(\.slot) == [evening])
    }

    @Test func todaysEndedAndPlannedSlotsCantBePicked() {
        let p = pool("Piscine Test", slots: [noon, evening])
        let planned = ScheduledSwim(poolID: p.id, poolName: p.name,
                                    startsAt: calendar.date(byAdding: .minute, value: 17 * 60, to: day(0))!,
                                    endsAt: calendar.date(byAdding: .minute, value: 18 * 60, to: day(0))!,
                                    slotID: 2)
        let choices = PlanSwimRules.slots(
            on: day(0), pool: p, datesBySlot: [1: [day(0)], 2: [day(0)]],
            planned: [planned], now: now, calendar: calendar
        )
        // Noon (12:00–1:30) is still on at 1:02, so it can be picked; the evening is already planned.
        #expect(choices.map(\.isSelectable) == [true, false])
        #expect(choices[1].isPlanned)
        // Editing that planned swim, its own session isn't taken.
        let editing = PlanSwimRules.slots(
            on: day(0), pool: p, datesBySlot: [1: [day(0)], 2: [day(0)]],
            planned: [planned], editing: planned, now: now, calendar: calendar
        )
        #expect(editing[1].isSelectable)
    }

    @Test func seriesDatesStartOnTheChosenDayWithinTwelveWeeks() {
        let dates: Set<Date> = Set([-7, 0, 7, 14, 84, 91].map(day))
        let series = PlanSwimRules.seriesDates(slotID: 2, from: day(0), datesBySlot: [2: dates], calendar: calendar)
        #expect(series == [day(0), day(7), day(14)])
    }

    // MARK: Times

    @Test func startTimesAreFiveMinuteStepsInsideTheSlot() {
        let slot = FreeSwimSlot(dayOfWeek: 2, startMinutes: 17 * 60, endMinutes: 17 * 60 + 25, audience: nil)
        #expect(PlanSwimRules.startOptions(for: slot) == [1020, 1025, 1030, 1035, 1040])
        #expect(PlanSwimRules.startOptions(for: slot, notBefore: 1032) == [1035, 1040])
    }

    @Test func endTimesFollowTheStartUpToTheSlotEnd() {
        let slot = FreeSwimSlot(dayOfWeek: 2, startMinutes: 17 * 60, endMinutes: 17 * 60 + 27, audience: nil)
        // An odd slot end (5:27) is still offered as the last end time.
        #expect(PlanSwimRules.endOptions(for: slot, start: 1035) == [1040, 1045, 1047])
    }

    @Test func earliestStartTodayRoundsUpToFiveMinutes() {
        #expect(PlanSwimRules.earliestStart(on: day(0), now: now, calendar: calendar) == 13 * 60 + 5)
        #expect(PlanSwimRules.earliestStart(on: day(1), now: now, calendar: calendar) == nil)
    }

    // MARK: Conflicts

    @Test func onlyOverlapsAreConflicts() {
        let at = { (hour: Int, minute: Int) in calendar.date(byAdding: .minute, value: hour * 60 + minute, to: day(1))! }
        let swim = DateInterval(start: at(17, 0), end: at(18, 0))
        let touching = DateInterval(start: at(16, 0), end: at(17, 0))
        let overlapping = DateInterval(start: at(17, 30), end: at(18, 30))
        #expect(PlanSwimRules.conflicts(swims: [swim], busy: [touching]).isEmpty)
        #expect(PlanSwimRules.conflicts(swims: [swim], busy: [touching, overlapping]) == [swim])
    }

    // MARK: Joined sessions

    private func slot(_ start: Int, _ end: Int, id: Int, audience: SwimmerType? = nil) -> FreeSwimSlot {
        FreeSwimSlot(dayOfWeek: 6, startMinutes: start, endMinutes: end, audience: audience, backendID: id)
    }

    @Test func sessionsJoinWithinFifteenMinutes() {
        let a = slot(780, 840, id: 1)
        #expect(PlanSwimRules.joins(a, slot(840, 900, id: 2)))       // back to back
        #expect(PlanSwimRules.joins(a, slot(855, 900, id: 2)))       // 15-minute gap
        #expect(!PlanSwimRules.joins(a, slot(856, 900, id: 2)))      // 16 minutes
        #expect(!PlanSwimRules.joins(a, slot(830, 900, id: 2)))      // overlapping
    }

    @Test func aRunStopsAtAGapOrATakenSession() {
        let a = slot(780, 840, id: 1), b = slot(850, 900, id: 2), c = slot(900, 960, id: 3), d = slot(1000, 1060, id: 4)
        let choices = [a, b, c, d].map { PlanSlotChoice(slot: $0, isPlanned: false, hasEnded: false) }
        #expect(PlanSwimRules.joinedRun(from: a, in: choices) == [a, b, c])
        #expect(PlanSwimRules.joinedRun(from: d, in: choices) == [d])
        let taken = [PlanSlotChoice(slot: a, isPlanned: false, hasEnded: false),
                     PlanSlotChoice(slot: b, isPlanned: true, hasEnded: false)]
        #expect(PlanSwimRules.joinedRun(from: a, in: taken) == [a])
    }

    @Test func partsAreClippedToTheirSessions() {
        let run = [slot(780, 835, id: 1), slot(850, 900, id: 2)]
        let parts = PlanSwimRules.parts(of: run, start: 810, end: 870)
        #expect(parts == [PlanPart(slotID: 1, startMinutes: 810, endMinutes: 835),
                          PlanPart(slotID: 2, startMinutes: 850, endMinutes: 870)])
        #expect(PlanSwimRules.breakMinutes(parts) == 15)
        // Ending in the first session makes a plain one-part swim.
        #expect(PlanSwimRules.parts(of: run, start: 810, end: 830).count == 1)
    }

    @Test func endOptionsSkipTheGap() {
        let run = [slot(780, 800, id: 1), slot(810, 825, id: 2)]
        #expect(PlanSwimRules.endOptions(for: run, start: 790) == [795, 800, 815, 820, 825])
    }

    @Test func shortenedWeeksAreTheOnesMissingASession() {
        let dates = [day(0), day(7), day(14)]
        let shortened = PlanSwimRules.shortenedDates(dates, slotIDs: [1, 2], datesBySlot: [1: Set(dates), 2: [day(0), day(14)]])
        #expect(shortened == [day(7)])
    }

    @Test func joinedPartsMergeIntoOneSwimForHome() {
        let joinID = UUID()
        let poolID = UUID()
        let at = { (minutes: Int) in calendar.date(byAdding: .minute, value: minutes, to: day(1))! }
        let swims = [
            ScheduledSwim(poolID: poolID, poolName: "Piscine Test", startsAt: at(850), endsAt: at(870), slotID: 2, joinID: joinID),
            ScheduledSwim(poolID: poolID, poolName: "Piscine Test", startsAt: at(600), endsAt: at(660), slotID: 9),
            ScheduledSwim(poolID: poolID, poolName: "Piscine Test", startsAt: at(810), endsAt: at(835), slotID: 1, joinID: joinID),
        ]
        let merged = ScheduledSwim.mergingJoins(swims)
        #expect(merged.count == 2)
        #expect(merged[1].startsAt == at(810) && merged[1].endsAt == at(870))
        #expect(merged[1].slotID == 1 && merged[1].joinID == joinID)
    }
}
