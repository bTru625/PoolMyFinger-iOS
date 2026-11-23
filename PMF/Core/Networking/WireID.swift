//
//  WireID.swift
//  PMF
//
//  The backend uses integer ids for most rows (UUIDs only for profiles and logged swims);
//  the app's models use UUIDs. Each integer id maps to a fixed UUID with its kind in the
//  fourth group, so an id survives a round trip: 12 as a pool is
//  00000000-0000-0000-0000-000000000012, as a planned swim 00000000-0000-0000-0001-000000000012.
//  A UUID the app made itself (a new exercise, say) maps to no integer: it's new to the backend.
//

import Foundation

nonisolated enum WireID {
    enum Kind: Int, Sendable {
        case pool = 0
        case scheduledSwim = 1
        case swimBuddy = 2
        case exercise = 3
        case set = 4
        case rest = 5
    }

    static func uuid(_ id: Int, _ kind: Kind) -> UUID {
        let text = String(format: "00000000-0000-0000-%04ld-%012ld", kind.rawValue, max(0, id))
        return UUID(uuidString: text) ?? UUID()
    }

    /// The backend id behind a UUID made by `uuid(_:_:)` for this kind; nil otherwise.
    static func int(_ uuid: UUID, _ kind: Kind) -> Int? {
        let prefix = String(format: "00000000-0000-0000-%04ld-", kind.rawValue)
        let text = uuid.uuidString
        guard text.hasPrefix(prefix) else { return nil }
        return Int(text.suffix(12))
    }
}
