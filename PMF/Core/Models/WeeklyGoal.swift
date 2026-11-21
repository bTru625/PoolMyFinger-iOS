//
//  WeeklyGoal.swift
//  PMF
//

import Foundation

/// A weekly swim goal. Home shows progress toward it; My Swims will manage goals (F3, F4).
struct WeeklyGoal: Hashable, Sendable {
    enum Kind: String, Hashable, Sendable, CaseIterable {
        /// Number of swims in the week.
        case swims
        /// Distance swum in the week.
        case distance
        /// Time swum in the week.
        case duration
    }

    var kind: Kind
    /// Swims, metres or minutes per week, depending on `kind`.
    var target: Int
}

// MARK: - Goal setting rules (decided 2026-11-21, see CLAUDE.md section 7.5)

extension WeeklyGoal.Kind {
    /// The name on the goal sheet's type picker.
    var title: String {
        switch self {
        case .swims: "Frequency"
        case .duration: "Time"
        case .distance: "Distance"
        }
    }

    /// Smallest and largest weekly target the goal sheet's wheels offer, in the goal's unit.
    /// Frequency 1–10 swims; Time 15 min to 20 hrs 45 min; Distance 100 m to 50.9 km.
    var targetRange: ClosedRange<Int> {
        switch self {
        case .swims: 1...10
        case .duration: 15...(20 * 60 + 45)
        case .distance: 100...50_900
        }
    }

    /// Where the wheels start when this type is picked and there's no goal of this type yet.
    var defaultTarget: Int {
        switch self {
        case .swims: 2
        case .duration: 60
        case .distance: 2_000
        }
    }

    /// The quick raise buttons shown when editing an existing goal of this type, in the goal's
    /// unit: +1 swim; +30 min, +1 hr; +500 m, +1 km.
    var raiseSteps: [Int] {
        switch self {
        case .swims: [1]
        case .duration: [30, 60]
        case .distance: [500, 1_000]
        }
    }

    /// "+1 swim", "+30 min", "+1 hr", "+500 m", "+1 km".
    func raiseLabel(_ step: Int) -> String {
        "+" + WeeklyGoal(kind: self, target: step).amountText
    }
}

extension WeeklyGoal {
    /// The target in words: "3 swims", "1 hr 30 min", "2.5 km", "500 m".
    var amountText: String {
        switch kind {
        case .swims:
            return target == 1 ? "1 swim" : "\(target) swims"
        case .duration:
            let hours = target / 60, minutes = target % 60
            let hourText = hours == 1 ? "1 hr" : "\(hours) hrs"
            switch (hours, minutes) {
            case (0, _): return "\(minutes) min"
            case (_, 0): return hourText
            default: return "\(hourText) \(minutes) min"
            }
        case .distance:
            if target < 1_000 { return "\(target) m" }
            let km = Double(target) / 1_000
            return km.formatted(.number.precision(.fractionLength(0...1)).grouping(.never)) + " km"
        }
    }

    /// "3 swims a week", for the Profile row and VoiceOver.
    var summary: String { "\(amountText) a week" }
}
