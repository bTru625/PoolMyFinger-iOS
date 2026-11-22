//
//  LogSwimViewModel.swift
//  PMF
//

import CoreLocation
import SwiftUI

/// Log a swim (F5): the form, its choices (planned swims and pools) and saving.
@MainActor
@Observable
final class LogSwimViewModel {
    static let poolLengths = [25, 50]

    // MARK: Choices

    /// Planned swims the swimmer can pick, most recent first (`LogSwimRules`).
    private(set) var loggablePlannedSwims: [ScheduledSwim] = []
    private(set) var pools: [Pool] = []
    private(set) var usedPoolIDs: Set<UUID> = []
    /// The saved postal code's location, for "Near you" in the pool picker.
    private(set) var origin: CLLocation?
    private(set) var hasLoaded = false

    // MARK: Form

    /// The planned swim being logged; nil ("None") by default. Picking one fills in its date,
    /// start time and pool.
    var plannedSwimID: UUID? {
        didSet { applyPlannedSwim() }
    }
    var startedAt: Date
    /// nil when no pool is picked.
    var location: SwimLocation?
    var poolLengthMetres = SwimSession.defaultPoolLength
    var notes = ""
    /// The workout: exercises and sets, in order. Set from Quick Log or the Log Workout view.
    private(set) var items: [WorkoutItem] = []

    private(set) var isSaving = false
    var errorMessage: String?

    private let repository: MySwimsRepository
    private let locator: PostalCodeLocator
    private let now: () -> Date

    init(
        repository: MySwimsRepository,
        locator: PostalCodeLocator = MapKitPostalCodeLocator(),
        now: @escaping () -> Date = { .now }
    ) {
        self.repository = repository
        self.locator = locator
        self.now = now
        self.startedAt = now()
    }

    // MARK: Loading

    /// Loads planned swims, pools and the postal code's location. `postalCode` is the text saved
    /// in Preferences (empty when none).
    func load(postalCode: String, calendar: Calendar = .current) async {
        // TODO: Show an error state when loading fails once this comes from the backend.
        let sessions = (try? await repository.fetchSessions()) ?? []
        let planned = (try? await repository.fetchPlannedSwims()) ?? []
        pools = (try? await repository.fetchPools()) ?? []

        loggablePlannedSwims = LogSwimRules.loggablePlannedSwims(
            planned, sessions: sessions, now: now(), calendar: calendar
        )
        usedPoolIDs = LogSwimRules.usedPoolIDs(sessions: sessions, planned: planned)
        hasLoaded = true

        if let code = PostalCode(postalCode) {
            origin = try? await locator.location(for: code)
        } else {
            origin = nil
        }
    }

    var plannedSwim: ScheduledSwim? {
        loggablePlannedSwims.first { $0.id == plannedSwimID }
    }

    private func applyPlannedSwim() {
        guard let swim = plannedSwim else { return }
        startedAt = swim.startsAt
        location = .pool(id: swim.poolID, name: swim.poolName)
    }

    /// Latest date and time the picker allows.
    var latestStart: Date { max(now(), startedAt) }

    // MARK: Pool

    func pickPool(_ pool: Pool) {
        location = .pool(id: pool.id, name: pool.name)
    }

    func pickOtherPool() {
        if case .other = location { return }
        location = .other(name: nil)
    }

    func clearPool() {
        location = nil
    }

    var isOtherPool: Bool {
        if case .other = location { return true }
        return false
    }

    /// The optional name typed for another pool.
    var otherPoolName: String {
        get {
            if case .other(let name) = location { return name ?? "" }
            return ""
        }
        set { location = .other(name: newValue) }
    }

    func poolPickerList(query: String) -> PoolPickerList {
        PoolPickerList(pools: pools, usedPoolIDs: usedPoolIDs, origin: origin, query: query)
    }

    // MARK: Workout

    /// Quick Log: one exercise for the whole swim, only offered before anything is logged.
    var canQuickLog: Bool { items.isEmpty }

    func quickLog(_ exercise: SwimExercise) {
        items = [.exercise(exercise)]
    }

    /// The workout saved from the Log Workout view.
    func setWorkout(_ newItems: [WorkoutItem]) {
        items = newItems
    }

    // MARK: Totals and saving

    /// The swim as it would be saved.
    var draft: SwimSession {
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        var savedLocation = location
        if case .other(let name) = location {
            let trimmedName = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            savedLocation = .other(name: trimmedName.isEmpty ? nil : trimmedName)
        }
        return SwimSession(
            startedAt: startedAt,
            location: savedLocation,
            poolLengthMetres: poolLengthMetres,
            notes: trimmedNotes.isEmpty ? nil : trimmedNotes,
            items: items,
            scheduledSwimID: plannedSwim?.id
        )
    }

    var canSave: Bool { draft.isValid && !isSaving }

    /// Saves the swim. Returns true when saved.
    func save() async -> Bool {
        let session = draft
        guard session.isValid, !isSaving else { return false }
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }
        do {
            try await repository.saveSession(session)
            return true
        } catch {
            errorMessage = "Couldn't save your swim. Try again."
            return false
        }
    }
}
