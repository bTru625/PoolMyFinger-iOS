//
//  CatalogMapping.swift
//  PMF
//
//  Turns the catalog contract's `PoolDTO` into the app's `Pool` (CLAUDE.md section 8,
//  "Frontend mapping notes"). Shared by Swim Times, pool detail and the Log a swim pool
//  picker. Where the contract carries something the app has no model for yet, the choice
//  made here is listed in docs/api-fixtures.md ("Catalog: how the app reads the contract").
//

import Foundation

enum CatalogMapping {
    /// Pools with these `access` values are shown: free pools only (CLAUDE.md section 1).
    /// "unknown" is not "free" (contract question 1 is still open).
    static let shownAccess: Set<String> = ["free"]
    /// A pool-wide closure (no end date in the contract) is shown as closed this many days ahead.
    static let closureDays = 14
    /// Longest closed date range turned into closed days.
    static let maxClosedRangeDays = 60
    /// Reason shown on a cancelled session.
    static let cancelledReason = "The City marked this session cancelled"

    // MARK: Ids

    /// The app's `Pool.id` for a backend pool id (12 → 00000000-0000-0000-0000-000000000012).
    static func appPoolID(_ id: Int) -> UUID {
        UUID(uuidString: String(format: "00000000-0000-0000-0000-%012ld", max(0, id))) ?? UUID()
    }

    /// The backend pool id behind an app `Pool.id`; nil for an id that didn't come from the backend.
    static func backendPoolID(_ id: UUID) -> Int? {
        let text = id.uuidString
        guard text.hasPrefix("00000000-0000-0000-0000-") else { return nil }
        return Int(text.suffix(12))
    }

    // MARK: Pools

    /// Shown pools only (see `shownAccess`), in the backend's order.
    static func pools(from dtos: [PoolDTO], now: Date, calendar: Calendar) -> [Pool] {
        dtos.compactMap { pool(from: $0, now: now, calendar: calendar) }
    }

    /// nil when the pool isn't shown (not free).
    static func pool(from dto: PoolDTO, now: Date, calendar: Calendar) -> Pool? {
        guard shownAccess.contains(dto.access) else { return nil }
        let today = calendar.startOfDay(for: now)
        let currentSlots = dto.periods
            .filter { isCurrent($0, today: today, calendar: calendar) }
            .flatMap(\.slots)
        let pairs: [(SwimSlotDTO, FreeSwimSlot)] = currentSlots.compactMap { slotDTO in
            slot(from: slotDTO).map { (slotDTO, $0) }
        }
        return Pool(
            id: appPoolID(dto.id),
            name: dto.name,
            address: dto.streetAddress,
            // TODO: (Brett) Short display names for long borough names (CLAUDE.md section 9);
            // the backend sends the City's official name and never shortens it.
            region: Region(name: dto.region.name),
            types: types(from: dto.poolType),
            slots: pairs.map { $0.1 },
            lastVerified: dto.lastVerifiedAt,
            latitude: dto.latitude,
            longitude: dto.longitude,
            sourceURL: URL(string: dto.sourceUrl),
            exceptions: cancellations(pairs, poolID: dto.id, calendar: calendar)
                + closedDays(dto.openingHours, poolID: dto.id, calendar: calendar)
                + closure(dto.closure, poolID: dto.id, today: today, calendar: calendar)
        )
    }

    /// A period counts when it has started and hasn't ended (the app's slots carry no dates,
    /// so a period that starts later this week isn't shown until it starts).
    static func isCurrent(_ period: SwimPeriodDTO, today: Date, calendar: Calendar) -> Bool {
        guard let from = WireFormat.day(period.validFrom, calendar: calendar), from <= today else { return false }
        guard let untilText = period.validUntil else { return true }
        guard let until = WireFormat.day(untilText, calendar: calendar) else { return false }
        return until >= today
    }

    static func slot(from dto: SwimSlotDTO) -> FreeSwimSlot? {
        guard let day = WireFormat.dayOfWeek(dto.weekday),
              let start = WireFormat.minutes(fromTime: dto.startTime),
              let end = WireFormat.minutes(fromTime: dto.endTime),
              end > start
        else { return nil }
        return FreeSwimSlot(dayOfWeek: day, startMinutes: start, endMinutes: end, audience: swimmerType(dto.audience))
    }

    /// The app's swimmer type for a contract audience. "children", "lane_swimming" and "other"
    /// have no app type yet (contract DECIDE), so they map to nil.
    static func swimmerType(_ audience: String) -> SwimmerType? {
        switch audience {
        case "everyone": .allAges
        case "adults": .adultsOnly
        case "families": .family
        case "seniors": .seniors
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

    // MARK: Closures and cancellations (the app's `ScheduleException`)

    /// A slot with a `cancelled_on` date becomes a closed time range on that date, which pool
    /// detail shows as Cancelled. A slot flagged without a date claims nothing.
    private static func cancellations(
        _ pairs: [(SwimSlotDTO, FreeSwimSlot)], poolID: Int, calendar: Calendar
    ) -> [ScheduleException] {
        pairs.compactMap { pair -> ScheduleException? in
            let (dto, slot) = pair
            guard let text = dto.cancelledOn, let date = WireFormat.day(text, calendar: calendar) else { return nil }
            return ScheduleException(
                id: stableID(kind: 1, poolID: poolID, number: dto.id),
                date: date,
                startMinutes: slot.startMinutes,
                endMinutes: slot.endMinutes,
                kind: .closed,
                reason: cancelledReason
            )
        }
    }

    /// Dated closed ranges in the opening hours (the 00:00/00:00 marker) become closed days.
    /// A weekly closed day (weekday set, no dates) is skipped: the slots already leave it empty.
    private static func closedDays(
        _ hours: [OpeningHoursDTO], poolID: Int, calendar: Calendar
    ) -> [ScheduleException] {
        hours.filter(\.isClosed).flatMap { row -> [ScheduleException] in
            guard row.weekday == nil,
                  let fromText = row.validFrom,
                  let untilText = row.validUntil ?? row.validFrom,
                  let from = WireFormat.day(fromText, calendar: calendar),
                  let until = WireFormat.day(untilText, calendar: calendar),
                  until >= from
            else { return [] }
            let span = (calendar.dateComponents([.day], from: from, to: until).day ?? 0) + 1
            return (0..<min(span, maxClosedRangeDays)).compactMap { offset -> ScheduleException? in
                guard let day = calendar.date(byAdding: .day, value: offset, to: from) else { return nil }
                return ScheduleException(
                    id: stableID(kind: 2, poolID: poolID, number: dayNumber(day, calendar: calendar)),
                    date: day,
                    kind: .closed
                )
            }
        }
    }

    /// A pool-wide closure has no dates in the contract, so it shows as closed from today for
    /// `closureDays` days, with the City's notice as the reason.
    private static func closure(
        _ closure: ClosureDTO?, poolID: Int, today: Date, calendar: Calendar
    ) -> [ScheduleException] {
        guard let closure else { return [] }
        return (0..<closureDays).compactMap { offset -> ScheduleException? in
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            return ScheduleException(
                id: stableID(kind: 3, poolID: poolID, number: dayNumber(day, calendar: calendar)),
                date: day,
                kind: .closed,
                reason: closure.notice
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
