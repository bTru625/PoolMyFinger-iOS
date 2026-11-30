//
//  PoolDetailViewModel.swift
//  PMF
//

import Foundation

/// One day on the pool detail page (S4).
struct PoolDetailDay: Identifiable, Hashable {
    /// Start of the day.
    let date: Date
    let isToday: Bool
    let isTomorrow: Bool
    /// Empty when the pool is closed all day or has no free swim that day.
    let slots: [PoolDetailSlot]
    /// Set when the pool is closed for the whole day.
    let closure: ScheduleException?
    /// Partial closures and changed hours on this day.
    let notices: [ScheduleException]

    var id: Date { date }
}

/// One free-swim slot on a specific date.
struct PoolDetailSlot: Identifiable, Hashable {
    enum State: Hashable {
        case upcoming
        case now
        case ended
        /// A partial closure covers this slot.
        case cancelled
    }

    let slot: FreeSwimSlot
    /// Start of the slot's day.
    let date: Date
    let state: State

    var id: String { "\(date.timeIntervalSinceReferenceDate)-\(slot.startMinutes)-\(slot.endMinutes)" }

    /// Signed-in users can plan a swim from slots that haven't ended or been cancelled.
    var isPlannable: Bool { state == .upcoming || state == .now }
}

/// Pool detail (S4). Works on the `Pool` the Swim Times list already loaded.
/// When the catalog routes exist, this may fetch a fresher copy of the pool.
@MainActor
@Observable
final class PoolDetailViewModel {
    /// Days shown on the page, starting today.
    static let daysShown = 7

    let pool: Pool
    /// The Swim Times filter the pool was opened from. nil when opened from anywhere else.
    let filter: ScheduleFilter?

    init(pool: Pool, filter: ScheduleFilter? = nil) {
        self.pool = pool
        self.filter = filter
    }

    /// The week's slots that match the Swim Times filter, grouped by day, for the highlighted
    /// "Based on your filters" card. Only slots that can still be swum (not ended or cancelled).
    /// Empty when no filter picks out slots, or nothing matches: the card is then hidden.
    func highlightedDays(from now: Date, calendar: Calendar = .current) -> [PoolDetailDay] {
        guard let filter, filter.hasSlotFilters else { return [] }
        return week(from: now, calendar: calendar).compactMap { day in
            let matching = day.slots.filter {
                $0.isPlannable && filter.slotMatches($0.slot, now: now, calendar: calendar)
            }
            guard !matching.isEmpty else { return nil }
            return PoolDetailDay(
                date: day.date, isToday: day.isToday, isTomorrow: day.isTomorrow,
                slots: matching, closure: nil, notices: []
            )
        }
    }

    /// Today, for the pool card's "Today's free swim times".
    func today(from now: Date, calendar: Calendar = .current) -> PoolDetailDay? {
        week(from: now, calendar: calendar).first
    }

    /// The days in the coming week that fall on the given weekdays (1 = Sunday ... 7 = Saturday),
    /// Monday first. The week starts today, so each weekday appears once, and a swim planned
    /// from it is for that day's next occurrence.
    func days(
        onWeekdays weekdays: Set<Int>,
        from now: Date,
        calendar: Calendar = .current
    ) -> [PoolDetailDay] {
        let week = week(from: now, calendar: calendar)
        return ScheduleFilter.weekOrder.compactMap { weekday in
            guard weekdays.contains(weekday) else { return nil }
            return week.first { calendar.component(.weekday, from: $0.date) == weekday }
        }
    }

    /// The next seven days starting today, with each day's slots, closures and notices.
    func week(from now: Date, calendar: Calendar = .current) -> [PoolDetailDay] {
        let today = calendar.startOfDay(for: now)
        let nowMinutes = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)

        return (0..<Self.daysShown).compactMap { offset -> PoolDetailDay? in
            guard let date = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            let weekday = calendar.component(.weekday, from: date)
            let exceptions = pool.exceptions
                .filter { calendar.isDate($0.date, inSameDayAs: date) }
                .sorted { ($0.startMinutes ?? -1) < ($1.startMinutes ?? -1) }
            let closure = exceptions.first { $0.kind == .closed && $0.isAllDay }
            let partialClosures = exceptions.filter { $0.kind == .closed && !$0.isAllDay }

            let slots: [PoolDetailSlot]
            if closure != nil {
                slots = []
            } else {
                slots = pool.slots
                    .filter { $0.dayOfWeek == weekday }
                    .sorted { $0.startMinutes < $1.startMinutes }
                    .map { slot -> PoolDetailSlot in
                        let state: PoolDetailSlot.State
                        if partialClosures.contains(where: { $0.overlaps(slot) }) {
                            state = .cancelled
                        } else if offset == 0 && slot.endMinutes <= nowMinutes {
                            state = .ended
                        } else if offset == 0 && slot.startMinutes <= nowMinutes {
                            state = .now
                        } else {
                            state = .upcoming
                        }
                        return PoolDetailSlot(slot: slot, date: date, state: state)
                    }
            }

            return PoolDetailDay(
                date: date,
                isToday: offset == 0,
                isTomorrow: offset == 1,
                slots: slots,
                closure: closure,
                notices: exceptions.filter { $0 != closure }
            )
        }
    }

    /// Closures and changes after the seven days shown, soonest first.
    func laterChanges(from now: Date, calendar: Calendar = .current) -> [ScheduleException] {
        let today = calendar.startOfDay(for: now)
        guard let end = calendar.date(byAdding: .day, value: Self.daysShown, to: today) else { return [] }
        return pool.exceptions
            .filter { calendar.startOfDay(for: $0.date) >= end }
            .sorted { $0.date < $1.date }
    }

    /// Apple Maps directions to the pool: by coordinates when known, otherwise by address.
    var directionsURL: URL? {
        var components = URLComponents(string: "https://maps.apple.com/")
        let destination: String
        if let latitude = pool.latitude, let longitude = pool.longitude {
            destination = "\(latitude),\(longitude)"
        } else {
            destination = "\(pool.address), Montréal, QC"
        }
        components?.queryItems = [
            URLQueryItem(name: "daddr", value: destination),
            URLQueryItem(name: "q", value: pool.name),
        ]
        return components?.url
    }

    /// "Indoor", "Outdoor" or "Indoor & outdoor".
    var typeLabel: String {
        switch (pool.types.contains(.indoor), pool.types.contains(.outdoor)) {
        case (true, true):  "Indoor & outdoor"
        case (false, true): "Outdoor"
        default:            "Indoor"
        }
    }

    func isStale(at now: Date) -> Bool { pool.isStale(at: now) }
}
