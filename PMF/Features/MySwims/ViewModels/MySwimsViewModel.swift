//
//  MySwimsViewModel.swift
//  PMF
//

import SwiftUI

/// My Swims tab: navigation and the summary totals.
@MainActor
@Observable
final class MySwimsViewModel {
    /// My Swims navigation. Pushed screens cover the "Log a swim" button, which belongs to the root.
    var navigationPath = NavigationPath()

    private(set) var sessions: [SwimSession] = []
    /// Shared with Log a swim, which saves through it.
    let repository: MySwimsRepository

    init(repository: MySwimsRepository = SampleMySwimsRepository()) {
        self.repository = repository
    }

    func load() async {
        // TODO: Show an error state when loading fails once swims come from the backend.
        sessions = (try? await repository.fetchSessions()) ?? []
    }

    /// Opens Log a swim (F5).
    func logSwim() {
        navigationPath.append(MySwimsRoute.logSwim)
    }

    /// Swims in the calendar week containing `date`.
    func weekTotals(at date: Date, calendar: Calendar = .current) -> SwimTotals {
        totals(in: .weekOfYear, containing: date, calendar: calendar)
    }

    /// Swims in the calendar month containing `date`.
    func monthTotals(at date: Date, calendar: Calendar = .current) -> SwimTotals {
        totals(in: .month, containing: date, calendar: calendar)
    }

    private func totals(in component: Calendar.Component, containing date: Date, calendar: Calendar) -> SwimTotals {
        guard let interval = calendar.dateInterval(of: component, for: date) else { return SwimTotals() }
        return SwimTotals(sessions.filter { interval.contains($0.startedAt) })
    }
}
