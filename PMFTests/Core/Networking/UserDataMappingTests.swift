//
//  UserDataMappingTests.swift
//  PMFTests
//

import Foundation
import Testing
@testable import PMF

@MainActor
struct UserDataMappingTests {
    @Test func swimRoundTripsThroughJSON() throws {
        let start = try #require(Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: 7, minute: 15)))
        let swim = SwimSession(
            startedAt: start,
            location: .pool(id: CatalogMapping.appPoolID(4), name: "Aquacentre Test"),
            notes: "Test",
            items: [
                .exercise(SwimExercise(stroke: .butterfly, metres: 100, durationSeconds: 120, restSeconds: 30, repeatCount: 4)),
                .set(SwimSet(rounds: 3, items: [
                    .exercise(SwimExercise(stroke: .kick, metres: 50)),
                    .rest(SwimRest(seconds: 20)),
                ])),
            ],
            scheduledSwimID: WireID.uuid(503, .scheduledSwim),
            source: .appleHealth
        )

        let data = try JSONCoding.encoder.encode(UserDataMapping.sessionDTO(from: swim))
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(json["is_health_kit"] as? Bool == true)
        #expect(json["pool_length_meters"] as? Int == 25)
        #expect(json["pool_id"] as? Int == 4)
        #expect(json["scheduled_swim_id"] as? Int == 503)
        let first = try #require((json["items"] as? [[String: Any]])?.first)
        #expect(first["stroke"] as? String == "butterfly")
        #expect(first["distance_meters"] as? Int == 100)
        #expect(first["rest_after_seconds"] as? Int == 30)
        #expect(first["id"] == nil) // new to the backend: it assigns the id

        // Read back, everything but the new steps' ids is the same.
        let decoded = UserDataMapping.session(from: try JSONCoding.decoder.decode(SwimSessionDTO.self, from: data))
        #expect(decoded.startedAt == swim.startedAt)
        #expect(decoded.location == swim.location)
        #expect(decoded.scheduledSwimID == swim.scheduledSwimID)
        #expect(decoded.source == .appleHealth)
        #expect(decoded.totalMetres == swim.totalMetres)
        #expect(decoded.totalSeconds == swim.totalSeconds)
    }

    @Test func wireIDsRoundTripByKind() {
        #expect(WireID.uuid(12, .pool).uuidString == "00000000-0000-0000-0000-000000000012")
        #expect(WireID.uuid(12, .scheduledSwim).uuidString == "00000000-0000-0000-0001-000000000012")
        #expect(WireID.int(WireID.uuid(12, .swimBuddy), .swimBuddy) == 12)
        #expect(WireID.int(WireID.uuid(12, .swimBuddy), .pool) == nil)
        #expect(WireID.int(UUID(), .exercise) == nil)
    }

    @Test func otherPoolKeepsItsName() {
        let swim = SwimSession(startedAt: .now, location: .other(name: "Hotel pool"))
        let dto = UserDataMapping.sessionDTO(from: swim)
        #expect(dto.poolId == nil)
        #expect(dto.otherPoolName == "Hotel pool")
        #expect(UserDataMapping.session(from: dto).location == .other(name: "Hotel pool"))
    }

    @Test func strokesUseSnakeCaseOnTheWire() {
        #expect(UserDataMapping.wireName(of: .frontCrawl) == "front_crawl")
        #expect(UserDataMapping.stroke(from: "front_crawl") == .frontCrawl)
        #expect(UserDataMapping.stroke(from: "sidestroke") == .mixed)
        #expect(Set(UserDataMapping.strokes.values) == Set(Stroke.allCases))
    }

    @Test func goalKinds() {
        let row = GoalDTO(weekStart: "2026-11-22", type: "distance_meters", goalValue: 2000, valueAchieved: nil)
        #expect(UserDataMapping.goal(from: row) == WeeklyGoal(kind: .distance, target: 2000))
        var unknown = row
        unknown.type = "laps"
        #expect(UserDataMapping.goal(from: unknown) == nil)
        #expect(UserDataMapping.goalSaveDTO(from: WeeklyGoal(kind: .duration, target: 90)) == GoalSaveDTO(type: "time_mins", goalValue: 90))
        #expect(UserDataMapping.goalSaveDTO(from: WeeklyGoal(kind: .swims, target: 3)).type == "frequency")
    }

    @Test func plannedSwimPairsWithItsBuddy() async throws {
        let planned = try await APIMySwimsRepository(client: .fixtures(.regular)).fetchPlannedSwims()
        let paired = planned.filter { !$0.swimmingWith.isEmpty }
        #expect(paired.count == 2)
        #expect(paired.allSatisfy { $0.swimmingWith.first?.username == "test_ana" })
        #expect(paired.contains { $0.swimmingWithText == "With Test Ana and Test Ben" })
        #expect(paired.allSatisfy { WireID.int($0.id, .scheduledSwim) != nil })
        #expect(planned.contains { $0.status == .cancelled })
    }

    @Test func homeIsBuiltFromTheSharedRoutes() async throws {
        let dashboard = try await APIHomeRepository(client: .fixtures(.regular)).fetchDashboard()
        #expect(dashboard.weeklyGoal == WeeklyGoal(kind: .swims, target: 5))
        #expect(dashboard.firstName == "Test")
        #expect(dashboard.cfloHistory.count == 30)
        #expect(dashboard.swims.count == dashboard.swimAmounts.count)
        #expect(dashboard.scheduledSwims.count == 16)

        let empty = try await APIHomeRepository(client: .fixtures(.noGoal)).fetchDashboard()
        #expect(empty.weeklyGoal == nil)
        #expect(empty.swims.isEmpty)
    }
}
