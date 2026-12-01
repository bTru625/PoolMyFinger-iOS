//
//  GoalRepository.swift
//  PMF
//
//  The swimmer's weekly goal (one at a time; it carries over week to week until edited).
//  Goals are a history of changes on the backend: a change applies from next Monday, a
//  first goal at once (contract section 3, "Goal and C.Flo").
//

import Foundation

protocol GoalRepository: Sendable {
    /// The current goal, or nil when the swimmer hasn't set one.
    func fetchGoal() async throws -> WeeklyGoal?
    /// Sets the swimmer's goal, replacing the current one (any type). It counts from the
    /// current week.
    func saveGoal(_ goal: WeeklyGoal) async throws
}

/// GET /me/goal and PUT /me/goal.
struct APIGoalRepository: GoalRepository {
    var client: APIClient = .appData

    /// The swimmer's latest choice: a change saved for next Monday when there is one,
    /// otherwise the goal in effect this week.
    func fetchGoal() async throws -> WeeklyGoal? {
        let current = try await client.send(.myGoal)
        if let next = current.nextGoal { return UserDataMapping.goal(from: next) }
        return current.goal.flatMap { UserDataMapping.goal(from: $0) }
    }

    func saveGoal(_ goal: WeeklyGoal) async throws {
        _ = try await client.send(try .saveGoal(UserDataMapping.goalSaveDTO(from: goal)))
    }
}
