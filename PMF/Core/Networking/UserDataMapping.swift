//
//  UserDataMapping.swift
//  PMF
//
//  Turns the user-data DTOs (Endpoint+UserData.swift) into the app's models and back.
//

import Foundation

enum UserDataMapping {
    // MARK: Profile

    static func profile(from dto: ProfileDTO) -> Profile {
        Profile(
            id: dto.id,
            username: dto.username,
            email: dto.email,
            displayName: dto.displayName,
            timezone: dto.timezone
        )
    }

    // MARK: Goal

    /// Backend goal types → the app's kinds.
    static let goalTypes: [String: WeeklyGoal.Kind] = [
        "frequency": .swims, "distance_meters": .distance, "time_mins": .duration,
    ]

    /// nil for a type the app doesn't know.
    static func goal(from dto: GoalDTO) -> WeeklyGoal? {
        goalTypes[dto.type].map { WeeklyGoal(kind: $0, target: dto.goalValue) }
    }

    static func goalSaveDTO(from goal: WeeklyGoal) -> GoalSaveDTO {
        let type = goalTypes.first { $0.value == goal.kind }?.key ?? "frequency"
        return GoalSaveDTO(type: type, goalValue: goal.target)
    }

    // MARK: Planned swims

    static func scheduledSwim(from dto: ScheduledSwimDTO) -> ScheduledSwim {
        ScheduledSwim(
            id: WireID.uuid(dto.id, .scheduledSwim),
            poolID: CatalogMapping.appPoolID(dto.poolId),
            poolName: dto.poolName,
            startsAt: dto.startsAt,
            endsAt: dto.endsAt,
            status: dto.status == "cancelled" ? .cancelled : .planned,
            swimmingWith: dto.swimmingWith.map { person in
                // The connection's id when they're the user's buddy. "since" isn't sent: it
                // isn't shown for a swim.
                SwimBuddy(
                    id: person.swimBuddyId.map { WireID.uuid($0, .swimBuddy) } ?? UUID(),
                    username: person.username,
                    displayName: person.displayName,
                    status: .accepted,
                    since: dto.startsAt
                )
            },
            slotID: dto.slotId,
            joinID: dto.joinId
        )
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
            items: dto.items.compactMap { workoutItem(from: $0) },
            scheduledSwimID: dto.scheduledSwimId.map { WireID.uuid($0, .scheduledSwim) },
            source: dto.isHealthKit ? .appleHealth : .manual
        )
    }

    /// "Other pool" with no name is sent as no pool (the backend doesn't keep that case).
    /// A pool or planned swim whose id didn't come from the backend is sent without it.
    static func sessionDTO(from session: SwimSession) -> SwimSessionDTO {
        var poolID: Int?
        var poolName: String?
        var otherPoolName: String?
        switch session.location {
        case .pool(let id, let name):
            poolID = CatalogMapping.backendPoolID(id)
            if poolID == nil { otherPoolName = name } else { poolName = name }
        case .other(let name):
            let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            otherPoolName = trimmed.isEmpty ? nil : trimmed
        case nil:
            break
        }
        return SwimSessionDTO(
            id: session.id,
            startedAt: session.startedAt,
            poolId: poolID,
            poolName: poolName,
            otherPoolName: otherPoolName,
            poolLengthMeters: session.poolLengthMetres,
            notes: session.notes,
            isHealthKit: session.source == .appleHealth,
            scheduledSwimId: session.scheduledSwimID.flatMap { WireID.int($0, .scheduledSwim) },
            items: session.items.map { itemDTO(from: $0) }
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

    /// nil for a step type the app doesn't know.
    static func workoutItem(from dto: WorkoutItemDTO) -> WorkoutItem? {
        switch dto.type {
        case "exercise":
            return .exercise(exercise(from: dto))
        case "set":
            return .set(SwimSet(
                id: appID(dto.id, .set),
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
        case "rest": .rest(SwimRest(id: appID(dto.id, .rest), seconds: dto.seconds ?? 0))
        default: nil
        }
    }

    static func exercise(from dto: WorkoutItemDTO) -> SwimExercise {
        SwimExercise(
            id: appID(dto.id, .exercise),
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
            return exerciseDTO(from: exercise)
        case .set(let set):
            return WorkoutItemDTO(
                type: "set",
                id: WireID.int(set.id, .set),
                rounds: set.rounds,
                items: set.items.map { setItem -> WorkoutItemDTO in
                    switch setItem {
                    case .exercise(let exercise): exerciseDTO(from: exercise)
                    case .rest(let rest):
                        WorkoutItemDTO(type: "rest", id: WireID.int(rest.id, .rest), seconds: rest.seconds)
                    }
                }
            )
        }
    }

    static func exerciseDTO(from exercise: SwimExercise) -> WorkoutItemDTO {
        WorkoutItemDTO(
            type: "exercise",
            id: WireID.int(exercise.id, .exercise),
            stroke: wireName(of: exercise.stroke),
            distanceMeters: exercise.metres,
            durationSeconds: exercise.durationSeconds,
            restAfterSeconds: exercise.restSeconds,
            repeatCount: exercise.repeatCount
        )
    }

    /// The app id for a workout step: its backend id when it has one, otherwise a new UUID.
    private static func appID(_ id: Int?, _ kind: WireID.Kind) -> UUID {
        id.map { WireID.uuid($0, kind) } ?? UUID()
    }
}
