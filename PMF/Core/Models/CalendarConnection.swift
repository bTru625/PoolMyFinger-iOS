//
//  CalendarConnection.swift
//  PMF
//

import Foundation

/// The signed-in user's Google Calendar connection. The backend keeps the token and writes
/// every planned swim into a "Pool My Finger" calendar while it's connected (decided
/// 2026-11-29). Disconnecting is how a user stops adding swims.
struct CalendarConnection: Hashable, Sendable {
    enum Status: Hashable, Sendable {
        case active
        /// Google refused the token; the user reconnects in Profile > Google Calendar.
        case needsReconnect
    }

    var accountEmail: String
    var status: Status
}
