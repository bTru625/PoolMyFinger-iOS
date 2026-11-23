//
//  LogSwimRules.swift
//  PMF
//
//  Rules for Log a swim (F5) that don't depend on the screen, so they can be tested:
//  which planned swims can be logged, how the pool picker orders pools, and time text.
//

import CoreLocation
import Foundation

enum LogSwimRules {
    /// Planned swims older than this many days don't show in the planned swim pull-down.
    static let plannedSwimWindowDays = 21

    /// Planned swims the swimmer can pick to log: not cancelled, already started, not logged
    /// yet, and no older than three weeks (counted from the start of that day). Most recent first.
    static func loggablePlannedSwims(
        _ planned: [ScheduledSwim],
        sessions: [SwimSession],
        now: Date,
        calendar: Calendar = .current
    ) -> [ScheduledSwim] {
        let logged = Set(sessions.compactMap(\.scheduledSwimID))
        guard let earliest = calendar.date(
            byAdding: .day,
            value: -plannedSwimWindowDays,
            to: calendar.startOfDay(for: now)
        ) else { return [] }

        return planned
            .filter { swim in
                swim.status == .planned
                    && !logged.contains(swim.id)
                    && swim.startsAt <= now
                    && swim.startsAt >= earliest
            }
            .sorted { $0.startsAt > $1.startsAt }
    }

    /// Pools the swimmer has used: in a logged swim or a planned swim (any status).
    static func usedPoolIDs(sessions: [SwimSession], planned: [ScheduledSwim]) -> Set<UUID> {
        Set(sessions.compactMap { $0.location?.poolID }).union(planned.map(\.poolID))
    }
}

/// The pool picker's list (F5). With fewer than two letters typed: the swimmer's pools, then
/// the five closest to their postal code (when one is saved and found), then every pool, each
/// alphabetical. From two letters: only the pools whose name matches, alphabetical.
struct PoolPickerList: Hashable {
    enum Kind: Hashable, Sendable {
        case yours, nearYou, all, matches

        var title: String {
            switch self {
            case .yours:   "Your pools"
            case .nearYou: "Near you"
            case .all:     "All pools"
            case .matches: "Matching pools"
            }
        }
    }

    struct Section: Identifiable, Hashable {
        let kind: Kind
        let pools: [Pool]
        var id: Kind { kind }
    }

    static let minimumSearchLength = 2
    static let nearbyCount = 5

    let sections: [Section]

    /// True when a search is running (two letters or more).
    let isSearching: Bool

    init(pools: [Pool], usedPoolIDs: Set<UUID>, origin: CLLocation?, query: String) {
        let alphabetical = pools.sorted {
            $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmed.count >= Self.minimumSearchLength {
            isSearching = true
            let matches = alphabetical.filter { $0.name.localizedStandardContains(trimmed) }
            sections = [Section(kind: .matches, pools: matches)]
            return
        }

        isSearching = false
        var result: [Section] = []

        let yours = alphabetical.filter { usedPoolIDs.contains($0.id) }
        if !yours.isEmpty {
            result.append(Section(kind: .yours, pools: yours))
        }

        if let origin {
            let nearby = pools
                .filter { !usedPoolIDs.contains($0.id) }
                .compactMap { pool -> (Pool, CLLocationDistance)? in
                    guard let latitude = pool.latitude, let longitude = pool.longitude else { return nil }
                    let distance = origin.distance(from: CLLocation(latitude: latitude, longitude: longitude))
                    return (pool, distance)
                }
                .sorted { $0.1 < $1.1 }
                .prefix(Self.nearbyCount)
                .map { $0.0 }
            if !nearby.isEmpty {
                result.append(Section(kind: .nearYou, pools: Array(nearby)))
            }
        }

        result.append(Section(kind: .all, pools: alphabetical))
        sections = result
    }
}

/// Time text for logged swims.
enum SwimTimeText {
    /// "8:05", or "1:02:05" past an hour.
    static func clock(_ seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        let secs = seconds % 60
        if hours > 0 {
            return "\(hours):\(String(format: "%02d", minutes)):\(String(format: "%02d", secs))"
        }
        return "\(minutes):\(String(format: "%02d", secs))"
    }

    /// "1 hr 5 min", "45 min", "0 min" (seconds rounded to the nearest minute).
    static func summary(_ seconds: Int) -> String {
        let totalMinutes = Int((Double(seconds) / 60).rounded())
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        switch (hours, minutes) {
        case (0, let m): return "\(m) min"
        case (let h, 0): return "\(h) hr"
        case (let h, let m): return "\(h) hr \(m) min"
        }
    }

    /// "1500 m".
    static func metres(_ metres: Int) -> String {
        "\(metres.formatted(.number.grouping(.never))) m"
    }

    /// "12.4 km" from 1 km up (one decimal), "850 m" below.
    static func distance(_ metres: Int) -> String {
        guard metres >= 1000 else { return Self.metres(metres) }
        let km = (Double(metres) / 1000).formatted(.number.precision(.fractionLength(1)))
        return "\(km) km"
    }

    /// "7:25 hrs" (hours:minutes).
    static func hours(minutes: Int) -> String {
        "\(minutes / 60):\(String(format: "%02d", minutes % 60)) hrs"
    }
}
