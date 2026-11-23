//
//  MySwimsRepository.swift
//  PMF
//

import Foundation

/// Where My Swims gets and saves the swimmer's logged swims, plus what Log a swim needs to pick
/// from (planned swims and the pool catalog). Swap the sample for the backend later (follows
/// `ScheduleRepository`). The backend has no manual swim entity yet (CLAUDE.md section 8, item 4).
protocol MySwimsRepository: Sendable {
    func fetchSessions() async throws -> [SwimSession]
    /// Adds a logged swim, or replaces the one with the same id.
    func saveSession(_ session: SwimSession) async throws
    /// Deletes a logged swim. A planned swim it completed goes back to counting as not logged.
    func deleteSession(id: UUID) async throws
    /// The swimmer's planned swims (in-app calendar), past and future.
    func fetchPlannedSwims() async throws -> [ScheduledSwim]
    /// The pool catalog, for the pool picker.
    func fetchPools() async throws -> [Pool]
}

// TODO: Replace with the FastAPI-backed repository once the backend adds the manual swim entity
// and its endpoints (CLAUDE.md section 8, item 4). Planned swims and pools will come from
// their own endpoints.
/// TEST DATA for UI development: fictional swims kept in memory, so new logs reset on relaunch.
/// Pools are the fictional seed pools. Some past planned swims are already logged, one is
/// cancelled and one is older than three weeks, so the planned swim pull-down has something
/// to filter.
final class SampleMySwimsRepository: MySwimsRepository {
    enum Scenario: Sendable {
        case regular, empty
    }

    private let scenario: Scenario
    private let now: Date
    private let calendar: Calendar
    private var sessions: [SwimSession]
    private let planned: [ScheduledSwim]

    init(scenario: Scenario = .regular, now: Date = .now, calendar: Calendar = .current) {
        self.scenario = scenario
        self.now = now
        self.calendar = calendar
        let pools = PMFSeedData.pools(now: now, calendar: calendar)
        let planned = scenario == .regular ? Self.samplePlanned(pools: pools, now: now, calendar: calendar) : []
        self.planned = planned
        self.sessions = scenario == .regular
            ? Self.sampleSessions(pools: pools, planned: planned, now: now, calendar: calendar)
            : []
    }

    func fetchSessions() async throws -> [SwimSession] {
        sessions
    }

    func saveSession(_ session: SwimSession) async throws {
        // A short pause, like a network round trip, so the saving state is visible.
        try await Task.sleep(for: .milliseconds(250))
        if let index = sessions.firstIndex(where: { $0.id == session.id }) {
            sessions[index] = session
        } else {
            sessions.append(session)
        }
    }

    func deleteSession(id: UUID) async throws {
        try await Task.sleep(for: .milliseconds(250))
        sessions.removeAll { $0.id == id }
    }

    func fetchPlannedSwims() async throws -> [ScheduledSwim] {
        planned
    }

    func fetchPools() async throws -> [Pool] {
        PMFSeedData.pools(now: now, calendar: calendar)
    }

    // MARK: Sample data

    private static func at(_ daysFromToday: Int, hour: Int, now: Date, calendar: Calendar) -> Date? {
        let today = calendar.startOfDay(for: now)
        guard let day = calendar.date(byAdding: .day, value: daysFromToday, to: today) else { return nil }
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day)
    }

    /// Past and future planned swims at the seed pools.
    private static func samplePlanned(pools: [Pool], now: Date, calendar: Calendar) -> [ScheduledSwim] {
        // (days from today, start hour, minutes long, pool index, cancelled)
        let rows: [(Int, Int, Int, Int, Bool)] = [
            (-1, 7, 60, 0, false), (-2, 18, 45, 1, false), (-3, 12, 60, 2, false),
            (-5, 18, 60, 0, false), (-8, 18, 45, 3, true), (-10, 7, 60, 1, false),
            (-16, 18, 60, 2, false), (-25, 18, 60, 0, false),
            (2, 18, 60, 1, false), (5, 7, 45, 0, false),
        ]
        return rows.compactMap { days, hour, minutes, poolIndex, cancelled in
            guard pools.indices.contains(poolIndex),
                  let start = at(days, hour: hour, now: now, calendar: calendar)
            else { return nil }
            let pool = pools[poolIndex]
            return ScheduledSwim(
                poolID: pool.id,
                poolName: pool.name,
                startsAt: start,
                endsAt: start.addingTimeInterval(TimeInterval(minutes * 60)),
                status: cancelled ? .cancelled : .planned
            )
        }
    }

    /// Quick logs (one Mixed exercise). Swims 3 and 10 days ago complete their planned swims.
    private static func sampleSessions(
        pools: [Pool],
        planned: [ScheduledSwim],
        now: Date,
        calendar: Calendar
    ) -> [SwimSession] {
        // (days ago, minutes, metres, pool index or nil for another pool)
        let rows: [(Int, Int, Int, Int?)] = [
            (1, 45, 1500, 4), (3, 60, 2000, 2), (5, 30, 1000, nil), (8, 50, 1800, 0),
            (10, 40, 1400, 1), (12, 60, 2200, 2), (15, 45, 1600, 0), (17, 30, 1000, 1),
            (20, 60, 2100, 2), (22, 45, 1500, 0), (25, 50, 1700, 1), (33, 45, 1500, 2),
        ]
        let logs = rows.compactMap { daysAgo, minutes, metres, poolIndex -> SwimSession? in
            guard let start = at(-daysAgo, hour: 18, now: now, calendar: calendar) else { return nil }
            let location: SwimLocation
            if let poolIndex, pools.indices.contains(poolIndex) {
                location = .pool(id: pools[poolIndex].id, name: pools[poolIndex].name)
            } else {
                location = .other(name: "Hotel pool (test)")
            }
            // Link to the planned swim on the same day, for the swims 3 and 10 days ago.
            let linked = [3, 10].contains(daysAgo)
                ? planned.first { calendar.isDate($0.startsAt, inSameDayAs: start) }
                : nil
            return SwimSession(
                startedAt: linked?.startsAt ?? start,
                location: linked.map { SwimLocation.pool(id: $0.poolID, name: $0.poolName) } ?? location,
                items: [.exercise(SwimExercise(stroke: .mixed, metres: metres, durationSeconds: minutes * 60))],
                scheduledSwimID: linked?.id
            )
        }
        // TEST DATA: a swim as Apple Health would hand it over (Phase 2): read-only except for the
        // strokes. Two exercises with different strokes, no pool.
        var health: [SwimSession] = []
        if let start = at(-2, hour: 7, now: now, calendar: calendar) {
            health.append(SwimSession(
                startedAt: start,
                items: [
                    .exercise(SwimExercise(stroke: .frontCrawl, metres: 800, durationSeconds: 1_080)),
                    .exercise(SwimExercise(stroke: .mixed, metres: 400, durationSeconds: 600)),
                ],
                source: .appleHealth
            ))
        }
        return logs + health
    }
}
