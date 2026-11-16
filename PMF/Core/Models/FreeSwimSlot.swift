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
}
