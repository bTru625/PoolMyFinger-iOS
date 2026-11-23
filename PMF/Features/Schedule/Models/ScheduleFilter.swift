//
//  ScheduleFilter.swift
//  PMF
//

import Foundation

/// The filters from the Swim Times drawer. An empty set or nil means "no filter".
struct ScheduleFilter: Equatable {
    var swimmerTypes: Set<SwimmerType> = []
    var poolTypes: Set<PoolType> = []
    /// `Calendar` weekday numbers: 1 = Sunday ... 7 = Saturday.
    var days: Set<Int> = []
    /// Minutes since midnight. Both non-nil means a time range is active.
    var timeStartMinutes: Int?
    var timeEndMinutes: Int?
    /// false: any slot that overlaps the range. true: only slots fully inside it.
    var requireFullyInside = false
    var boroughs: Set<String> = []
    var swimNow = false
    /// When set, pools are listed nearest first from this postal code (it sorts, it doesn't hide).
    var nearPostalCode: PostalCode?

    static let defaultTimeStart = 17 * 60
    static let defaultTimeEnd = 20 * 60

    var hasTimeRange: Bool { timeStartMinutes != nil && timeEndMinutes != nil }

    /// Number of filter groups in use. Drives the badge on the filter button.
    var activeCount: Int {
        [!swimmerTypes.isEmpty, !poolTypes.isEmpty, !days.isEmpty,
         hasTimeRange, !boroughs.isEmpty, swimNow, nearPostalCode != nil]
            .filter { $0 }.count
    }

    var isActive: Bool { activeCount > 0 }

    /// A filter that picks out particular slots (not just pools). Pool detail highlights the
    /// slots these match. Pool type, neighbourhood and distance don't count.
    var hasSlotFilters: Bool {
        !swimmerTypes.isEmpty || !days.isEmpty || hasTimeRange || swimNow
    }

    // MARK: Changes (keeps "Swim now" and day/time exclusive)

    /// Turning Swim now on clears day and time range.
    mutating func setSwimNow(_ on: Bool) {
        swimNow = on
        if on { clearDaysAndTime() }
    }

    /// Choosing a day turns Swim now off.
    mutating func toggleDay(_ day: Int) {
        swimNow = false
        if days.contains(day) { days.remove(day) } else { days.insert(day) }
    }

    mutating func setOnlyDay(_ day: Int) {
        swimNow = false
        days = [day]
    }

    /// Choosing a time range turns Swim now off.
    mutating func setTimeRangeActive(_ on: Bool) {
        if on {
            swimNow = false
            timeStartMinutes = timeStartMinutes ?? Self.defaultTimeStart
            timeEndMinutes = timeEndMinutes ?? Self.defaultTimeEnd
        } else {
            timeStartMinutes = nil
            timeEndMinutes = nil
            requireFullyInside = false
        }
    }

    mutating func setTime(start: Int, end: Int) {
        swimNow = false
        timeStartMinutes = start
        timeEndMinutes = end > start ? end : min(start + 30, 1439)
    }

    private mutating func clearDaysAndTime() {
        days = []
        timeStartMinutes = nil
        timeEndMinutes = nil
        requireFullyInside = false
    }

    mutating func clearAll() { self = ScheduleFilter() }

    // MARK: Active chips

    enum Removal: Hashable {
        case swimmerType(SwimmerType)
        case poolType(PoolType)
        case day(Int)
        case time
        case borough(String)
        case swimNow
        case nearPostalCode
    }

    struct Chip: Identifiable {
        let title: String
        let removal: Removal
        var id: Removal { removal }
    }

    func chips(calendar: Calendar = .current) -> [Chip] {
        var result: [Chip] = []
        if swimNow { result.append(Chip(title: "Swim now", removal: .swimNow)) }
        if let nearPostalCode { result.append(Chip(title: "Near \(nearPostalCode.value)", removal: .nearPostalCode)) }
        for type in SwimmerType.allCases where swimmerTypes.contains(type) {
            result.append(Chip(title: type.title, removal: .swimmerType(type)))
        }
        for type in [PoolType.indoor, .outdoor] where poolTypes.contains(type) {
            result.append(Chip(title: type == .indoor ? "Indoor" : "Outdoor", removal: .poolType(type)))
        }
        for day in Self.weekOrder where days.contains(day) {
            result.append(Chip(title: calendar.shortWeekdaySymbols[day - 1], removal: .day(day)))
        }
        if let start = timeStartMinutes, let end = timeEndMinutes {
            result.append(Chip(title: PMFTime.range(start: start, end: end), removal: .time))
        }
        for borough in boroughs.sorted() {
            result.append(Chip(title: borough, removal: .borough(borough)))
        }
        return result
    }

    mutating func remove(_ removal: Removal) {
        switch removal {
        case .swimmerType(let t): swimmerTypes.remove(t)
        case .poolType(let t):    poolTypes.remove(t)
        case .day(let d):         days.remove(d)
        case .time:               setTimeRangeActive(false)
        case .borough(let b):     boroughs.remove(b)
        case .swimNow:            swimNow = false
        case .nearPostalCode:     nearPostalCode = nil
        }
    }

    /// Monday first.
    static let weekOrder = [2, 3, 4, 5, 6, 7, 1]

    // MARK: Matching

    func matches(_ pool: Pool, now: Date, calendar: Calendar = .current) -> Bool {
        if !poolTypes.isEmpty && Set(pool.types).isDisjoint(with: poolTypes) { return false }
        if !boroughs.isEmpty && !boroughs.contains(pool.region.name) { return false }

        guard hasSlotFilters else { return true }
        return pool.slots.contains { slotMatches($0, now: now, calendar: calendar) }
    }

    func slotMatches(_ slot: FreeSwimSlot, now: Date, calendar: Calendar = .current) -> Bool {
        if !swimmerTypes.isEmpty && !swimmerTypes.contains(slot.audience ?? .allAges) { return false }
        if !days.isEmpty && !days.contains(slot.dayOfWeek) { return false }

        if let start = timeStartMinutes, let end = timeEndMinutes {
            if requireFullyInside {
                if !(slot.startMinutes >= start && slot.endMinutes <= end) { return false }
            } else {
                if !(slot.startMinutes < end && slot.endMinutes > start) { return false }
            }
        }

        if swimNow {
            guard slot.dayOfWeek == calendar.component(.weekday, from: now) else { return false }
            let minutes = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)
            let openWithTimeLeft = slot.startMinutes <= minutes && slot.endMinutes - minutes >= 30
            let startsWithinHour = slot.startMinutes > minutes && slot.startMinutes <= minutes + 60
            if !(openWithTimeLeft || startsWithinHour) { return false }
        }
        return true
    }
}
