//
//  LeaderboardsDestination.swift
//  PMF
//
//  Builds the Leaderboards page, opened on a board. RootView sets it to the Leaderboards
//  feature's page, so Home's leaderboard card opens it without importing that feature.
//

import SwiftUI

struct LeaderboardsDestination: Sendable {
    let make: @MainActor @Sendable (LeaderboardBoard) -> AnyView

    @MainActor
    func callAsFunction(_ board: LeaderboardBoard) -> AnyView { make(board) }
}

extension EnvironmentValues {
    /// Default used by previews that don't set one.
    @Entry var leaderboardsDestination = LeaderboardsDestination { board in
        AnyView(Text("\(board.title) leaderboard"))
    }
}
