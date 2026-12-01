//
//  PlanSwimRules.swift
//  PMF
//
//  The Plan a swim sheet's rules that don't need the UI, so they can be tested on their own.
//  Which dates a slot can be planned on always comes from the backend (`datesBySlot`); these
//  rules only sort, filter and combine what it sent.
//

import Foundation

/// A logged swim's pool and day, for "Recent Pools".
struct PoolVisit: Hashable, Sendable {
    var poolID: UUID
    var date: Date
}

/// One session's part of a planned swim: a swim across back-to-back sessions has one per
/// session, each inside its own slot.
struct PlanPart: Hashable, Sendable {
    var slotID: Int
    var startMinutes: Int
    var endMinutes: Int
}

/// One free-swim time on the chosen date, as the sheet shows it.
struct PlanSlotChoice: Identifiable, Hashable {
    let slot: FreeSwimSlot
    /// The user already has a swim planned in this session (one per session).
    let isPlanned: Bool
    /// Today, and the session is over.
    let hasEnded: Bool

    var id: Int { slot.backendID ?? slot.startMinutes }
    var isSelectable: Bool { !isPlanned && !hasEnded }
}

enum PlanSwimRules {
    /// Times move in 5-minute steps.
    static let minuteStep = 5
    /// "Recent Pools": pools swum at in the last two months.
    static let recentMonths = 2
    /// How far ahead the calendar offers dates: the backend's series horizon, 12 weeks.
    static let horizonDays = 12 * 7
    /// Sessions at one pool on one date join up when the next starts no more than this many
    /// minutes after one ends (decided 2026-11-29): pools often list a short gap to set up
    /// lanes or change age groups, but stay open.
    static let maxJoinGapMinutes = 15

    // MARK: Pools

    /// Pools from logged swims in the last `recentMonths` months, most recent first.
    static func recentPools(
        _ pools: [Pool], visits: [PoolVisit], now: Date, calendar: Calendar = .current
    ) -> [Pool] {
        guard let since = calendar.date(byAdding: .month, value: -recentMonths, to: now) else { return [] }
        var seen = Set<UUID>()
        let ids = visits
            .filter { $0.date >= since && $0.date <= now }
            .sorted { $0.date > $1.date }
            .compactMap { seen.insert($0.poolID).inserted ? $0.poolID : nil }
        return ids.compactMap { id in pools.first { $0.id == id } }
    }

    /// Every pool not in `excluding`, A–Z.
    static func otherPools(_ pools: [Pool], excluding recent: [Pool]) -> [Pool] {
        let recentIDs = Set(recent.map(\.id))
        return alphabetical(pools.filter { !recentIDs.contains($0.id) })
    }

    /// Pools whose name contains the search text (case and accents ignored), A–Z.
    static func search(_ pools: [Pool], text: String) -> [Pool] {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return alphabetical(pools) }
        return alphabetical(pools.filter {
            $0.name.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        })
    }

    static func alphabetical(_ pools: [Pool]) -> [Pool] {
        pools.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    // MARK: Dates and slots

    /// Every day at least one slot can be planned on: the days the calendar lets you pick.
    static func availableDays(_ datesBySlot: [Int: Set<Date>]) -> Set<Date> {
        datesBySlot.values.reduce(into: Set<Date>()) { $0.formUnion($1) }
    }

    /// The pool's slots that run on `date`, by start time, with whether each can be picked.
    /// `editing` is the planned swim being edited: its own session doesn't count as taken.
    static func slots(
        on date: Date,
        pool: Pool,
        datesBySlot: [Int: Set<Date>],
        planned: [ScheduledSwim],
        editing: ScheduledSwim? = nil,
        now: Date,
        calendar: Calendar = .current
    ) -> [PlanSlotChoice] {
        let day = calendar.startOfDay(for: date)
        let isToday = calendar.isDate(day, inSameDayAs: now)
        let nowMinutes = minutes(of: now, calendar: calendar)
        return pool.slots
            .filter { slot in slot.backendID.map { datesBySlot[$0]?.contains(day) == true } ?? false }
            .sorted { $0.startMinutes < $1.startMinutes }
            .map { slot in
                let taken = planned.contains { swim in
                    swim.id != editing?.id
                        // Every session of a swim over back-to-back sessions is taken.
                        && (editing?.joinID == nil || swim.joinID != editing?.joinID)
                        && swim.status == .planned
                        && (swim.slotIDs.isEmpty ? swim.slotID == slot.backendID : swim.slotIDs.contains { $0 == slot.backendID })
                        && calendar.isDate(swim.startsAt, inSameDayAs: day)
                }
                return PlanSlotChoice(
                    slot: slot,
                    isPlanned: taken,
                    hasEnded: isToday && slot.endMinutes - minuteStep <= nowMinutes
                )
            }
    }

    /// The dates a weekly repeat would get: this slot's plannable dates from `date` on, within
    /// the horizon. The backend decides in the end; this is what the sheet promises.
    static func seriesDates(
        slotID: Int, from date: Date, datesBySlot: [Int: Set<Date>], calendar: Calendar = .current
    ) -> [Date] {
        seriesDates(slotIDs: [slotID], from: date, datesBySlot: datesBySlot, calendar: calendar)
    }

    /// For a joined swim: every date at least one of its sessions runs (a week where one
    /// doesn't keeps the parts that do, decided 2026-11-29).
    static func seriesDates(
        slotIDs: [Int], from date: Date, datesBySlot: [Int: Set<Date>], calendar: Calendar = .current
    ) -> [Date] {
        let first = calendar.startOfDay(for: date)
        guard let end = calendar.date(byAdding: .day, value: horizonDays, to: first) else { return [] }
        let all = slotIDs.reduce(into: Set<Date>()) { $0.formUnion(datesBySlot[$1] ?? []) }
        return all.filter { $0 >= first && $0 < end }.sorted()
    }

    /// The repeat dates where at least one of the swim's sessions doesn't run.
    static func shortenedDates(_ dates: [Date], slotIDs: [Int], datesBySlot: [Int: Set<Date>]) -> [Date] {
        dates.filter { date in slotIDs.contains { datesBySlot[$0]?.contains(date) != true } }
    }

    // MARK: Joined sessions

    /// Whether `later` starts within `maxJoinGapMinutes` after `earlier` ends (back to back
    /// counts; overlapping sessions don't join).
    static func joins(_ earlier: FreeSwimSlot, _ later: FreeSwimSlot) -> Bool {
        let gap = later.startMinutes - earlier.endMinutes
        return gap >= 0 && gap <= maxJoinGapMinutes
    }

    /// The chosen slot followed by the sessions that join on after it on that date, while
    /// each can be picked (not planned, not ended).
    static func joinedRun(from slot: FreeSwimSlot, in choices: [PlanSlotChoice]) -> [FreeSwimSlot] {
        let ordered = choices.sorted { $0.slot.startMinutes < $1.slot.startMinutes }
        guard let index = ordered.firstIndex(where: { $0.slot == slot }) else { return [slot] }
        var run = [slot]
        for choice in ordered.dropFirst(index + 1) {
            guard let last = run.last, joins(last, choice.slot), choice.isSelectable else { break }
            run.append(choice.slot)
        }
        return run
    }

    /// End times across a run: 5-minute steps after `start` in the first session, then through
    /// each later one. Never inside a gap between sessions.
    static func endOptions(for run: [FreeSwimSlot], start: Int) -> [Int] {
        guard let first = run.first else { return [] }
        return run.dropFirst().reduce(endOptions(for: first, start: start)) { options, slot in
            options + endOptions(for: slot, start: slot.startMinutes)
        }
    }

    /// The swim split into one part per session it covers, each clipped to its slot.
    static func parts(of run: [FreeSwimSlot], start: Int, end: Int) -> [PlanPart] {
        run.compactMap { slot in
            let partStart = max(start, slot.startMinutes)
            let partEnd = min(end, slot.endMinutes)
            guard let slotID = slot.backendID, partEnd > partStart else { return nil }
            return PlanPart(slotID: slotID, startMinutes: partStart, endMinutes: partEnd)
        }
    }

    /// Minutes between the parts (the pools' set-up gaps).
    static func breakMinutes(_ parts: [PlanPart]) -> Int {
        zip(parts, parts.dropFirst()).reduce(0) { total, pair in total + pair.1.startMinutes - pair.0.endMinutes }
    }

    // MARK: Times

    /// Start times in 5-minute steps inside the slot, leaving at least 5 minutes before it
    /// ends. Today, times already past are left out.
    static func startOptions(for slot: FreeSwimSlot, notBefore: Int? = nil) -> [Int] {
        stride(from: slot.startMinutes, to: slot.endMinutes, by: minuteStep)
            .filter { $0 + minuteStep <= slot.endMinutes && $0 >= (notBefore ?? 0) }
    }

    /// End times in 5-minute steps after `start`, up to the slot's end.
    static func endOptions(for slot: FreeSwimSlot, start: Int) -> [Int] {
        var options = Array(stride(from: start + minuteStep, to: slot.endMinutes, by: minuteStep))
        if slot.endMinutes > start { options.append(slot.endMinutes) }
        return options
    }

    /// The first start time today that isn't past, rounded up to the next 5 minutes.
    static func earliestStart(on date: Date, now: Date, calendar: Calendar = .current) -> Int? {
        guard calendar.isDate(date, inSameDayAs: now) else { return nil }
        let minutes = minutes(of: now, calendar: calendar)
        return (minutes + minuteStep - 1) / minuteStep * minuteStep
    }

    static func minutes(of date: Date, calendar: Calendar = .current) -> Int {
        calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
    }

    /// `minutes` after the start of `date`'s day.
    static func time(_ minutes: Int, on date: Date, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .minute, value: minutes, to: calendar.startOfDay(for: date)) ?? date
    }

    // MARK: Calendar conflicts

    /// The swims (as time ranges) that overlap something busy in the user's calendar.
    /// Touching ends (a meeting ending as the swim starts) don't count.
    static func conflicts(swims: [DateInterval], busy: [DateInterval]) -> [DateInterval] {
        swims.filter { swim in
            busy.contains { $0.start < swim.end && swim.start < $0.end }
        }
    }
}
