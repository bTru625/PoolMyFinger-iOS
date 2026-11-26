//
//  GoalRepository.swift
//  PMF
//
//  The swimmer's weekly goal (one at a time; it carries over week to week until edited).
//  The backend doesn't have a goal entity yet (CLAUDE.md section 8, item 5), so the routes
//  used here follow the draft contract (backend docs/contract/api-contract.md).
//

import Foundation

protocol GoalRepository: Sendable {
    /// The current goal, or nil when the swimmer hasn't set one.
    func fetchGoal() async throws -> WeeklyGoal?
    /// Sets the swimmer's goal, replacing the current one (any type). It counts from the
    /// current week.
    func saveGoal(_ goal: WeeklyGoal) async throws
}

/// GET /me/goal and PUT /me/goal (proposed; table `goal`, one row per week, so this reads
/// and replaces this week's row). Served from the JSON fixtures until the backend
/// routes exist (`APIClient.appData`).
struct APIGoalRepository: GoalRepository {
    var client: APIClient = .appData

    func fetchGoal() async throws -> WeeklyGoal? {
        try await client.send(.myGoal).goal.flatMap { UserDataMapping.goal(from: $0) }
    }

    func saveGoal(_ goal: WeeklyGoal) async throws {
        _ = try await client.send(Endpoint<GoalEnvelopeDTO>.saveGoal(UserDataMapping.goalSaveDTO(from: goal)))
    }
}
