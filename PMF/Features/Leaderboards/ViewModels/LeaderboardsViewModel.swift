//
//  LeaderboardsViewModel.swift
//  PMF
//
//  The Leaderboards page: this week's Swim Buddies and public boards
//  (claude/pmf-leaderboards-decisions.md). Opened from Home's leaderboard card on the board
//  that was tapped.
//

import Foundation
import Observation

@MainActor
@Observable
final class LeaderboardsViewModel {
    var selected: LeaderboardBoard
    private(set) var boards: [LeaderboardBoard: Leaderboard] = [:]
    private(set) var isLoading = false
    /// Set when the selected board couldn't be loaded.
    private(set) var loadErrorMessage: String?

    private let repository: LeaderboardRepository

    init(initialBoard: LeaderboardBoard, repository: LeaderboardRepository = APILeaderboardRepository()) {
        selected = initialBoard
        self.repository = repository
    }

    var current: Leaderboard? { boards[selected] }

    /// Shows a board the user can see: `selected` if it's one of them, otherwise the first.
    func keepSelection(within visible: [LeaderboardBoard]) {
        if !visible.contains(selected), let first = visible.first { selected = first }
    }

    func load() async {
        let board = selected
        isLoading = true
        defer { isLoading = false }
        do {
            boards[board] = try await repository.fetch(board)
            loadErrorMessage = nil
        } catch {
            loadErrorMessage = (error as? APIError) == .offline
                ? "You're offline. Connect to see the leaderboard."
                : "Couldn't load the leaderboard. Try again in a moment."
        }
    }
}
