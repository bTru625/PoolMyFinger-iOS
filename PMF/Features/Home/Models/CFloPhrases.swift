//
//  CFloPhrases.swift
//  PMF
//

import Foundation

/// How a swimmer's C.Flo moved since the previous week.
enum CFloTrend: Hashable, Sendable {
    case rising
    case steady
    case falling
}

/// The encouraging line under the C.Flo score on Home.
enum CFloPhrases {
    /// The most characters a phrase can have. The phrase card on Home is about 150 pt wide
    /// and three lines tall in 13 pt italic text, which holds around 60 characters.
    static let maxLength = 60

    // TODO: Replace these placeholders with the full phrase collection
    // (backlog: "C.Flo phrase collection", Phase 2).
    static let placeholders: [CFloTrend: [String]] = [
        .rising: [
            "You're building a real habit. Keep it going!",
            "Your consistency is paying off.",
        ],
        .steady: [
            "Steady swimming. Nice and consistent.",
            "Holding strong. Every week counts.",
        ],
        .falling: [
            "Every swim is a fresh start.",
            "One swim this week gets you back on track.",
        ],
    ]

    /// nil without at least two weekly scores to compare.
    static func trend(for history: [CFloEntry]) -> CFloTrend? {
        let sorted = history.sorted { $0.weekStart < $1.weekStart }
        guard sorted.count >= 2 else { return nil }
        let change = sorted[sorted.count - 1].rating - sorted[sorted.count - 2].rating
        if change > 0 { return .rising }
        if change < 0 { return .falling }
        return .steady
    }

    /// The phrase for this history, or "" when there is no history to go on.
    /// The pick depends on the latest week, so the phrase stays the same all week. Monday weeks,
    /// like the C.Flo rows it comes from.
    static func phrase(for history: [CFloEntry], calendar: Calendar = .backendWeeks) -> String {
        guard
            let trend = trend(for: history),
            let phrases = placeholders[trend], !phrases.isEmpty,
            let latest = history.max(by: { $0.weekStart < $1.weekStart })
        else { return "" }
        let week = calendar.component(.weekOfYear, from: latest.weekStart)
        return phrases[week % phrases.count]
    }
}
