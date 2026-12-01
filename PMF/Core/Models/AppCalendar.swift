//
//  AppCalendar.swift
//  PMF
//

import Foundation

extension Calendar {
    /// The backend's weeks: always Monday to Sunday. Use it only where the app must line up
    /// with a week the backend counts (the goal ring's "this week", the fixtures' week start).
    /// Everything shown to the swimmer (My Swims weeks, calendar grids, date pickers) uses
    /// `Calendar.current`, so it follows the phone's own first day of the week.
    static var backendWeeks: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = 2 // Monday
        calendar.minimumDaysInFirstWeek = 4 // ISO 8601 week numbers
        return calendar
    }
}
