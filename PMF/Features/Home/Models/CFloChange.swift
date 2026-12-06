//
//  CFloChange.swift
//  PMF
//

import Foundation

/// A rise in the C.Flo score, played once on Home the first time the app opens in a week
/// (decided 2026-12-05). Only rises count: a score that stays or drops shows no animation.
/// The app doesn't calculate C.Flo: the change is the difference between two scores the data
/// already holds.
nonisolated struct CFloChange: Hashable, Sendable {
    /// Where C.Flo starts, so a first score above it counts as a rise.
    static let startingScore = 1000

    /// The score before, and the score now.
    let from: Int
    let to: Int
    /// The week the new score is for. It decides whether this change was already shown.
    let weekStart: Date

    var points: Int { to - from }

    /// "+5", as shown in the corner of the C.Flo card.
    var text: String { "+\(points)" }

    /// The latest score against the one before it (or `base`, when a test sets one), only when
    /// it went up. nil with no history, or when the score stayed the same or dropped.
    static func latest(in history: [CFloEntry], base: Int? = nil) -> CFloChange? {
        let ordered = history.sorted { $0.weekStart < $1.weekStart }
        guard let latest = ordered.last else { return nil }
        let from = base ?? ordered.dropLast().last?.rating ?? startingScore
        guard latest.rating > from else { return nil }
        return CFloChange(from: from, to: latest.rating, weekStart: latest.weekStart)
    }
}

/// Remembers, on this phone, which week's change each account has already seen, so the
/// animation plays once a week.
nonisolated struct CFloChangeLog {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    static func key(for userID: UUID?) -> String {
        "cfloChangeShown.\(userID?.uuidString ?? "none")"
    }

    func hasShown(_ change: CFloChange, userID: UUID?) -> Bool {
        guard let shown = defaults.object(forKey: Self.key(for: userID)) as? Double else { return false }
        return shown >= change.weekStart.timeIntervalSinceReferenceDate
    }

    func markShown(_ change: CFloChange, userID: UUID?) {
        defaults.set(change.weekStart.timeIntervalSinceReferenceDate, forKey: Self.key(for: userID))
    }
}
