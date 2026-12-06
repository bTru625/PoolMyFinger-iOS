//
//  HomeDashboard.swift
//  PMF
//

import Foundation

/// One weekly C.Flo score. The app only displays it: how C.Flo is calculated, and where
/// (app or backend), is not part of the app yet.
struct CFloEntry: Hashable, Sendable {
    /// Start of the week the score is for.
    var weekStart: Date
    var rating: Int
}

/// What the Home dashboard (H1) shows.
struct HomeDashboard: Hashable, Sendable {
    /// The swimmer's weekly goal, or nil when they haven't set one. C.Flo stays hidden until
    /// there is one.
    var weeklyGoal: WeeklyGoal?
    /// Weekly C.Flo scores, oldest first. Empty when there is no history yet.
    var cfloHistory: [CFloEntry]
    /// Start time of every logged swim.
    var swims: [Date]
    /// Planned swims the user already logged (a log links to the swim it completes).
    var loggedPlannedSwimIDs: Set<UUID> = []
    /// Planned swims from the in-app calendar (any order; cancelled ones are ignored).
    var scheduledSwims: [ScheduledSwim] = []
    /// For the welcome line. nil when unknown (the line then has no name).
    // TODO: Fill from the backend profile (GET /me) once the profile endpoint exists.
    var firstName: String? = nil
    /// What the swimmer has done so far this week, for the goal ring.
    var weekProgress = WeekProgress()
    /// Time and distance of every logged swim, for the Month tab's totals.
    /// Empty when there are none.
    var swimAmounts: [SwimAmount] = []

    var hasGoal: Bool { weeklyGoal != nil }

    static let empty = HomeDashboard(weeklyGoal: nil, cfloHistory: [], swims: [])
}

/// Totals for the current week, whatever the goal type.
struct WeekProgress: Hashable, Sendable {
    var swims = 0
    var metres = 0
    var minutes = 0
}

/// How long and how far one logged swim was.
struct SwimAmount: Hashable, Sendable {
    var date: Date
    var minutes: Int
    var metres: Int
    /// The pool's name (or the typed "other pool" name), when the swim has one.
    var poolName: String? = nil
}
