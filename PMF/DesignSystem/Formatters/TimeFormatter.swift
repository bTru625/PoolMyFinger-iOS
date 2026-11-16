//
//  TimeFormatter.swift
//  PMF
//

import Foundation

enum PMFTime {
    /// Formats minutes-since-midnight using the phone's 12/24-hour setting.
    static func string(fromMinutes minutes: Int, calendar: Calendar = .current) -> String {
        let date = calendar.date(
            bySettingHour: minutes / 60,
            minute: minutes % 60,
            second: 0,
            of: Date()
        ) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }

    static func range(start: Int, end: Int) -> String {
        "\(string(fromMinutes: start)) – \(string(fromMinutes: end))"
    }
}
