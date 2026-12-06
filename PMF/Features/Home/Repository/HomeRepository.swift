//
//  HomeRepository.swift
//  PMF
//

import Foundation

protocol HomeRepository: Sendable {
    func fetchDashboard() async throws -> HomeDashboard
}

/// Builds Home from the routes it shares with other screens (profile, goal, logged swims,
/// planned swims) plus GET /me/cflo. There is no "dashboard" route: the backend serves the
/// pieces and the app puts them together, so a swim logged in My Swims shows here too.
/// Served from the JSON fixtures until the backend routes exist (`APIClient.appData`).
struct APIHomeRepository: HomeRepository {
    var client: APIClient = .appData

    func fetchDashboard() async throws -> HomeDashboard {
        async let profileDTO = client.send(.myProfile)
        async let goalDTO = client.send(.myGoal)
        async let cfloDTOs = client.send(.myCFlo())
        async let swimDTOs = client.sendAll { .mySwims(cursor: $0) }
        async let plannedDTOs = client.sendAll { .myPlannedSwims(cursor: $0) }

        let profile = UserDataMapping.profile(from: try await profileDTO)
        let currentGoal = try await goalDTO
        let goal = currentGoal.goal.flatMap { UserDataMapping.goal(from: $0) }
        let sessions = try await swimDTOs.map { UserDataMapping.session(from: $0) }
            .sorted { $0.startedAt < $1.startedAt }
        // A swim across back-to-back sessions is one swim with parts.
        let planned = try await plannedDTOs.map { UserDataMapping.scheduledSwim(from: $0) }
        var cflo = try await cfloDTOs.compactMap { Self.entry(from: $0) }
            .sorted { $0.weekStart < $1.weekStart }
        #if DEBUG
        // Profile > Feature Tester's "Raise C.Flo" (development builds).
        cflo = Self.raising(cflo, by: DebugSettings.shared.cfloBoost, now: .now, calendar: .backendWeeks)
        #endif
        var progress = Self.weekProgress(sessions, now: .now, calendar: .backendWeeks)
        // The ring shows the backend's figure for this week, in the goal's unit.
        if let goal { progress = Self.applying(currentGoal.valueAchieved, for: goal.kind, to: progress) }

        return HomeDashboard(
            weeklyGoal: goal,
            cfloHistory: cflo,
            swims: sessions.map(\.startedAt),
            loggedPlannedSwimIDs: Set(sessions.compactMap(\.scheduledSwimID)),
            scheduledSwims: planned,
            firstName: profile.firstName,
            weekProgress: progress,
            swimAmounts: sessions.map {
                SwimAmount(date: $0.startedAt, minutes: $0.totalMinutes, metres: $0.totalMetres,
                           poolName: $0.location?.displayName)
            }
        )
    }

    /// This week's swims, metres and minutes, for the goal ring. Monday to Sunday, like the
    /// backend's goal weeks.
    static func weekProgress(_ sessions: [SwimSession], now: Date, calendar: Calendar) -> WeekProgress {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else { return WeekProgress() }
        let thisWeek = sessions.filter { week.contains($0.startedAt) }
        return WeekProgress(
            swims: thisWeek.count,
            metres: thisWeek.reduce(0) { $0 + $1.totalMetres },
            minutes: thisWeek.reduce(0) { $0 + $1.totalMinutes }
        )
    }

    /// The backend's `value_achieved` for this week, in the goal's unit (swims, metres or
    /// whole minutes), replaces the app's own count for that unit.
    static func applying(_ value: Int, for kind: WeeklyGoal.Kind, to progress: WeekProgress) -> WeekProgress {
        var progress = progress
        switch kind {
        case .swims: progress.swims = value
        case .distance: progress.metres = value
        case .duration: progress.minutes = value
        }
        return progress
    }

    #if DEBUG
    /// C.Flo with `points` added to this week's score. A history without this week gets a new
    /// week from the latest score (1000, where C.Flo starts, when there is none), so the trend
    /// rises. Development builds only.
    static func raising(_ history: [CFloEntry], by points: Int, now: Date, calendar: Calendar) -> [CFloEntry] {
        guard points != 0, let thisWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start else { return history }
        var raised = history
        if let index = raised.lastIndex(where: { calendar.isDate($0.weekStart, equalTo: thisWeek, toGranularity: .weekOfYear) }) {
            raised[index].rating += points
        } else {
            raised.append(CFloEntry(weekStart: thisWeek, rating: (history.last?.rating ?? 1000) + points))
        }
        return raised.sorted { $0.weekStart < $1.weekStart }
    }
    #endif

    /// nil for a week without a score yet.
    static func entry(from dto: CFloWeekDTO) -> CFloEntry? {
        guard let score = dto.score,
              let weekStart = WireFormat.day(dto.weekStart, calendar: .current) else { return nil }
        return CFloEntry(weekStart: weekStart, rating: score)
    }
}
