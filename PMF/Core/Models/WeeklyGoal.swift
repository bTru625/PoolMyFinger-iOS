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
