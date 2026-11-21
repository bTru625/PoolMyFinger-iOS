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
    /// C.Flo stays hidden until the swimmer has a weekly goal.
    var hasGoal: Bool
    /// Weekly C.Flo scores, oldest first. Empty when there is no history yet.
    var cfloHistory: [CFloEntry]
    /// Start time of every logged swim.
    var swims: [Date]
    /// Planned swims from the in-app calendar (any order; cancelled ones are ignored).
    var scheduledSwims: [ScheduledSwim] = []
    /// For the welcome line. nil when unknown (the line then has no name).
    // TODO: Fill from the backend profile (GET /me) once the profile endpoint exists.
    var firstName: String? = nil

    static let empty = HomeDashboard(hasGoal: false, cfloHistory: [], swims: [])
}
