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
        async let cfloDTOs = client.send(.myCFlo)
        async let swimDTOs = client.send(.mySwims)
        async let plannedDTOs = client.send(.myPlannedSwims)

        let profile = UserDataMapping.profile(from: try await profileDTO)
        let goal = try await goalDTO.goal.flatMap { UserDataMapping.goal(from: $0) }
        let sessions = try await swimDTOs.map { UserDataMapping.session(from: $0) }
            .sorted { $0.startedAt < $1.startedAt }
        // A swim across back-to-back sessions shows as one swim.
        let planned = ScheduledSwim.mergingJoins(try await plannedDTOs.map { UserDataMapping.scheduledSwim(from: $0) })
        let cflo = try await cfloDTOs.compactMap { Self.entry(from: $0) }
            .sorted { $0.weekStart < $1.weekStart }

        return HomeDashboard(
            weeklyGoal: goal,
            cfloHistory: cflo,
            swims: sessions.map(\.startedAt),
            scheduledSwims: planned,
            firstName: profile.firstName,
            weekProgress: Self.weekProgress(sessions, now: .now, calendar: .current),
            swimAmounts: sessions.map {
                SwimAmount(date: $0.startedAt, minutes: $0.totalMinutes, metres: $0.totalMetres)
            }
        )
    }

    /// This week's swims, metres and minutes, for the goal ring (the app's usual week).
    static func weekProgress(_ sessions: [SwimSession], now: Date, calendar: Calendar) -> WeekProgress {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else { return WeekProgress() }
        let thisWeek = sessions.filter { week.contains($0.startedAt) }
        return WeekProgress(
            swims: thisWeek.count,
            metres: thisWeek.reduce(0) { $0 + $1.totalMetres },
            minutes: thisWeek.reduce(0) { $0 + $1.totalMinutes }
        )
    }

    static func entry(from dto: CFloWeekDTO) -> CFloEntry? {
        guard let weekStart = WireFormat.day(dto.weekStart, calendar: .current) else { return nil }
        return CFloEntry(weekStart: weekStart, rating: dto.score)
    }
}
