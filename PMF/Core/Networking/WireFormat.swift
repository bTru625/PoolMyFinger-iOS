//
//  WireFormat.swift
//  PMF
//
//  The backend's plain-string formats that `JSONCoding` doesn't convert: calendar dates
//  ("2026-08-31"), wall-clock times ("17:00:00") and weekday names ("sunday"). The catalog
//  contract sends these as strings on purpose (dates and times are Montréal wall clock, not
//  instants), so repositories turn them into app values here, at the boundary.
//

import Foundation

nonisolated enum WireFormat {
    /// Backend weekday names, Sunday first, so the index + 1 is the app's `dayOfWeek`
    /// (1 = Sunday ... 7 = Saturday, Apple `Calendar` numbering).
    static let weekdays = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]

    /// "wednesday" → 4. nil for anything else.
    static func dayOfWeek(_ weekday: String) -> Int? {
        weekdays.firstIndex(of: weekday.lowercased()).map { $0 + 1 }
    }

    /// "17:05:00" (or "17:05") → 1025 minutes since midnight. nil when it isn't a time.
    static func minutes(fromTime text: String) -> Int? {
        let parts = text.split(separator: ":")
        guard parts.count >= 2,
              let hours = Int(parts[0]), let minutes = Int(parts[1]),
              (0...24).contains(hours), (0..<60).contains(minutes)
        else { return nil }
        return hours * 60 + minutes
    }

    /// "2026-08-31" → the start of that day in `calendar`'s time zone. nil when it isn't a date.
    static func day(_ text: String, calendar: Calendar) -> Date? {
        let parts = text.split(separator: "-")
        guard parts.count == 3, parts[0].count == 4,
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2])
        else { return nil }
        return calendar.date(from: DateComponents(year: year, month: month, day: day))
    }

    /// The start of `date`'s day in `calendar` as "2026-08-31".
    static func dayString(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04ld-%02ld-%02ld", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// Montréal's calendar: the catalog's dates and times are its wall clock.
    static let montreal: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Montreal") ?? .current
        return calendar
    }()
}
