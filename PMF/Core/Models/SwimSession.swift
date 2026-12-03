//
//  SwimSession.swift
//  PMF
//
//  The app's manual swim log (F5 / F6). The backend has no manual swim entity yet
//  (CLAUDE.md section 8, item 4); the UML's SwimmingSession is HealthKit-only (Phase 2).
//  Distances are always metres and durations are seconds.
//
//  A logged workout is an ordered list of exercises and sets. A set repeats its own ordered
//  exercises and rests a number of times.
//

import Foundation

/// What was swum in one exercise (decided 2026-11-21). Mixed is the default.
enum Stroke: String, CaseIterable, Identifiable, Hashable, Sendable {
    case frontCrawl
    case backstroke
    case breaststroke
    case butterfly
    case kick
    case pull
    case drill
    case mixed

    var id: String { rawValue }

    var title: String {
        switch self {
        case .frontCrawl:   "Front crawl"
        case .backstroke:   "Backstroke"
        case .breaststroke: "Breaststroke"
        case .butterfly:    "Butterfly"
        case .kick:         "Kick"
        case .pull:         "Pull"
        case .drill:        "Drill"
        case .mixed:        "Mixed"
        }
    }
}

/// One exercise (F6). A distance or a duration is required. It can repeat on its own
/// (`repeatCount`); its rest (`restSeconds`, the rest after it) is repeated with each repeat.
/// Inside a set there is no rest on the exercise: rests are their own set items.
struct SwimExercise: Identifiable, Hashable, Sendable {
    static let repeatRange = 1...50

    let id: UUID
    var stroke: Stroke
    var metres: Int?
    var durationSeconds: Int?
    var restSeconds: Int?
    var repeatCount: Int

    init(
        id: UUID = UUID(),
        stroke: Stroke = .mixed,
        metres: Int? = nil,
        durationSeconds: Int? = nil,
        restSeconds: Int? = nil,
        repeatCount: Int = 1
    ) {
        self.id = id
        self.stroke = stroke
        self.metres = metres
        self.durationSeconds = durationSeconds
        self.restSeconds = restSeconds
        self.repeatCount = repeatCount
    }

    /// A distance or a duration is required.
    var isValid: Bool {
        (metres ?? 0) > 0 || (durationSeconds ?? 0) > 0
    }
}

/// A timed rest inside a set.
struct SwimRest: Identifiable, Hashable, Sendable {
    let id: UUID
    var seconds: Int

    init(id: UUID = UUID(), seconds: Int) {
        self.id = id
        self.seconds = seconds
    }
}

/// An exercise or a rest inside a set.
enum SwimSetItem: Identifiable, Hashable, Sendable {
    case exercise(SwimExercise)
    case rest(SwimRest)

    var id: UUID {
        switch self {
        case .exercise(let exercise): exercise.id
        case .rest(let rest): rest.id
        }
    }
}

/// Exercises and rests repeated together, in order, for a number of rounds.
struct SwimSet: Identifiable, Hashable, Sendable {
    static let roundsRange = 1...50

    let id: UUID
    var rounds: Int
    var items: [SwimSetItem]

    init(id: UUID = UUID(), rounds: Int = 1, items: [SwimSetItem] = []) {
        self.id = id
        self.rounds = rounds
        self.items = items
    }

    var exercises: [SwimExercise] {
        items.compactMap { item in
            if case .exercise(let exercise) = item { return exercise }
            return nil
        }
    }

    /// At least one exercise, and each has a distance or a duration.
    var isValid: Bool {
        !exercises.isEmpty && exercises.allSatisfy(\.isValid)
    }
}

/// One entry in a logged workout: an exercise or a set.
enum WorkoutItem: Identifiable, Hashable, Sendable {
    case exercise(SwimExercise)
    case set(SwimSet)

    var id: UUID {
        switch self {
        case .exercise(let exercise): exercise.id
        case .set(let set): set.id
        }
    }

    var isValid: Bool {
        switch self {
        case .exercise(let exercise): exercise.isValid
        case .set(let set): set.isValid
        }
    }
}

/// Where a logged swim happened: a pool from the catalog, or another pool with an optional name.
enum SwimLocation: Hashable, Sendable {
    case pool(id: UUID, name: String)
    case other(name: String?)

    var poolID: UUID? {
        if case .pool(let id, _) = self { return id }
        return nil
    }

    /// "Piscine ...", the typed name, or "Other pool".
    var displayName: String {
        switch self {
        case .pool(_, let name):
            return name
        case .other(let name):
            let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return trimmed.isEmpty ? "Other pool" : trimmed
        }
    }
}

/// Where a logged swim came from. On an Apple Health swim (Phase 2) the values read from
/// Health are locked, so leaderboards stay fair (decided 2026-11-25).
enum SwimSource: String, Hashable, Sendable {
    case manual
    case appleHealth

    /// The date, start, end and distance can't be changed; the pool, workout, strokes, notes
    /// and planned-swim link can.
    var locksRecordedValues: Bool { self == .appleHealth }
}

/// Apple Health's distance and time for an Apple Health swim: the backend's locked totals,
/// whatever the workout the swimmer adds up to.
struct RecordedTotals: Hashable, Sendable {
    var metres: Int
    var seconds: Int
}

/// One logged swim.
struct SwimSession: Identifiable, Hashable, Sendable {
    static let defaultPoolLength = 25

    let id: UUID
    /// Date and start time.
    var startedAt: Date
    /// nil when no pool was picked.
    var location: SwimLocation?
    var poolLengthMetres: Int
    var notes: String?
    /// The workout, in the order it was swum.
    var items: [WorkoutItem]
    /// The planned swim this log completes, if one was picked.
    var scheduledSwimID: UUID?
    /// Typed by the swimmer (default) or imported from Apple Health (Phase 2).
    var source: SwimSource
    /// Apple Health swims only: Health's distance and time, which the totals use.
    var recorded: RecordedTotals?

    init(
        id: UUID = UUID(),
        startedAt: Date,
        location: SwimLocation? = nil,
        poolLengthMetres: Int = SwimSession.defaultPoolLength,
        notes: String? = nil,
        items: [WorkoutItem] = [],
        scheduledSwimID: UUID? = nil,
        source: SwimSource = .manual,
        recorded: RecordedTotals? = nil
    ) {
        self.id = id
        self.startedAt = startedAt
        self.location = location
        self.poolLengthMetres = poolLengthMetres
        self.notes = notes
        self.items = items
        self.scheduledSwimID = scheduledSwimID
        self.source = source
        self.recorded = recorded
    }
}

// MARK: - Repeats and totals

extension SwimSession {
    /// One step of the swim as it happened, with repeats expanded.
    enum Segment: Hashable, Sendable {
        case swim(SwimExercise)
        case rest(seconds: Int)
    }

    /// The swim step by step. A single exercise repeated N times is followed by its rest after
    /// each repeat. A set plays its items in order, round after round; exercises in a set have
    /// no rest of their own.
    var segments: [Segment] {
        items.flatMap { item -> [Segment] in
            switch item {
            case .exercise(let exercise):
                let repeatSegments: [Segment] = [.swim(exercise)]
                    + ((exercise.restSeconds ?? 0) > 0 ? [.rest(seconds: exercise.restSeconds ?? 0)] : [])
                return (0..<max(1, exercise.repeatCount)).flatMap { _ in repeatSegments }
            case .set(let set):
                let round: [Segment] = set.items.flatMap { setItem -> [Segment] in
                    switch setItem {
                    case .exercise(let exercise):
                        return Array(repeating: .swim(exercise), count: max(1, exercise.repeatCount))
                    case .rest(let rest):
                        return rest.seconds > 0 ? [.rest(seconds: rest.seconds)] : []
                    }
                }
                return (0..<max(1, set.rounds)).flatMap { _ in round }
            }
        }
    }

    /// Every exercise as it was swum, in order.
    var swumExercises: [SwimExercise] {
        segments.compactMap { segment in
            if case .swim(let exercise) = segment { return exercise }
            return nil
        }
    }

    /// Every exercise in the workout, once each (sets not expanded).
    var allExercises: [SwimExercise] {
        items.flatMap { item -> [SwimExercise] in
            switch item {
            case .exercise(let exercise): [exercise]
            case .set(let set): set.exercises
            }
        }
    }

    /// Apple Health's distance on an Apple Health swim, otherwise the workout's.
    var totalMetres: Int {
        recorded?.metres ?? workoutMetres
    }

    /// What the workout adds up to.
    var workoutMetres: Int {
        swumExercises.reduce(0) { $0 + ($1.metres ?? 0) }
    }

    /// True when the swimmer gave at least one exercise a duration.
    var hasExerciseDurations: Bool {
        allExercises.contains { ($0.durationSeconds ?? 0) > 0 }
    }

    var swimmingSeconds: Int {
        swumExercises.reduce(0) { $0 + ($1.durationSeconds ?? 0) }
    }

    /// Rest counts toward time, except a rest with nothing after it (the end of the swim).
    var countedRestSeconds: Int {
        var steps = segments
        if case .rest = steps.last { steps.removeLast() }
        return steps.reduce(0) { sum, segment in
            if case .rest(let seconds) = segment { return sum + seconds }
            return sum
        }
    }

    /// Apple Health's time on an Apple Health swim. Otherwise exercise durations plus counted
    /// rest, 0 when no exercise has a duration (rest alone doesn't make a swim time).
    var totalSeconds: Int {
        recorded?.seconds ?? (hasExerciseDurations ? swimmingSeconds + countedRestSeconds : 0)
    }

    /// Whole minutes, rounded, for weekly totals and Time goals.
    var totalMinutes: Int {
        Int((Double(totalSeconds) / 60).rounded())
    }

    /// At least one item, every exercise has a distance or a duration, and every set has an
    /// exercise. An Apple Health swim already has Health's distance and time, so its workout
    /// may stay empty.
    var isValid: Bool {
        if items.isEmpty { return recorded != nil }
        return items.allSatisfy(\.isValid)
    }

    /// An imported Apple Health swim the swimmer hasn't added anything to yet: no pool, no
    /// workout, no notes. My Swims shows "Add details" on it.
    var needsDetails: Bool {
        source == .appleHealth && location == nil && items.isEmpty && (notes ?? "").isEmpty
    }
}

// MARK: - Overlap (decided 2026-12-03)

extension SwimSession {
    /// When the swim ends: its start plus its total time. A swim with no time counts as its
    /// start minute.
    var endedAt: Date {
        startedAt.addingTimeInterval(TimeInterval(max(totalSeconds, 60)))
    }

    /// Two logs overlap when their times intersect (start to `endedAt`). The app never keeps
    /// two overlapping logs.
    func overlaps(_ other: SwimSession) -> Bool {
        overlaps(start: other.startedAt, end: other.endedAt)
    }

    func overlaps(start: Date, end: Date) -> Bool {
        startedAt < max(end, start.addingTimeInterval(60)) && start < endedAt
    }

    /// How long the swim and the range share, in seconds (0 when they don't overlap).
    func overlapSeconds(start: Date, end: Date) -> TimeInterval {
        max(0, min(endedAt, end).timeIntervalSince(max(startedAt, start)))
    }
}
