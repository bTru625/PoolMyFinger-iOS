//
//  LeaderboardCardLinesTests.swift
//  PMFTests
//
//  What Home's leaderboard card says (decided 2026-12-05). Fictional names only.
//

import Foundation
import Testing
@testable import PMF

@MainActor
struct LeaderboardCardLinesTests {
    private func entry(_ rank: Int, _ name: String, _ meters: Int, health: Int? = nil, me: Bool = false) -> LeaderboardEntry {
        LeaderboardEntry(rank: rank, name: name, distanceMeters: meters, healthKitMeters: health ?? meters, isMe: me)
    }

    @Test func buddiesSaysWhoIsAheadAndByHowMuch() {
        let board = Leaderboard(board: .buddies, entries: [
            entry(1, "Test Ana", 8_200), entry(2, "Test Swimmer", 6_500, health: 1_500, me: true), entry(3, "Test Ben", 2_100),
        ])
        let line = LeaderboardCardLine(board)
        #expect(line.headline == "#2 · \(LeaderboardDistance.text(1_700)) behind Test Ana")
        #expect(line.detail == "\(LeaderboardDistance.text(6_500)) this week")
    }

    @Test func firstPlaceIsJustTheRank() {
        let first = Leaderboard(board: .buddies, entries: [entry(1, "Test Swimmer", 9_000, me: true), entry(2, "Test Ana", 8_200)])
        #expect(LeaderboardCardLine(first).headline == "#1")
        let tied = Leaderboard(board: .buddies, entries: [entry(1, "Test Ana", 8_200), entry(1, "Test Swimmer", 8_200, me: true)])
        #expect(LeaderboardCardLine(tied).headline == "#1")
    }

    @Test func aGapUnderAKilometreIsInMetres() {
        let board = Leaderboard(board: .buddies, entries: [entry(1, "Test Ana", 2_000), entry(2, "Test Swimmer", 1_600, me: true)])
        #expect(LeaderboardCardLine(board).headline == "#2 · 400 m behind Test Ana")
    }

    @Test func noSwimsYetHasNoDetail() {
        let board = Leaderboard(board: .buddies, entries: [entry(1, "Test Ana", 2_000)])
        let line = LeaderboardCardLine(board)
        #expect(line.headline == "No swims yet this week")
        #expect(line.detail == nil)
    }

    @Test func publicIsTheRankWithTheVerifiedDistance() {
        let board = Leaderboard(board: .public, entries: [entry(1, "test_a", 30_000)],
                                pinnedMe: entry(24, "test_swimmer", 8_000, me: true))
        let line = LeaderboardCardLine(board)
        #expect(line.headline == "#24")
        #expect(line.detail == "\(LeaderboardDistance.text(8_000)) verified with wearable")
    }
}
