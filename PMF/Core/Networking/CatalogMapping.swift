//
//  CatalogMapping.swift
//  PMF
//
//  Turns the catalog contract's `PoolDTO` / `PoolDetailDTO` into the app's `Pool`
//  (CLAUDE.md section 8, "Frontend mapping notes"). Shared by Swim Times, pool detail, Plan a
//  swim and the Log a swim pool picker.
//
//  The backend sends dated days (GET /pools?days=7). The app's `Pool` still keeps weekly
//  slots plus dated exceptions, so each day's sessions become that weekday's slots (the 7
//  days from today hold each weekday once) and every session state other than "on" becomes
//  an exception on its date. Nothing here works out periods, cancellations or closures: it
//  only copies what the backend decided.
//

import Foundation

enum CatalogMapping {
    /// Pools with these `access` values are shown: free pools only (CLAUDE.md section 1).
    /// "unknown" is not "free" (contract section 4, 2.12: the app filters).
    static let shownAccess: Set<String> = ["free"]
    /// Reason shown on a cancelled session when the City gave none.
    static let cancelledReason = "The City marked this session cancelled"
    /// Reason shown on a session in a closed pool when the City gave none.
    static let poolClosedReason = "The pool is closed"

    // MARK: Ids

    /// The app's `Pool.id` for a backend pool id (12 → 00000000-0000-0000-0000-000000000012).
    static func appPoolID(_ id: Int) -> UUID {
        WireID.uuid(id, .pool)
    }

    /// The backend pool id behind an app `Pool.id`; nil for an id that didn't come from the backend.
    static func backendPoolID(_ id: UUID) -> Int? {
        WireID.int(id, .pool)
    }

    // MARK: Pools

    /// Shown pools only (see `shownAccess`), in the backend's order.
    static func pools(from dtos: [PoolDTO], now: Date = .now, calendar: Calendar) -> [Pool] {
        dtos.compactMap { pool(from: $0, now: now, calendar: calendar) }
    }

    /// One pool from GET /pools/{id}: its days, plus the changes announced after them.
    static func pool(from detail: PoolDetailDTO, calendar: Calendar) -> Pool? {
        guard var pool = pool(from: detail.pool, calendar: calendar) else { return nil }
        pool.exceptions += upcoming(detail.upcoming, poolID: detail.pool.id, calendar: calendar)
        return pool
    }

    /// nil when the pool isn't shown (not free).
    static func pool(from dto: PoolDTO, now: Date = .now, calendar: Calendar) -> Pool? {
        guard shownAccess.contains(dto.access) else { return nil }
        var slots: [FreeSwimSlot] = []
        var exceptions: [ScheduleException] = []
        let today = calendar.startOfDay(for: now)
        for day in dto.days {
            guard let date = WireFormat.day(day.date, calendar: calendar),
                  let weekday = WireFormat.dayOfWeek(day.weekday),
                  // A saved copy from an earlier day (offline) still holds days that have passed;
                  // their slots would otherwise come back as next week's.
                  date >= today
            else { continue }
            if day.closed {
                exceptions.append(ScheduleException(
                    id: stableID(kind: 1, poolID: dto.id, number: dayNumber(date, calendar: calendar)),
                    date: date, kind: .closed, reason: day.notice
                ))
                continue
            }
            if let notice = day.notice, !notice.isEmpty {
                exceptions.append(ScheduleException(
                    id: stableID(kind: 2, poolID: dto.id, number: dayNumber(date, calendar: calendar)),
                    date: date, kind: .notice, reason: notice
                ))
            }
            for session in withoutDuplicates(day.sessions) {
                guard let slot = slot(from: session, weekday: weekday) else { continue }
                if !slots.contains(where: { $0.backendID == slot.backendID && $0.dayOfWeek == slot.dayOfWeek }) {
                    slots.append(slot)
                }
                if let exception = exception(for: session, slot: slot, on: date, poolID: dto.id, calendar: calendar) {
                    exceptions.append(exception)
                }
            }
        }
        if let closure = dto.closure, !exceptions.contains(where: { $0.kind == .closed && $0.isAllDay }) {
            // The City's pool-wide notice has no dates; the days say whether it is closed.
            exceptions.append(ScheduleException(
                id: stableID(kind: 3, poolID: dto.id, number: dayNumber(today, calendar: calendar)),
                date: today, kind: .notice, reason: closure.notice
            ))
        }
        return Pool(
            id: appPoolID(dto.id),
            name: dto.name,
            address: dto.streetAddress,
            // TODO: (Brett) Short display names for long borough names (CLAUDE.md section 9);
            // the backend sends the City's official name and never shortens it.
            region: Region(name: dto.region.name),
            types: types(from: dto.poolType),
            slots: slots,
            lastVerified: dto.lastVerifiedAt,
            latitude: dto.latitude,
            longitude: dto.longitude,
            sourceURL: URL(string: dto.sourceUrl),
            exceptions: exceptions
        )
    }

    // MARK: Duplicate sessions (temporary, 2026-12-05)

    /// The day's sessions with duplicates removed. TEMPORARY: some pools come from the backend
    /// with the same swim time twice under different slot ids; the backend team will fix the
    /// source after the demo, then this can go.
    ///
    /// Duplicates are sessions on the same day with the same start time, end time and audience
    /// (decided 2026-12-05; the same times for a different audience are two real sessions).
    /// One of each group is kept, where the first of the group was: a cancelled one if any
    /// (`cancelled` or `pool_closed`, so a City cancellation is never hidden), then one with lane
    /// information, then the lowest slot id, so the same one wins on every load.
    static func withoutDuplicates(_ sessions: [SessionDTO]) -> [SessionDTO] {
        var kept: [SessionDTO] = []
        var positions: [DuplicateKey: Int] = [:]
        for session in sessions {
            let key = DuplicateKey(session)
            if let index = positions[key] {
                if precedes(session, kept[index]) { kept[index] = session }
            } else {
                positions[key] = kept.count
                kept.append(session)
            }
        }
        return kept
    }

    /// Same start, end and audience. Times compare as minutes, so "17:00" and "17:00:00" match.
    private struct DuplicateKey: Hashable {
        let start: String
        let end: String
        let audience: String

        init(_ session: SessionDTO) {
            start = WireFormat.minutes(fromTime: session.startTime).map(String.init) ?? session.startTime
            end = WireFormat.minutes(fromTime: session.endTime).map(String.init) ?? session.endTime
            audience = session.audience
        }
    }

    /// True when `candidate` should be shown instead of `current`.
    private static func precedes(_ candidate: SessionDTO, _ current: SessionDTO) -> Bool {
        let rank = { (session: SessionDTO) -> (Int, Int, Int) in
            let cancelled = ["cancelled", "pool_closed"].contains(session.state) ? 0 : 1
            let lanes = ["yes", "no"].contains(session.lanes) ? 0 : 1
            return (cancelled, lanes, session.slotId)
        }
        return rank(candidate) < rank(current)
    }

    /// A session as the app's weekly slot (`dayOfWeek` from the day it falls on).
    static func slot(from session: SessionDTO, weekday: Int) -> FreeSwimSlot? {
        guard let start = WireFormat.minutes(fromTime: session.startTime),
              let end = WireFormat.minutes(fromTime: session.endTime),
              end > start
        else { return nil }
        return FreeSwimSlot(
            dayOfWeek: weekday, startMinutes: start, endMinutes: end,
            audience: swimmerType(session.audience), backendID: session.slotId,
            lanes: lanes(session.lanes)
        )
    }

    /// The weekly rule of a period's slot (pool detail's periods).
    static func slot(from dto: SwimSlotDTO) -> FreeSwimSlot? {
        guard let day = WireFormat.dayOfWeek(dto.weekday),
              let start = WireFormat.minutes(fromTime: dto.startTime),
              let end = WireFormat.minutes(fromTime: dto.endTime),
              end > start
        else { return nil }
        return FreeSwimSlot(
            dayOfWeek: day, startMinutes: start, endMinutes: end,
            audience: swimmerType(dto.audience), backendID: dto.id, lanes: lanes(dto.lanes)
        )
    }

    /// The app's swimmer type for a contract audience. "children" and "other" have no app
    /// type, so they map to nil (counted as all ages by the filter).
    static func swimmerType(_ audience: String) -> SwimmerType? {
        switch audience {
        case "everyone": .allAges
        case "adults": .adultsOnly
        case "families": .family
        case "seniors": .seniors
        default: nil
        }
    }

    /// "yes" → true, "no" → false, "unknown" (or anything else) → nil.
    static func lanes(_ value: String) -> Bool? {
        switch value {
        case "yes": true
        case "no": false
        default: nil
        }
    }

    static func types(from poolType: PoolTypeDTO) -> [PoolType] {
        switch poolType.code {
        case "PISI": [.indoor]
        case "PIEX": [.outdoor]
        default: []
        }
    }

    // MARK: Session states (the app's `ScheduleException`)

    /// What a session's state means for the app: cancelled or in a closed pool is a closed
    /// time range on that date (pool detail shows it as Cancelled); changed times are a
    /// "modified" range with the new times; a partial closure or a notice on a running
    /// session is a notice. "on" with no notice is nothing.
    private static func exception(
        for session: SessionDTO, slot: FreeSwimSlot, on date: Date, poolID: Int, calendar: Calendar
    ) -> ScheduleException? {
        let id = stableID(kind: 4, poolID: poolID, number: dayNumber(date, calendar: calendar) * 100 + session.slotId % 100)
        switch session.state {
        case "cancelled":
            return ScheduleException(id: id, date: date, startMinutes: slot.startMinutes, endMinutes: slot.endMinutes,
                                     kind: .closed, reason: session.notice ?? cancelledReason)
        case "pool_closed":
            return ScheduleException(id: id, date: date, startMinutes: slot.startMinutes, endMinutes: slot.endMinutes,
                                     kind: .closed, reason: session.notice ?? poolClosedReason)
        case "changed":
            return ScheduleException(id: id, date: date, startMinutes: slot.startMinutes, endMinutes: slot.endMinutes,
                                     kind: .modified, reason: session.notice)
        default:
            guard let notice = session.notice, !notice.isEmpty else { return nil }
            return ScheduleException(id: id, date: date, startMinutes: slot.startMinutes, endMinutes: slot.endMinutes,
                                     kind: .notice, reason: notice)
        }
    }

    /// Announced changes after the week (pool detail's "Coming up").
    private static func upcoming(_ items: [UpcomingDTO], poolID: Int, calendar: Calendar) -> [ScheduleException] {
        items.compactMap { item -> ScheduleException? in
            guard let date = WireFormat.day(item.date, calendar: calendar) else { return nil }
            return ScheduleException(
                id: stableID(kind: 5, poolID: poolID, number: dayNumber(date, calendar: calendar)),
                date: date,
                kind: item.state == "pool_closed" ? .closed : .notice,
                reason: item.notice
            )
        }
    }

    /// The same exception gets the same id on every load.
    private static func stableID(kind: Int, poolID: Int, number: Int) -> UUID {
        let text = String(
            format: "00000000-%04ld-%04ld-0000-%012ld",
            kind % 10_000, poolID % 10_000, number % 1_000_000_000_000
        )
        return UUID(uuidString: text) ?? UUID()
    }

    /// 2026-11-23 → 20261123.
    private static func dayNumber(_ day: Date, calendar: Calendar) -> Int {
        Int(WireFormat.dayString(day, calendar: calendar).replacingOccurrences(of: "-", with: "")) ?? 0
    }
}
