//
//  PMFFixtures.swift
//  PMF
//
//  Synchronous access to the fixture pools, for `#Preview`s and tests that need a `Pool`
//  value up front. TEST DATA: fictional pools ("Piscine Test ..."). Everything else should
//  go through a repository and `APIClient.appData`.
//

import Foundation

enum PMFFixtures {
    /// The shown (free) pools from pools.json, dates shifted to `now`, mapped like the app does.
    static func pools(now: Date = .now, calendar: Calendar = .current) -> [Pool] {
        do {
            let shift = FixtureShift(referenceDay: FixtureServer.referenceDay, now: now)
            let json = try FixtureFiles.json(named: "pools", shift: shift)
            let data = try JSONSerialization.data(withJSONObject: json)
            let dtos = try JSONCoding.decoder.decode([PoolDTO].self, from: data)
            return CatalogMapping.pools(from: dtos, now: now, calendar: calendar)
        } catch {
            assertionFailure("pools.json didn't load: \(error)")
            return []
        }
    }
}
