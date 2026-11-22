//
//  GoalStore.swift
//  PMF
//

import SwiftUI

/// The signed-in swimmer's weekly goal, shared by Home, Profile and the goal sheet so a goal
/// saved in one place shows everywhere at once. RootView owns it and puts it in the
/// environment; read it with `@Environment(GoalStore.self) private var goals: GoalStore?`
/// (optional, so previews without one still work).
@MainActor
@Observable
final class GoalStore {
    /// The current goal; nil when there is none or before `load()` finishes.
    private(set) var goal: WeeklyGoal?
    private(set) var hasLoaded = false

    private let repository: GoalRepository

    init(repository: GoalRepository = SampleGoalRepository()) {
        self.repository = repository
    }

    var hasGoal: Bool { goal != nil }

    /// Loads the goal once; later calls do nothing. Use `reload()` to fetch again.
    func loadIfNeeded() async {
        guard !hasLoaded else { return }
        await reload()
    }

    func reload() async {
        do {
            goal = try await repository.fetchGoal()
        } catch {
            // Keeps the last known goal if the fetch fails.
        }
        hasLoaded = true
    }

    /// Saves a new goal (replacing the current one) and shows it everywhere.
    func save(_ newGoal: WeeklyGoal) async throws {
        try await repository.saveGoal(newGoal)
        goal = newGoal
        hasLoaded = true
    }

    /// Forgets the goal, e.g. after signing out.
    func reset() {
        goal = nil
        hasLoaded = false
    }
}
