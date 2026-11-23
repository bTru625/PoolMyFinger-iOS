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

    /// nil for a kind the app doesn't know.
    static func goal(from dto: WeeklyGoalDTO) -> WeeklyGoal? {
        let kind: WeeklyGoal.Kind
        switch dto.kind {
        case "swims": kind = .swims
        case "metres": kind = .distance
        case "minutes": kind = .duration
        default: return nil
        }
        return WeeklyGoal(kind: kind, target: dto.target)
    }

    static func goalDTO(from goal: WeeklyGoal) -> WeeklyGoalDTO {
        let kind = switch goal.kind {
        case .swims: "swims"
        case .distance: "metres"
        case .duration: "minutes"
        }
        return WeeklyGoalDTO(kind: kind, target: goal.target)
    }

    // MARK: Planned swims

    static func scheduledSwim(from dto: ScheduledSwimDTO) -> ScheduledSwim {
        ScheduledSwim(
            id: dto.id,
            poolID: CatalogMapping.appPoolID(dto.poolId),
            poolName: dto.poolName,
            startsAt: dto.startsAt,
            endsAt: dto.endsAt,
            status: dto.status == "cancelled" ? .cancelled : .planned,
            swimmingWith: dto.swimmingWith.map { buddy in
                // The summary carries no "since"; it isn't shown for a paired swim.
                SwimBuddy(
                    id: buddy.id,
                    username: buddy.username,
                    displayName: buddy.displayName,
                    status: .accepted,
                    since: dto.startsAt
                )
            }
        )
    }

    // MARK: Logged swims

    static func session(from dto: SwimSessionDTO) -> SwimSession {
        SwimSession(
            id: dto.id,
            startedAt: dto.startedAt,
            location: dto.location.flatMap { location(from: $0) },
            poolLengthMetres: dto.poolLengthMetres,
            notes: dto.notes,
            items: dto.items.compactMap { workoutItem(from: $0) },
            scheduledSwimID: dto.scheduledSwimId,
            source: dto.source == "apple_health" ? .appleHealth : .manual
        )
    }

    static func sessionDTO(from session: SwimSession) -> SwimSessionDTO {
        SwimSessionDTO(
            id: session.id,
            startedAt: session.startedAt,
            location: session.location.map { locationDTO(from: $0) },
            poolLengthMetres: session.poolLengthMetres,
            notes: session.notes,
            source: session.source == .appleHealth ? "apple_health" : "manual",
            scheduledSwimId: session.scheduledSwimID,
            items: session.items.map { itemDTO(from: $0) }
        )
    }

    static func location(from dto: SwimLocationDTO) -> SwimLocation? {
        switch dto.kind {
        case "pool":
            guard let poolID = dto.poolId else { return nil }
            return .pool(id: CatalogMapping.appPoolID(poolID), name: dto.poolName ?? "Pool")
        case "other":
            return .other(name: dto.name)
        default:
            return nil
        }
    }

    /// A pool whose id didn't come from the catalog is sent as "other" with its name.
    static func locationDTO(from location: SwimLocation) -> SwimLocationDTO {
        switch location {
        case .pool(let id, let name):
            if let poolID = CatalogMapping.backendPoolID(id) {
                return SwimLocationDTO(kind: "pool", poolId: poolID, poolName: name)
            }
            return SwimLocationDTO(kind: "other", name: name)
        case .other(let name):
            return SwimLocationDTO(kind: "other", name: name)
        }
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
            metres: dto.metres,
            durationSeconds: dto.durationSeconds,
            restSeconds: dto.restSeconds,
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
                id: set.id,
                rounds: set.rounds,
                items: set.items.map { setItem -> WorkoutItemDTO in
                    switch setItem {
                    case .exercise(let exercise): exerciseDTO(from: exercise)
                    case .rest(let rest): WorkoutItemDTO(type: "rest", id: rest.id, seconds: rest.seconds)
                    }
                }
            )
        }
    }

    static func exerciseDTO(from exercise: SwimExercise) -> WorkoutItemDTO {
        WorkoutItemDTO(
            type: "exercise",
            id: exercise.id,
            stroke: wireName(of: exercise.stroke),
            metres: exercise.metres,
            durationSeconds: exercise.durationSeconds,
            restSeconds: exercise.restSeconds,
            repeatCount: exercise.repeatCount
        )
    }
}
