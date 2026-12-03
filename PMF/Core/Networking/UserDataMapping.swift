//
//  UserDataMapping.swift
//  PMF
//
//  Turns the user-data DTOs (Endpoint+UserData.swift) into the app's models and back.
//  User-owned rows have UUIDs on both sides; only catalog ids (pools, slots) are integers.
//

import Foundation

enum UserDataMapping {
    // MARK: Profile

    static func profile(from dto: ProfileDTO) -> Profile {
        Profile(
            id: dto.id,
            username: dto.username,
            email: dto.email ?? "",
            displayName: dto.displayName,
            timezone: dto.timezone
        )
    }

    // MARK: Goal

    /// Backend goal types → the app's kinds ("no_goal" has none: it means no goal).
    static let goalTypes: [String: WeeklyGoal.Kind] = [
        "frequency": .swims, "distance_meters": .distance, "time_mins": .duration,
    ]

    /// nil for "no_goal", a type the app doesn't know, or a missing value.
    static func goal(from dto: GoalDTO) -> WeeklyGoal? {
        guard let kind = goalTypes[dto.type], let value = dto.goalValue else { return nil }
        return WeeklyGoal(kind: kind, target: value)
    }

    /// A new goal row (each save inserts one; the app makes its id).
    static func goalSaveDTO(from goal: WeeklyGoal?, id: UUID = UUID()) -> GoalSaveDTO {
        guard let goal else { return GoalSaveDTO(id: id, type: "no_goal", goalValue: nil) }
        let type = goalTypes.first { $0.value == goal.kind }?.key ?? "frequency"
        return GoalSaveDTO(id: id, type: type, goalValue: goal.target)
    }

    // MARK: Planned swims

    static func scheduledSwim(from dto: ScheduledSwimDTO) -> ScheduledSwim {
        let slotIDs = dto.parts.sorted { $0.position < $1.position }.map(\.slotId)
        return ScheduledSwim(
            id: dto.id,
            poolID: CatalogMapping.appPoolID(dto.poolId),
            poolName: dto.poolName,
            startsAt: dto.startsAt,
            endsAt: dto.endsAt,
            status: .planned,
            swimmingWith: dto.swimmingWith.map { person in
                // The connection's id when they're the user's buddy. "since" isn't sent: it
                // isn't shown for a swim.
                SwimBuddy(
                    id: person.swimBuddyId ?? UUID(),
                    username: person.username,
                    displayName: person.displayName,
                    status: .accepted,
                    since: dto.startsAt
                )
            },
            slotID: slotIDs.first,
            slotIDs: slotIDs,
            seriesID: dto.seriesId,
            scheduleStatus: scheduleStatus(from: dto.scheduleStatus),
            calendarState: ScheduledSwim.CalendarState(rawValue: dto.calendarState) ?? .none
        )
    }

    /// nil for a state the app doesn't know.
    static func scheduleStatus(from dto: ScheduleStatusDTO) -> ScheduledSwim.ScheduleStatus? {
        ScheduledSwim.ScheduleStatus.State(rawValue: dto.state).map {
            ScheduledSwim.ScheduleStatus(state: $0, message: dto.message, checkedAt: dto.checkedAt)
        }
    }

    // MARK: Logged swims

    static func session(from dto: SwimSessionDTO) -> SwimSession {
        let location: SwimLocation? = if let poolID = dto.poolId {
            .pool(id: CatalogMapping.appPoolID(poolID), name: dto.poolName ?? "Pool")
        } else if let name = dto.otherPoolName {
            .other(name: name)
        } else {
            nil
        }
        return SwimSession(
            id: dto.id,
            startedAt: dto.startedAt,
            location: location,
            poolLengthMetres: dto.poolLengthMeters,
            notes: dto.notes,
            items: dto.workout.items.compactMap { workoutItem(from: $0) },
            scheduledSwimID: dto.scheduledSwimId,
            source: dto.isHealthKit ? .appleHealth : .manual,
            // Health's distance and time stay the backend's totals, whatever the workout says.
            recorded: dto.isHealthKit
                ? RecordedTotals(metres: dto.totalMeters, seconds: dto.totalSeconds)
                : nil
        )
    }

    /// The body of PUT /me/swims/{id}. "Other pool" with no name is sent as no pool (the
    /// backend doesn't keep that case). A pool whose id didn't come from the backend is sent
    /// as an other pool with its name.
    static func saveDTO(from session: SwimSession) -> SwimSaveDTO {
        var poolID: Int?
        var otherPoolName: String?
        switch session.location {
        case .pool(let id, let name):
            poolID = CatalogMapping.backendPoolID(id)
            if poolID == nil { otherPoolName = name }
        case .other(let name):
            let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            otherPoolName = trimmed.isEmpty ? nil : trimmed
        case nil:
            break
        }
        return SwimSaveDTO(
            startedAt: session.startedAt,
            poolId: poolID,
            otherPoolName: otherPoolName,
            poolLengthMeters: session.poolLengthMetres,
            notes: session.notes,
            scheduledSwimId: session.scheduledSwimID,
            workout: WorkoutDTO(items: session.items.map { itemDTO(from: $0) })
        )
    }

    // MARK: Workout

    /// Backend stroke names (snake_case) → the app's strokes.
    static let strokes: [String: Stroke] = [
        "front_crawl": .frontCrawl, "backstroke": .backstroke, "breaststroke": .breaststroke,
        "butterfly": .butterfly, "kick": .kick, "pull": .pull, "drill": .drill, "mixed": .mixed,
    ]

    /// Unknown or missing strokes read as Mixed (the default stroke).
    static func stroke(from text: String?) -> Stroke {
        text.flatMap { strokes[$0] } ?? .mixed
    }

    static func wireName(of stroke: Stroke) -> String {
        strokes.first { $0.value == stroke }?.key ?? "mixed"
    }

    /// nil for a step the app has no model for (a top-level rest, or a type it doesn't know).
    static func workoutItem(from dto: WorkoutItemDTO) -> WorkoutItem? {
        switch dto.type {
        case "exercise":
            return .exercise(exercise(from: dto))
        case "set":
            return .set(SwimSet(
                id: dto.id,
                rounds: dto.rounds ?? 1,
                items: (dto.items ?? []).compactMap { setItem(from: $0) }
            ))
        default:
            return nil
        }
    }

    static func setItem(from dto: WorkoutItemDTO) -> SwimSetItem? {
        switch dto.type {
        case "exercise": .exercise(exercise(from: dto))
        case "rest": .rest(SwimRest(id: dto.id, seconds: dto.seconds ?? 0))
        default: nil
        }
    }

    static func exercise(from dto: WorkoutItemDTO) -> SwimExercise {
        SwimExercise(
            id: dto.id,
            stroke: stroke(from: dto.stroke),
            metres: dto.distanceMeters,
            durationSeconds: dto.durationSeconds,
            restSeconds: dto.restAfterSeconds,
            repeatCount: dto.repeatCount ?? 1
        )
    }

    static func itemDTO(from item: WorkoutItem) -> WorkoutItemDTO {
        switch item {
        case .exercise(let exercise):
            return exerciseDTO(from: exercise, inSet: false)
        case .set(let set):
            return WorkoutItemDTO(
                type: "set",
                id: set.id,
                rounds: set.rounds,
                items: set.items.map { setItem -> WorkoutItemDTO in
                    switch setItem {
                    case .exercise(let exercise): exerciseDTO(from: exercise, inSet: true)
                    case .rest(let rest): WorkoutItemDTO(type: "rest", id: rest.id, seconds: rest.seconds)
                    }
                }
            )
        }
    }

    /// An exercise inside a set has no rest of its own (the backend refuses the key there).
    /// Zero values are left out: the backend's limits start at 1.
    static func exerciseDTO(from exercise: SwimExercise, inSet: Bool) -> WorkoutItemDTO {
        WorkoutItemDTO(
            type: "exercise",
            id: exercise.id,
            stroke: wireName(of: exercise.stroke),
            distanceMeters: positive(exercise.metres),
            durationSeconds: positive(exercise.durationSeconds),
            repeatCount: exercise.repeatCount,
            restAfterSeconds: inSet ? nil : positive(exercise.restSeconds)
        )
    }

    private static func positive(_ value: Int?) -> Int? {
        guard let value, value > 0 else { return nil }
        return value
    }
}
