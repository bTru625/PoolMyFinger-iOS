//
//  Leaderboard.swift
//  PMF
//
//  This week's Swim Buddies or public leaderboard (claude/pmf-leaderboards-decisions.md).
//  Shared by Home's leaderboard card and the Leaderboards page.
//

import Foundation

nonisolated enum LeaderboardBoard: String, CaseIterable, Identifiable, Hashable, Sendable {
    /// The user and their accepted Swim Buddies who opted in; every logged swim counts.
    case buddies
    /// Everyone who opted in; Apple Health swims only.
    case `public`

    var id: String { rawValue }

    var title: String {
        switch self {
        case .buddies: "Swim Buddies"
        case .public: "Public"
        }
    }

    /// The name on Home's leaderboard card.
    var cardTitle: String {
        switch self {
        case .buddies: "Swim Buddy Leaderboard"
        case .public: "Public Leaderboard"
        }
    }
}

nonisolated struct LeaderboardEntry: Identifiable, Hashable, Sendable {
    var rank: Int
    var name: String
    var distanceMeters: Int
    /// The part of the distance from Apple Health swims.
    var healthKitMeters: Int
    var isMe: Bool

    var id: String { "\(rank)-\(name)-\(isMe)" }

    /// The whole week's distance came from Apple Health (decided 2026-12-05). A week that mixes
    /// Apple Health and hand-logged swims isn't verified. Shown on the buddies board only.
    var isVerified: Bool { distanceMeters > 0 && healthKitMeters >= distanceMeters }
}

nonisolated struct Leaderboard: Hashable, Sendable {
    var board: LeaderboardBoard
    var entries: [LeaderboardEntry]
    /// The user's own row when it isn't in `entries` (public board, below the top 20).
    var pinnedMe: LeaderboardEntry?

    /// The user's row, wherever it is; nil before their first swim this week.
    var mine: LeaderboardEntry? {
        entries.first(where: \.isMe) ?? pinnedMe
    }

    init(board: LeaderboardBoard, entries: [LeaderboardEntry], pinnedMe: LeaderboardEntry? = nil) {
        self.board = board
        self.entries = entries
        self.pinnedMe = pinnedMe
    }

    init?(_ dto: LeaderboardDTO) {
        guard let board = LeaderboardBoard(rawValue: dto.board) else { return nil }
        self.init(board: board, entries: dto.entries.map(Self.entry), pinnedMe: dto.me.map(Self.entry))
    }

    private static func entry(_ row: LeaderboardRowDTO) -> LeaderboardEntry {
        LeaderboardEntry(rank: row.rank, name: row.name, distanceMeters: row.distanceMeters,
                         healthKitMeters: row.healthKitMeters, isMe: row.isMe)
    }
}

/// "12.4 km", or "850 m" under a kilometre.
nonisolated enum LeaderboardDistance {
    static func text(_ meters: Int) -> String {
        guard meters >= 1000 else { return "\(meters) m" }
        let kilometres = Double(meters) / 1000
        return kilometres.formatted(.number.precision(.fractionLength(1))) + " km"
    }
}
