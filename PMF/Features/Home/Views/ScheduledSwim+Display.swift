//
//  ScheduledSwim+Display.swift
//  PMF
//

import Foundation

/// Text shared by the Next swim card and the Upcoming swims list.
extension ScheduledSwim {
    /// "Now", "Today", "Tomorrow" or "Saturday, Nov 22".
    func dayLabel(at now: Date, calendar: Calendar = .current) -> String {
        if startsAt <= now && now < endsAt { return "Now" }
        if calendar.isDate(startsAt, inSameDayAs: now) { return "Today" }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now),
           calendar.isDate(startsAt, inSameDayAs: tomorrow) {
            return "Tomorrow"
        }
        return startsAt.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
    }

    /// "12:00 PM – 1:30 PM", following the phone's 12/24-hour setting.
    var timeRange: String {
        "\(startsAt.formatted(date: .omitted, time: .shortened)) – \(endsAt.formatted(date: .omitted, time: .shortened))"
    }
}
