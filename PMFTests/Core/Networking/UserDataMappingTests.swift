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
            location: .other(name: "Hotel pool"),
            notes: "Test",
            items: [
                .exercise(SwimExercise(stroke: .butterfly, metres: 100, durationSeconds: 120, restSeconds: 30, repeatCount: 4)),
                .set(SwimSet(rounds: 3, items: [
                    .exercise(SwimExercise(stroke: .kick, metres: 50)),
                    .rest(SwimRest(seconds: 20)),
                ])),
            ],
            scheduledSwimID: UUID(),
            source: .appleHealth
        )

        let data = try JSONCoding.encoder.encode(UserDataMapping.sessionDTO(from: swim))
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(json["source"] as? String == "apple_health")
        #expect(json["pool_length_metres"] as? Int == 25)
        #expect((json["items"] as? [[String: Any]])?.first?["stroke"] as? String == "butterfly")

        let decoded = try JSONCoding.decoder.decode(SwimSessionDTO.self, from: data)
        #expect(UserDataMapping.session(from: decoded) == swim)
    }

    @Test func catalogPoolLocationKeepsItsID() {
        let location = SwimLocation.pool(id: CatalogMapping.appPoolID(4), name: "Aquacentre Test")
        let dto = UserDataMapping.locationDTO(from: location)
        #expect(dto == SwimLocationDTO(kind: "pool", poolId: 4, poolName: "Aquacentre Test"))
        #expect(UserDataMapping.location(from: dto) == location)
    }

    @Test func strokesUseSnakeCaseOnTheWire() {
        #expect(UserDataMapping.wireName(of: .frontCrawl) == "front_crawl")
        #expect(UserDataMapping.stroke(from: "front_crawl") == .frontCrawl)
        #expect(UserDataMapping.stroke(from: "sidestroke") == .mixed)
        #expect(Set(UserDataMapping.strokes.values) == Set(Stroke.allCases))
    }

    @Test func goalKinds() {
        #expect(UserDataMapping.goal(from: WeeklyGoalDTO(kind: "metres", target: 2000)) == WeeklyGoal(kind: .distance, target: 2000))
        #expect(UserDataMapping.goal(from: WeeklyGoalDTO(kind: "laps", target: 2)) == nil)
        #expect(UserDataMapping.goalDTO(from: WeeklyGoal(kind: .duration, target: 90)) == WeeklyGoalDTO(kind: "minutes", target: 90))
    }

    @Test func plannedSwimPairsWithItsBuddy() async throws {
        let planned = try await APIMySwimsRepository(client: .fixtures(.regular)).fetchPlannedSwims()
        let paired = planned.filter { $0.swimmingWith != nil }
        #expect(paired.count == 2)
        #expect(paired.allSatisfy { $0.swimmingWith?.username == "test_ana" && $0.swimmingWith?.status == .accepted })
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
