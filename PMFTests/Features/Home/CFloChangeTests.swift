//
//  CFloChangeTests.swift
//  PMFTests
//
//  Fictional scores and a throwaway UserDefaults suite.
//

import Foundation
import Testing
@testable import PMF

struct CFloChangeTests {
    private func week(_ index: Int) -> Date {
        Date(timeIntervalSinceReferenceDate: Double(index) * 7 * 86_400)
    }

    private func history(_ ratings: [Int]) -> [CFloEntry] {
        ratings.enumerated().map { CFloEntry(weekStart: week($0.offset), rating: $0.element) }
    }

    @Test func riseIsLatestAgainstThePreviousWeek() {
        let change = CFloChange.latest(in: history([1000, 1020, 1032]))
        #expect(change?.from == 1020)
        #expect(change?.to == 1032)
        #expect(change?.points == 12)
        #expect(change?.text == "+12")
    }

    @Test func noChangeWhenTheScoreStaysOrDrops() {
        #expect(CFloChange.latest(in: history([1000, 1020, 1020])) == nil)
        #expect(CFloChange.latest(in: history([1000, 1020, 1010])) == nil)
    }

    @Test func firstScoreCountsFromTheStartingScore() {
        #expect(CFloChange.latest(in: history([1015]))?.from == 1000)
        #expect(CFloChange.latest(in: history([1000])) == nil)
        #expect(CFloChange.latest(in: []) == nil)
    }

    @Test func historyOrderDoesNotMatter() {
        let shuffled = Array(history([1000, 1020, 1032]).reversed())
        #expect(CFloChange.latest(in: shuffled)?.points == 12)
    }

    @Test func aTestBaseReplacesThePreviousScore() {
        let change = CFloChange.latest(in: history([1000, 1184]), base: 1000)
        #expect(change?.from == 1000)
        #expect(change?.points == 184)
        #expect(CFloChange.latest(in: history([1000, 1184]), base: 1184) == nil)
    }

    @Test func aWeeksChangeIsShownOncePerAccount() {
        let suite = "PMFTests.CFloChangeLog"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let log = CFloChangeLog(defaults: defaults)
        let user = UUID()
        let thisWeek = CFloChange(from: 1000, to: 1010, weekStart: week(5))
        let nextWeek = CFloChange(from: 1010, to: 1030, weekStart: week(6))

        #expect(!log.hasShown(thisWeek, userID: user))
        log.markShown(thisWeek, userID: user)
        #expect(log.hasShown(thisWeek, userID: user))
        #expect(!log.hasShown(nextWeek, userID: user))
        #expect(!log.hasShown(thisWeek, userID: UUID()))
    }
}
