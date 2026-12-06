//
//  LeaderboardCardLines.swift
//  PMF
//
//  What Home's leaderboard card says for each board (decided 2026-12-05):
//  - Swim Buddies: rank and who's ahead, "#2 · 1.2 km behind Ana"; just "#1" in first place
//    (also tied); "No swims yet this week" before the user's first swim. Under it, quieter:
//    "12.4 km this week" (every logged swim).
//  - Public: the rank only, "#14", or "No swims yet this week". Under it, quieter:
//    "8.0 km verified with wearable" (Apple Health swims only).
//

import Foundation

struct LeaderboardCardLine: Equatable, Sendable {
    var board: LeaderboardBoard
    /// The main line: "#2 · 1.2 km behind Ana", "#14", "No swims yet this week".
    var headline: String
    /// The quieter line under it, nil before the first swim.
    var detail: String?

    static let noSwimsYet = "No swims yet this week"

    init(board: LeaderboardBoard, headline: String, detail: String?) {
        self.board = board
        self.headline = headline
        self.detail = detail
    }

    init(_ leaderboard: Leaderboard) {
        board = leaderboard.board
        guard let mine = leaderboard.mine else {
            headline = Self.noSwimsYet
            detail = nil
            return
        }
        switch leaderboard.board {
        case .buddies:
            headline = Self.buddiesHeadline(mine, in: leaderboard.entries)
            detail = "\(LeaderboardDistance.text(mine.distanceMeters)) this week"
        case .public:
            headline = "#\(mine.rank)"
            detail = "\(LeaderboardDistance.text(mine.distanceMeters)) verified with wearable"
        }
    }

    /// "#2 · 1.2 km behind Ana": the closest person ranked above. "#1" in first place.
    static func buddiesHeadline(_ mine: LeaderboardEntry, in entries: [LeaderboardEntry]) -> String {
        guard mine.rank > 1,
              let ahead = entries.last(where: { $0.rank < mine.rank && !$0.isMe })
        else { return "#\(mine.rank)" }
        let gap = max(ahead.distanceMeters - mine.distanceMeters, 0)
        return "#\(mine.rank) · \(LeaderboardDistance.text(gap)) behind \(ahead.name)"
    }
}
