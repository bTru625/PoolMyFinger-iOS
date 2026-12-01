//
//  UserDataMappingTests.swift
//  PMFTests
//

import Foundation
import Testing
@testable import PMF

@MainActor
struct UserDataMappingTests {
    @Test func swimSavesInTheContractShape() throws {
        let start = try #require(Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: 7, minute: 15)))
        let plannedID = UUID()
        let swim = SwimSession(
            startedAt: start,
            location: .pool(id: CatalogMapping.appPoolID(4), name: "Aquacentre Test"),
            notes: "Test",
            items: [
                .exercise(SwimExercise(stroke: .butterfly, metres: 100, durationSeconds: 120, restSeconds: 30, repeatCount: 4)),
                .set(SwimSet(rounds: 3, items: [
                    .exercise(SwimExercise(stroke: .kick, metres: 50, restSeconds: 10)),
                    .rest(SwimRest(seconds: 20)),
                ])),
            ],
            scheduledSwimID: plannedID
        )

        let data = try JSONCoding.encoder.encode(UserDataMapping.saveDTO(from: swim))
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(json["id"] == nil) // in the path
        #expect(json["is_health_kit"] == nil) // read only
        #expect(json["pool_length_meters"] as? Int == 25)
        #expect(json["pool_id"] as? Int == 4)
        #expect(json["scheduled_swim_id"] as? String == plannedID.uuidString)
        let workout = try #require(json["workout"] as? [String: Any])
        #expect(workout["version"] as? Int == 1)
        let items = try #require(workout["items"] as? [[String: Any]])
        let first = try #require(items.first)
        #expect(first["stroke"] as? String == "butterfly")
        #expect(first["distance_meters"] as? Int == 100)
        #expect(first["rest_after_seconds"] as? Int == 30)
        #expect(first["id"] as? String != nil) // the app makes every step's id
        // Inside a set an exercise has no rest of its own: the backend refuses the key there.
        let setItems = try #require(items.last?["items"] as? [[String: Any]])
        #expect(setItems[0]["rest_after_seconds"] == nil)
        #expect(setItems[0]["duration_seconds"] == nil)
    }

    @Test func swimReadsTheContractShape() throws {
        let json = #"""
        {"id": "9931b199-6702-5ec3-8612-a5edf7319208", "started_at": "2026-11-20T18:00:00Z",
         "pool_id": 1, "pool_name": "Piscine Test", "other_pool_name": null, "pool_length_meters": 25,
         "notes": null, "is_health_kit": true, "scheduled_swim_id": null,
         "workout": {"version": 1, "items": [
           {"type": "exercise", "id": "1c96c8b0-bc6e-5bef-86d1-48abd462912d", "stroke": "kick",
            "distance_meters": 400, "duration_seconds": null, "repeat_count": 2, "rest_after_seconds": 30}]},
         "total_meters": 800, "total_seconds": 30, "updated_at": "2026-11-20T19:00:00.123456Z"}
        """#
        let dto = try JSONCoding.decoder.decode(SwimSessionDTO.self, from: Data(json.utf8))
        let swim = UserDataMapping.session(from: dto)
        #expect(swim.source == .appleHealth)
        #expect(swim.location == .pool(id: CatalogMapping.appPoolID(1), name: "Piscine Test"))
        #expect(swim.totalMetres == 800)
        guard case .exercise(let exercise) = swim.items.first else {
            Issue.record("Expected an exercise")
            return
        }
        #expect(exercise.id == UUID(uuidString: "1c96c8b0-bc6e-5bef-86d1-48abd462912d"))
        #expect(exercise.stroke == .kick)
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
        let dto = UserDataMapping.saveDTO(from: swim)
        #expect(dto.poolId == nil)
        #expect(dto.otherPoolName == "Hotel pool")
    }

    @Test func strokesUseSnakeCaseOnTheWire() {
        #expect(UserDataMapping.wireName(of: .frontCrawl) == "front_crawl")
        #expect(UserDataMapping.stroke(from: "front_crawl") == .frontCrawl)
        #expect(UserDataMapping.stroke(from: "sidestroke") == .mixed)
        #expect(Set(UserDataMapping.strokes.values) == Set(Stroke.allCases))
    }

    @Test func goalKinds() {
        let row = GoalDTO(id: UUID(), type: "distance_meters", goalValue: 2000)
        #expect(UserDataMapping.goal(from: row) == WeeklyGoal(kind: .distance, target: 2000))
        var unknown = row
        unknown.type = "laps"
        #expect(UserDataMapping.goal(from: unknown) == nil)
        #expect(UserDataMapping.goal(from: GoalDTO(id: UUID(), type: "no_goal", goalValue: nil)) == nil)
        let id = UUID()
        #expect(UserDataMapping.goalSaveDTO(from: WeeklyGoal(kind: .duration, target: 90), id: id)
            == GoalSaveDTO(id: id, type: "time_mins", goalValue: 90))
        #expect(UserDataMapping.goalSaveDTO(from: WeeklyGoal(kind: .swims, target: 3)).type == "frequency")
        #expect(UserDataMapping.goalSaveDTO(from: nil).type == "no_goal")
    }

    @Test func plannedSwimPairsWithItsBuddy() async throws {
        let planned = try await APIMySwimsRepository(client: .fixtures(.regular)).fetchPlannedSwims()
        let paired = planned.filter { !$0.swimmingWith.isEmpty }
        #expect(paired.count == 2)
        #expect(paired.allSatisfy { $0.swimmingWith.first?.username == "test_ana" })
        #expect(paired.contains { $0.swimmingWithText == "With Test Ana and Test Ben" })
        #expect(paired.allSatisfy { $0.seriesID != nil })
        #expect(planned.allSatisfy { $0.slotIDs.count == 1 && $0.scheduleStatus?.state == .on })
    }

    @Test func homeIsBuiltFromTheSharedRoutes() async throws {
        let dashboard = try await APIHomeRepository(client: .fixtures(.regular)).fetchDashboard()
        #expect(dashboard.weeklyGoal == WeeklyGoal(kind: .swims, target: 5))
        #expect(dashboard.firstName == "Test")
        #expect(dashboard.cfloHistory.count == 30)
        #expect(dashboard.swims.count == dashboard.swimAmounts.count)
        #expect(dashboard.scheduledSwims.count == 15)

        let empty = try await APIHomeRepository(client: .fixtures(.noGoal)).fetchDashboard()
        #expect(empty.weeklyGoal == nil)
        #expect(empty.swims.isEmpty)
    }
}
