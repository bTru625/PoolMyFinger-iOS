//
//  SwimStats.swift
//  PMF
//
//  Numbers for the My Swims view that don't depend on the screen, so they can be tested: the
//  accomplishments card and the per-week and per-month totals behind the graphs. Time is each
//  swim's total (exercise times plus counted rest) and distance is its total metres.
//

import Foundation

/// Totals for one calendar week or month, for the My Swims graphs.
struct PeriodTotal: Identifiable, Hashable, Sendable {
    /// First day of the week or month.
    let start: Date
    let minutes: Int
    let metres: Int
    /// The week or month that's still in progress.
    let isCurrent: Bool
    /// "2026-11-15" for a week, "2026-11" for a month. Also the chart's x value, so periods
    /// stay unique across years.
    let id: String

    var hours: Double { Double(minutes) / 60 }
    var kilometers: Double { Double(metres) / 1000 }
}

/// What the accomplishments card at the top of My Swims shows.
struct SwimAccomplishments: Hashable, Sendable {
    var swims = 0
    var metres = 0
    var minutes = 0
    /// Farthest single swim, in metres. 0 when no swim has a distance.
    var farthestSwimMetres = 0
    /// Longest single swim, in minutes. 0 when no swim has a time.
    var longestSwimMinutes = 0
    /// Most metres swum in one calendar week. 0 when no swim has a distance.
    var bestWeekMetres = 0
    /// The first logged swim, for "Swimming since".
    var firstSwim: Date?

    var hasPersonalBests: Bool {
        farthestSwimMetres > 0 || longestSwimMinutes > 0 || bestWeekMetres > 0
    }
}

/// Which period the My Swims graphs show.
enum ProgressPeriod: String, CaseIterable, Identifiable, Hashable {
    case weeks, months

    var id: Self { self }

    var title: String {
        switch self {
        case .weeks: "Weeks"
        case .months: "Months"
        }
    }
}

/// Which measure the My Swims graphs show.
enum ProgressMetric: String, CaseIterable, Identifiable, Hashable {
    case time, distance

    var id: Self { self }

    var title: String {
        switch self {
        case .time: "Time"
        case .distance: "Distance"
        }
    }
}

enum SwimStats {
    /// Weeks shown by the weekly graph, this week included.
    static let weeksShown = 6

    static func accomplishments(_ sessions: [SwimSession], calendar: Calendar = .current) -> SwimAccomplishments {
        var result = SwimAccomplishments()
        result.swims = sessions.count
        result.metres = sessions.reduce(0) { $0 + $1.totalMetres }
        result.minutes = sessions.reduce(0) { $0 + $1.totalMinutes }
        result.farthestSwimMetres = sessions.map(\.totalMetres).max() ?? 0
        result.longestSwimMinutes = sessions.map(\.totalMinutes).max() ?? 0
        result.firstSwim = sessions.map(\.startedAt).min()

        var metresByWeek: [Date: Int] = [:]
        for session in sessions {
            if let week = calendar.dateInterval(of: .weekOfYear, for: session.startedAt)?.start {
                metresByWeek[week, default: 0] += session.totalMetres
            }
        }
        result.bestWeekMetres = metresByWeek.values.max() ?? 0
        return result
    }

    /// The last `count` calendar weeks, oldest first, ending with the week containing `now`.
    /// Weeks with no swims are there with zeros.
    static func weeklyTotals(
        _ sessions: [SwimSession],
        through now: Date,
        count: Int = weeksShown,
        calendar: Calendar = .current
    ) -> [PeriodTotal] {
        guard let thisWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start else { return [] }
        return (0..<count).reversed().compactMap { weeksAgo -> PeriodTotal? in
            guard
                let start = calendar.date(byAdding: .weekOfYear, value: -weeksAgo, to: thisWeek),
                let interval = calendar.dateInterval(of: .weekOfYear, for: start)
            else { return nil }
            let inWeek = sessions.filter { interval.contains($0.startedAt) }
            let parts = calendar.dateComponents([.year, .month, .day], from: start)
            return PeriodTotal(
                start: start,
                minutes: inWeek.reduce(0) { $0 + $1.totalMinutes },
                metres: inWeek.reduce(0) { $0 + $1.totalMetres },
                isCurrent: weeksAgo == 0,
                id: String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
            )
        }
    }

    /// Every month from the first swim's through the one containing `now`, oldest first,
    /// months with no swims included. Empty when nothing has been logged.
    static func monthlyTotals(
        _ sessions: [SwimSession],
        through now: Date,
        calendar: Calendar = .current
    ) -> [PeriodTotal] {
        guard
            let first = sessions.map(\.startedAt).min(),
            let firstMonth = calendar.dateInterval(of: .month, for: first)?.start,
            let currentMonth = calendar.dateInterval(of: .month, for: now)?.start
        else { return [] }

        var minutes: [Date: Int] = [:]
        var metres: [Date: Int] = [:]
        for session in sessions {
            if let month = calendar.dateInterval(of: .month, for: session.startedAt)?.start {
                minutes[month, default: 0] += session.totalMinutes
                metres[month, default: 0] += session.totalMetres
            }
        }

        var result: [PeriodTotal] = []
        var month = firstMonth
        while month <= currentMonth {
            let parts = calendar.dateComponents([.year, .month], from: month)
            result.append(PeriodTotal(
                start: month,
                minutes: minutes[month] ?? 0,
                metres: metres[month] ?? 0,
                isCurrent: month == currentMonth,
                id: String(format: "%04d-%02d", parts.year ?? 0, parts.month ?? 0)
            ))
            guard let next = calendar.date(byAdding: .month, value: 1, to: month) else { break }
            month = next
        }
        return result
    }

    /// Top of a graph's y axis: the best period plus 15%, rounded up (at least 1).
    static func yMax(for values: [Double]) -> Double {
        max(1, ((values.max() ?? 0) * 1.15).rounded(.up))
    }
}
