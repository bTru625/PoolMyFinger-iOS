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
    /// The planned swim Log a swim opens with picked. Kept until the next time it opens.
    private(set) var pendingPlannedSwimID: UUID?

    private(set) var sessions: [SwimSession] = []
    /// False until the first load finishes, so the page doesn't flash its empty state.
    private(set) var hasLoaded = false
    /// The swim whose details sheet is open.
    var selectedSession: SwimSession?
    /// What the graphs show: weeks or months, time or distance.
    var progressPeriod: ProgressPeriod = .weeks
    var progressMetric: ProgressMetric = .time
    /// Shared with Log a swim, which saves through it.
    let repository: MySwimsRepository

    init(repository: MySwimsRepository = APIMySwimsRepository()) {
        self.repository = repository
    }

    func load() async {
        // TODO: Show an error state when loading fails once swims come from the backend.
        sessions = (try? await repository.fetchSessions()) ?? []
        hasLoaded = true
    }

    /// Logged swims, most recent first.
    var pastSwims: [SwimSession] {
        sessions.sorted { $0.startedAt > $1.startedAt }
    }

    /// Start of every calendar week from the first logged swim's through the one containing
    /// `now`, oldest first, empty weeks included. Same weeks as the graphs (`.weekOfYear`).
    func swimWeekStarts(through now: Date, calendar: Calendar = .current) -> [Date] {
        guard
            let first = sessions.map(\.startedAt).min(),
            var week = calendar.dateInterval(of: .weekOfYear, for: first)?.start,
            let last = calendar.dateInterval(of: .weekOfYear, for: now)?.start
        else { return [] }
        var weeks: [Date] = []
        while week <= last {
            weeks.append(week)
            guard let next = calendar.date(byAdding: .weekOfYear, value: 1, to: week) else { break }
            week = next
        }
        return weeks
    }

    /// The swims in the calendar week starting at `weekStart`, most recent first.
    func pastSwims(inWeekStarting weekStart: Date, calendar: Calendar = .current) -> [SwimSession] {
        guard let interval = calendar.dateInterval(of: .weekOfYear, for: weekStart) else { return [] }
        return pastSwims.filter { interval.contains($0.startedAt) }
    }

    /// The graphs are hidden until the swimmer has logged something.
    var hasSwims: Bool { !sessions.isEmpty }

    func accomplishments(calendar: Calendar = .current) -> SwimAccomplishments {
        SwimStats.accomplishments(sessions, calendar: calendar)
    }

    /// The last six calendar weeks, this one included.
    func weeklyTotals(through now: Date, calendar: Calendar = .current) -> [PeriodTotal] {
        SwimStats.weeklyTotals(sessions, through: now, calendar: calendar)
    }

    /// Every month from the first swim through this one.
    func monthlyTotals(through now: Date, calendar: Calendar = .current) -> [PeriodTotal] {
        SwimStats.monthlyTotals(sessions, through: now, calendar: calendar)
    }

    /// Opens the details sheet for a swim.
    func select(_ session: SwimSession) {
        selectedSession = session
    }

    /// Deletes a swim, then reloads. Returns true when it was deleted.
    func deleteSession(id: UUID) async -> Bool {
        do {
            try await repository.deleteSession(id: id)
        } catch {
            // TODO: Show an error when deleting fails once swims come from the backend.
            return false
        }
        await load()
        return true
    }

    /// Opens Log a swim (F5).
    func logSwim() {
        logSwim(plannedSwimID: nil)
    }

    /// Opens Log a swim with this planned swim already picked (nil: nothing picked).
    func logSwim(plannedSwimID: UUID?) {
        pendingPlannedSwimID = plannedSwimID
        navigationPath = NavigationPath()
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
