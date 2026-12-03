//
//  HealthImportViewModel.swift
//  PMF
//
//  Drives Connect Apple Health (L1). Connecting asks for Health access, saves how far back
//  to read (the last 90 days, or only new swims), runs the first sync, and offers the
//  leaderboard opt-in once (claude/pmf-healthkit-decisions.md, decision 7).
//

import Foundation

@MainActor
@Observable
final class HealthImportViewModel {
    enum State: Equatable {
        /// This device has no Apple Health.
        case unavailable
        case notConnected
        case connecting
        case connected
        case failed(String)
    }

    /// How far back the first import reads.
    enum ImportStart: Equatable {
        case last90Days
        case onlyNew
    }

    static let importDays = 90

    private(set) var state: State
    private(set) var isSyncing = false
    /// Set when the last sync failed after connecting; the next one retries.
    private(set) var syncError: String?
    /// True once, right after the first connect: the leaderboard opt-in sheet shows.
    var offersLeaderboards = false

    private let service: any HealthKitService
    private let repository: any HealthSyncRepository
    private let store: HealthSyncStore?

    /// `store` is nil without a signed-in account (Apple Health is for accounts only).
    init(service: any HealthKitService, repository: any HealthSyncRepository, store: HealthSyncStore?) {
        self.service = service
        self.repository = repository
        self.store = store
        if !service.isAvailable {
            state = .unavailable
        } else {
            state = store?.isConnected == true ? .connected : .notConnected
        }
    }

    /// Connects and runs the first sync. Returns what it did, or nil when it failed.
    func connect(_ start: ImportStart, now: Date = .now) async -> HealthSync.Result? {
        guard let store, state == .notConnected || isFailed else { return nil }
        state = .connecting
        do {
            try await service.requestReadAccess()
        } catch let failure as HealthKitFailure {
            state = failure == .unavailable ? .unavailable : .failed(Self.message(for: failure))
            return nil
        } catch {
            state = .failed(Self.message(for: .authorizationFailed))
            return nil
        }
        let days = TimeInterval(Self.importDays) * 24 * 60 * 60
        store.readsFrom = start == .last90Days ? now.addingTimeInterval(-days) : now
        store.anchor = nil
        state = .connected
        if !store.hasOfferedLeaderboards {
            store.hasOfferedLeaderboards = true
            offersLeaderboards = true
        }
        return await sync()
    }

    /// Reads and saves the workouts added since the last sync. Nil when it failed.
    func sync() async -> HealthSync.Result? {
        guard let store, state == .connected, !isSyncing else { return nil }
        isSyncing = true
        defer { isSyncing = false }
        do {
            let result = try await HealthSync(service: service, repository: repository, store: store).run()
            syncError = nil
            return result
        } catch {
            syncError = "Couldn't add your swims from Apple Health. They'll be added next time."
            return nil
        }
    }

    /// Saves the leaderboard opt-in. Returns true when saved.
    func saveLeaderboards(buddies: Bool, publicBoard: Bool) async -> Bool {
        do {
            try await repository.setLeaderboards(buddies: buddies, publicBoard: publicBoard)
            return true
        } catch {
            return false
        }
    }

    /// "2 swims added from Apple Health", or nil when nothing changed.
    static func toastText(for result: HealthSync.Result) -> String? {
        switch (result.added, result.replaced) {
        case (0, 0): nil
        case (let added, 0): added == 1 ? "1 swim added from Apple Health" : "\(added) swims added from Apple Health"
        case (0, let replaced): replaced == 1 ? "1 swim updated from Apple Health" : "\(replaced) swims updated from Apple Health"
        case (let added, let replaced): "\(added + replaced) swims from Apple Health"
        }
    }

    private var isFailed: Bool {
        if case .failed = state { return true }
        return false
    }

    private static func message(for failure: HealthKitFailure) -> String {
        switch failure {
        case .unavailable: "Apple Health isn't available on this device."
        case .authorizationFailed: "Couldn't connect to Apple Health. Try again."
        case .readFailed: "Couldn't read your swims from Apple Health. Try again."
        case .notBuiltYet: "Apple Health import isn't finished yet."
        }
    }
}
