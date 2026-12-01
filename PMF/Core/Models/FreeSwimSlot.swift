//
//  FreeSwimSlot.swift
//  PMF
//

import Foundation

/// A repeating weekly free-swim window.
struct FreeSwimSlot: Hashable, Sendable {
    /// Same numbering as `Calendar.component(.weekday, ...)`: 1 = Sunday ... 7 = Saturday.
    var dayOfWeek: Int
    /// Minutes since midnight.
    var startMinutes: Int
    var endMinutes: Int
    /// Swimmer type when the data has it. nil is treated as all ages when filtering.
    var audience: SwimmerType?
    /// The backend's slot id (stable across imports). Plan a swim needs it to ask for the
    /// slot's plannable dates and to save a swim. nil for slots made by hand (tests, previews).
    var backendID: Int? = nil
    /// Swum in lanes: true when the City's page says so, false when it says not, nil when
    /// unknown (contract `lanes`; the Lane swimming filter shows `true` only).
    var lanes: Bool? = nil
}
