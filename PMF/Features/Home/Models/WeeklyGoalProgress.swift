//
//  WeeklyGoalProgress.swift
//  PMF
//

import Foundation

/// How far along the week's goal is, and the words for the goal ring on Home.
struct WeeklyGoalProgress: Hashable, Sendable {
    let goal: WeeklyGoal
    let progress: WeekProgress

    /// Amount done in the goal's own unit: swims, metres or minutes.
    private var done: Double {
        switch goal.kind {
        case .swims: Double(progress.swims)
        case .distance: Double(progress.metres)
        case .duration: Double(progress.minutes)
        }
    }

    /// 0 to 1, for the ring. Stays at 1 once the goal is met.
    var fraction: Double {
        guard goal.target > 0 else { return 0 }
        return min(1, max(0, done / Double(goal.target)))
    }

    var percent: Int { Int((fraction * 100).rounded(.down)) }

    /// The three lines in the middle of the ring. The middle one is the figure that matters:
    /// "Completed" / "3/5 swims", or "Swam" / "7.4 / 11 km" / "so far", or the same in hours.
    var lines: [String] {
        switch goal.kind {
        case .swims:
            let unit = goal.target == 1 ? "swim" : "swims"
            return ["Completed", "\(progress.swims)/\(goal.target) \(unit)"]
        case .distance:
            return ["Swam", "\(Self.number(Double(progress.metres) / 1000)) / \(Self.number(Double(goal.target) / 1000)) km", "so far"]
        case .duration:
            return ["Swam", "\(Self.number(Double(progress.minutes) / 60)) / \(Self.number(Double(goal.target) / 60)) hrs", "so far"]
        }
    }

    /// The same words on one line, e.g. "Swam 7.4 / 11 km so far". Used for VoiceOver.
    var text: String { lines.joined(separator: " ") }

    /// "3", "7.4": at most one decimal, no trailing ".0".
    private static func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...1)).grouping(.never))
    }
}
