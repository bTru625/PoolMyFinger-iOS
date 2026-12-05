//
//  Endpoint+Leaderboards.swift
//  PMF
//
//  This week's leaderboards (backend docs/contract/api-contract.md, section 3, "Apple Health
//  and leaderboards"). GET /me/leaderboards/{buddies|public}; 409 `not_on_board` until the user
//  turned that board on. The buddies board counts every logged swim, the public board only
//  Apple Health swims (changed 2026-12-05).
//

import Foundation

nonisolated struct LeaderboardDTO: Decodable, Sendable, Equatable {
    /// "buddies" or "public".
    let board: String
    /// The Monday this week's board started, Montréal time ("2026-11-30").
    let weekStart: String
    let entries: [LeaderboardRowDTO]
    /// The user's own row when it isn't in `entries` (public board, below the top 20).
    let me: LeaderboardRowDTO?
}

nonisolated struct LeaderboardRowDTO: Decodable, Sendable, Equatable {
    let rank: Int
    /// Buddies board: the display name, or the username. Public board: the username.
    let name: String
    let distanceMeters: Int
    /// The part of `distanceMeters` from Apple Health swims (all of it on the public board).
    let healthKitMeters: Int
    let isMe: Bool
}

nonisolated extension Endpoint where Response == LeaderboardDTO {
    static func leaderboard(_ board: LeaderboardBoard) -> Endpoint {
        Endpoint(.get, "me/leaderboards/\(board.rawValue)")
    }
}
