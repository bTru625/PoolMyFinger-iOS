//
//  HomeRepository.swift
//  PMF
//

import Foundation

protocol HomeRepository: Sendable {
    func fetchDashboard() async throws -> HomeDashboard
}

/// TEST DATA for UI development: fictional swims and C.Flo scores, generated from `now`
/// so the current month always has swims. Replace with the backend repository once the
/// swim log, goals and C.Flo endpoints exist.
struct SampleHomeRepository: HomeRepository {
    enum Scenario: Sendable {
        /// About 14 months of swims, 30 weeks of C.Flo, six planned swims and a goal of
        /// 5 swims a week (3 done so far).
        case regular
        /// Like `regular`, but the goal is a distance (11 km a week).
        case distanceGoal
        /// Like `regular`, but the goal is a time (6 hours a week).
        case durationGoal
        /// Has a goal, a couple of swims this month and one planned swim; no C.Flo history yet.
        case newUser
        /// No goal, no swims.
        case noGoal
    }

    var scenario: Scenario = .regular

    func fetchDashboard() async throws -> HomeDashboard {
        let now = Date()
        let calendar = Calendar.current
        switch scenario {
        case .regular, .distanceGoal, .durationGoal:
            let goal: WeeklyGoal = switch scenario {
            case .distanceGoal: WeeklyGoal(kind: .distance, target: 11_000)
            case .durationGoal: WeeklyGoal(kind: .duration, target: 360)
            default: WeeklyGoal(kind: .swims, target: 5)
            }
            let swims = Self.sampleSwims(months: 14, now: now, calendar: calendar)
            return HomeDashboard(
                weeklyGoal: goal,
                cfloHistory: Self.sampleCFlo(now: now, calendar: calendar),
                swims: swims,
                scheduledSwims: Self.samplePlannedSwims(count: 6, now: now, calendar: calendar),
                firstName: "Test",
                // Fictional progress so far this week.
                weekProgress: WeekProgress(swims: 3, metres: 7_400, minutes: 150),
                swimAmounts: Self.sampleAmounts(for: swims)
            )
        case .newUser:
            let today = calendar.startOfDay(for: now)
            let swims = [0, 2].compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
                .filter { calendar.isDate($0, equalTo: now, toGranularity: .month) }
                .map { $0.addingTimeInterval(18 * 3600) }
            return HomeDashboard(
                weeklyGoal: WeeklyGoal(kind: .swims, target: 3),
                cfloHistory: [],
                swims: swims,
                scheduledSwims: Self.samplePlannedSwims(count: 1, now: now, calendar: calendar),
                firstName: "Test",
                weekProgress: WeekProgress(swims: 1, metres: 1_500, minutes: 45),
                swimAmounts: Self.sampleAmounts(for: swims)
            )
        case .noGoal:
            return HomeDashboard(weeklyGoal: nil, cfloHistory: [], swims: [], firstName: "Test")
        }
    }

    /// Fictional time and distance for each swim: 30 to 70 minutes at about 36 m a minute.
    static func sampleAmounts(for swims: [Date]) -> [SwimAmount] {
        swims.enumerated().map { index, date in
            let minutes = 30 + (index * 7 % 6) * 8
            return SwimAmount(date: date, minutes: minutes, metres: minutes * 36)
        }
    }

    /// Fictional swims: weekday-weighted, with a few quieter months, up to today.
    static func sampleSwims(months: Int, now: Date, calendar: Calendar) -> [Date] {
        var random = SeededRandom(seed: 0x5EED)
        let today = calendar.startOfDay(for: now)
        guard
            let thisMonth = calendar.dateInterval(of: .month, for: now)?.start,
            let start = calendar.date(byAdding: .month, value: -(months - 1), to: thisMonth)
        else { return [] }
        // Chance of a swim by weekday, Sunday first.
        let weekdayChance = [0.25, 0.55, 0.15, 0.55, 0.15, 0.35, 0.45]

        var swims: [Date] = []
        var day = start
        while day <= today {
            let weekday = calendar.component(.weekday, from: day)
            let month = calendar.component(.month, from: day)
            let monthFactor = month % 5 == 0 ? 0.4 : 1.0
            if random.next() < weekdayChance[weekday - 1] * monthFactor {
                swims.append(day.addingTimeInterval(18 * 3600))
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return swims
    }

    /// Fictional planned swims at the seed pools, from tomorrow on, two with a test buddy.
    static func samplePlannedSwims(count: Int, now: Date, calendar: Calendar) -> [ScheduledSwim] {
        let pools = PMFSeedData.pools(now: now, calendar: calendar)
        let today = calendar.startOfDay(for: now)
        let buddy = SwimBuddy(username: "test_ana", displayName: "Ana (test)", status: .accepted, since: now)
        // (days from today, start hour, minutes long, pool index, with buddy)
        let plan: [(Int, Int, Int, Int, Bool)] = [
            (1, 12, 90, 0, true), (2, 17, 60, 8, false), (4, 7, 60, 4, false),
            (6, 12, 90, 0, true), (8, 17, 60, 8, false), (11, 10, 90, 1, false),
        ]
        return plan.prefix(count).compactMap { entry -> ScheduledSwim? in
            let (days, hour, minutes, poolIndex, withBuddy) = entry
            guard
                pools.indices.contains(poolIndex),
                let day = calendar.date(byAdding: .day, value: days, to: today),
                let start = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day)
            else { return nil }
            let pool = pools[poolIndex]
            return ScheduledSwim(
                poolID: pool.id,
                poolName: pool.name,
                startsAt: start,
                endsAt: start.addingTimeInterval(TimeInterval(minutes * 60)),
                swimmingWith: withBuddy ? buddy : nil
            )
        }
    }

    /// Fictional weekly C.Flo scores (not calculated), rising overall, latest week up.
    static func sampleCFlo(now: Date, calendar: Calendar) -> [CFloEntry] {
        guard let thisWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start else { return [] }
        let changes = [0, 38, 30, 21, 12, -7, 10, 9, 8, -4, 7, 6, 6, -8, 5, 5, 4, 4, -3, 4,
                       3, 3, -5, 3, 3, 2, 3, -2, 2, 3]
        var rating = 1000
        return changes.enumerated().compactMap { index, change in
            rating += change
            let weeksAgo = changes.count - 1 - index
            guard let week = calendar.date(byAdding: .day, value: -7 * weeksAgo, to: thisWeek) else { return nil }
            return CFloEntry(weekStart: week, rating: rating)
        }
    }
}

/// Small deterministic generator so sample data looks the same on every run.
private struct SeededRandom {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    /// A value in 0..<1.
    mutating func next() -> Double {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Double(state >> 11) / Double(UInt64(1) << 53)
    }
}
