//
//  Pool.swift
//  PMF
//

import Foundation

struct Pool: Identifiable, Hashable, Sendable {
    let id: UUID
    var name: String
    var address: String
    var region: Region
    var types: [PoolType]
    var slots: [FreeSwimSlot]
    /// Last successful check of the pool's page (maps to Pool.lastScrapedAt).
    var lastVerified: Date
    /// Map preview and directions. nil when the data has no location.
    var latitude: Double?
    var longitude: Double?
    /// The pool's page on montreal.ca (UML: sourceUrl).
    var sourceURL: URL?
    /// Closures and changed days (UML: ScheduleException).
    var exceptions: [ScheduleException]

    init(
        id: UUID = UUID(),
        name: String,
        address: String,
        region: Region,
        types: [PoolType],
        slots: [FreeSwimSlot],
        lastVerified: Date,
        latitude: Double? = nil,
        longitude: Double? = nil,
        sourceURL: URL? = nil,
        exceptions: [ScheduleException] = []
    ) {
        self.id = id
        self.name = name
        self.address = address
        self.region = region
        self.types = types
        self.slots = slots
        self.lastVerified = lastVerified
        self.latitude = latitude
        self.longitude = longitude
        self.sourceURL = sourceURL
        self.exceptions = exceptions
    }
}

extension Pool {
    /// A copy with a different id (the id itself is a `let`). Used to give seed pools stable ids.
    func with(id: UUID) -> Pool {
        Pool(
            id: id, name: name, address: address, region: region, types: types, slots: slots,
            lastVerified: lastVerified, latitude: latitude, longitude: longitude,
            sourceURL: sourceURL, exceptions: exceptions
        )
    }
}

/// What a pool card says about right now.
enum PoolStatus: Hashable {
    case freeSwimNow(endsAtMinutes: Int)
    case next(startsAtMinutes: Int)
    case doneForToday
    case noFreeSwimToday
}

extension Pool {
    func todaySlots(at now: Date, calendar: Calendar = .current) -> [FreeSwimSlot] {
        let weekday = calendar.component(.weekday, from: now)
        return slots
            .filter { $0.dayOfWeek == weekday }
            .sorted { $0.startMinutes < $1.startMinutes }
    }

    func status(at now: Date, calendar: Calendar = .current) -> PoolStatus {
        let today = todaySlots(at: now, calendar: calendar)
        guard !today.isEmpty else { return .noFreeSwimToday }

        let minutes = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)
        if let current = today.first(where: { $0.startMinutes <= minutes && minutes < $0.endMinutes }) {
            return .freeSwimNow(endsAtMinutes: current.endMinutes)
        }
        if let upcoming = today.first(where: { $0.startMinutes > minutes }) {
            return .next(startsAtMinutes: upcoming.startMinutes)
        }
        return .doneForToday
    }

    /// Stale-data rule: last successful check more than 5 days ago.
    func isStale(at now: Date, calendar: Calendar = .current) -> Bool {
        let days = calendar.dateComponents([.day], from: lastVerified, to: now).day ?? 0
        return days > 5
    }
}
