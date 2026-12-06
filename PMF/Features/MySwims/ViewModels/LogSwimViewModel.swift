//
//  LogSwimViewModel.swift
//  PMF
//

import CoreLocation
import SwiftUI

/// Log a swim (F5): the form, its choices (planned swims and pools) and saving. Also edits a
/// saved swim (F7), starting from its saved values. On an Apple Health swim the values read
/// from Health stay as saved (date, start, distance and time; decided 2026-11-25): `draft`
/// keeps them, and the pool, workout, notes and planned-swim link can change. A swim can't be
/// saved over another logged swim's time (decided 2026-12-03).
@MainActor
@Observable
final class LogSwimViewModel {
    static let poolLengths = [25, 50]
    static let overlapMessage = "You already logged a swim at this time."

    // MARK: Choices

    /// Planned swims the swimmer can pick, most recent first (`LogSwimRules`).
    private(set) var loggablePlannedSwims: [ScheduledSwim] = []
    private(set) var pools: [Pool] = []
    private(set) var usedPoolIDs: Set<UUID> = []
    /// The swimmer's other logged swims, for the overlap check.
    private(set) var otherSessions: [SwimSession] = []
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
    /// The swim as saved, once `save()` has worked.
    private(set) var savedSession: SwimSession?

    private let repository: MySwimsRepository
    private let locator: PostalCodeLocator
    private let now: () -> Date
    /// The saved swim being edited; nil when logging a new one.
    private let editing: SwimSession?
    /// A planned swim to pick once the list has loaded (Home's "Log this swim").
    private var preselectedPlannedSwimID: UUID?
    /// Id of a new swim, so saving again after a failure replaces it instead of adding another.
    private let newID = UUID()

    init(
        repository: MySwimsRepository,
        locator: PostalCodeLocator = MapKitPostalCodeLocator(),
        editing: SwimSession? = nil,
        preselectedPlannedSwimID: UUID? = nil,
        now: @escaping () -> Date = { .now }
    ) {
        self.preselectedPlannedSwimID = preselectedPlannedSwimID
        self.repository = repository
        self.locator = locator
        self.editing = editing
        self.now = now
        self.startedAt = editing?.startedAt ?? now()
        if let editing {
            location = editing.location
            poolLengthMetres = editing.poolLengthMetres
            notes = editing.notes ?? ""
            items = editing.items
            plannedSwimID = editing.scheduledSwimID
        }
    }

    // MARK: Editing

    var isEditing: Bool { editing != nil }

    /// Apple Health swims: the date, start, distance and time read from Health can't change,
    /// so leaderboards stay fair. Everything the swimmer adds can.
    var locksRecordedValues: Bool { editing?.source.locksRecordedValues == true }

    // MARK: Loading

    /// Loads planned swims, pools and the postal code's location. `postalCode` is the text saved
    /// in Preferences (empty when none).
    func load(postalCode: String, calendar: Calendar = .current) async {
        // TODO: Show an error state when loading fails once this comes from the backend.
        let sessions = (try? await repository.fetchSessions()) ?? []
        otherSessions = sessions.filter { $0.id != editing?.id }
        let planned = (try? await repository.fetchPlannedSwims()) ?? []
        pools = (try? await repository.fetchPools()) ?? []

        // While editing, the swim's own planned swim counts as free again, and it stays in the
        // pull-down even when it's now older than three weeks.
        var loggable = LogSwimRules.loggablePlannedSwims(
            planned, sessions: sessions.filter { $0.id != editing?.id }, now: now(), calendar: calendar
        )
        if let linkedID = editing?.scheduledSwimID,
           !loggable.contains(where: { $0.id == linkedID }),
           let linked = planned.first(where: { $0.id == linkedID }) {
            loggable.append(linked)
            loggable.sort { $0.startsAt > $1.startsAt }
        }
        loggablePlannedSwims = loggable
        // Picking it fills in its date, start time and pool (`applyPlannedSwim`).
        if let id = preselectedPlannedSwimID {
            preselectedPlannedSwimID = nil
            if loggable.contains(where: { $0.id == id }) { plannedSwimID = id }
        }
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
        // An Apple Health swim keeps Health's start; only the pool comes from the plan.
        if !locksRecordedValues { startedAt = swim.startsAt }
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
        let locked = locksRecordedValues ? editing : nil
        return SwimSession(
            id: editing?.id ?? newID,
            // Apple Health's start stays, whatever the pickers say.
            startedAt: locked?.startedAt ?? startedAt,
            location: savedLocation,
            poolLengthMetres: poolLengthMetres,
            notes: trimmedNotes.isEmpty ? nil : trimmedNotes,
            items: items,
            scheduledSwimID: plannedSwimID,
            source: editing?.source ?? .manual,
            // Health's distance and time stay the totals (the backend keeps them too).
            recorded: locked?.recorded
        )
    }

    /// Another logged swim this one would overlap; it can't be saved then.
    var overlappingSwim: SwimSession? {
        let session = draft
        return otherSessions.first { session.overlaps($0) }
    }

    var canSave: Bool { draft.isValid && !isSaving && overlappingSwim == nil }

    /// Saves the swim. Returns true when saved.
    func save() async -> Bool {
        let session = draft
        guard session.isValid, !isSaving else { return false }
        if overlappingSwim != nil {
            errorMessage = Self.overlapMessage
            return false
        }
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }
        do {
            try await repository.saveSession(session)
            savedSession = session
            return true
        } catch {
            errorMessage = "Couldn't save your swim. Try again."
            return false
        }
    }
}
