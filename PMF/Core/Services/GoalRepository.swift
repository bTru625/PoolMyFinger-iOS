//
//  GoalRepository.swift
//  PMF
//
//  The swimmer's weekly goal (one at a time; it carries over week to week until edited).
//  The backend doesn't have a goal entity yet (CLAUDE.md section 8, item 5), so this protocol
//  is also the contract to share with the backend team.
//

import Foundation

protocol GoalRepository: Sendable {
    /// The current goal, or nil when the swimmer hasn't set one.
    func fetchGoal() async throws -> WeeklyGoal?
    /// Sets the swimmer's goal, replacing the current one (any type). It counts from the
    /// current week.
    func saveGoal(_ goal: WeeklyGoal) async throws
}

// TODO: Replace with the FastAPI-backed repository once the backend adds the goal entity and
// its endpoints (CLAUDE.md section 8, item 5).
/// TEST DATA for UI development: keeps the goal in memory, so it resets on relaunch.
/// Starts with 5 swims a week, matching `SampleHomeRepository`'s regular scenario.
final class SampleGoalRepository: GoalRepository {
    private var goal: WeeklyGoal?

    init(goal: WeeklyGoal? = WeeklyGoal(kind: .swims, target: 5)) {
        self.goal = goal
    }

    func fetchGoal() async throws -> WeeklyGoal? {
        goal
    }

    func saveGoal(_ goal: WeeklyGoal) async throws {
        // A short pause, like a network round trip, so the saving state is visible.
        try await Task.sleep(for: .milliseconds(250))
        self.goal = goal
    }
}
