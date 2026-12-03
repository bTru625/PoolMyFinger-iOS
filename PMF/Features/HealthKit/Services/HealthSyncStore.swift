//
//  HealthSyncStore.swift
//  PMF
//
//  Apple Health sync settings, on this phone only and per account: when the account
//  connected (and from which date workouts are read), where the last read stopped, and
//  whether the leaderboard opt-in was shown.
//

import Foundation

struct HealthSyncStore {
    let userID: UUID
    var defaults: UserDefaults = .standard

    private var prefix: String { "appleHealth.\(userID.uuidString.lowercased())." }

    /// Workouts that started before this are never read: 90 days before connecting, or the
    /// moment of connecting ("Only new swims"). nil until the account connects.
    var readsFrom: Date? {
        get { defaults.object(forKey: prefix + "readsFrom") as? Date }
        nonmutating set { defaults.set(newValue, forKey: prefix + "readsFrom") }
    }

    var isConnected: Bool { readsFrom != nil }

    /// Where the last read that reached the backend stopped.
    var anchor: HealthSyncAnchor? {
        get { (defaults.data(forKey: prefix + "anchor")).map(HealthSyncAnchor.init(data:)) }
        nonmutating set { defaults.set(newValue?.data, forKey: prefix + "anchor") }
    }

    /// The leaderboard opt-in sheet is shown once, after the first connect.
    var hasOfferedLeaderboards: Bool {
        get { defaults.bool(forKey: prefix + "offeredLeaderboards") }
        nonmutating set { defaults.set(newValue, forKey: prefix + "offeredLeaderboards") }
    }
}
