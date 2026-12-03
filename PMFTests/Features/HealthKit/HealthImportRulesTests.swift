//
//  HealthImportRulesTests.swift
//  PMFTests
//
//  Which Health workouts count as recorded by a device, and the preview service's anchored
//  reads (only new workouts after the first read). Fictional swims only.
//

import Foundation
import Testing
@testable import PMF

struct HealthImportRulesTests {
    private func swim(byHand: Bool, daysAgo: Double = 1, now: Date = .now) -> AppleHealthSwim {
        let start = now.addingTimeInterval(-daysAgo * 24 * 60 * 60)
        return AppleHealthSwim(
            id: UUID(), start: start, end: start.addingTimeInterval(1800),
            location: .pool, metres: 1000, wasUserEntered: byHand
        )
    }

    @Test func aWatchWorkoutIsDeviceRecorded() {
        #expect(HealthImportRules.isDeviceRecorded(swim(byHand: false), acceptsHandEntered: false))
    }

    @Test func aHandEnteredWorkoutIsNotUnlessTheDebugSwitchIsOn() {
        let typed = swim(byHand: true)
        #expect(!HealthImportRules.isDeviceRecorded(typed, acceptsHandEntered: false))
        #expect(HealthImportRules.isDeviceRecorded(typed, acceptsHandEntered: true))
    }

    @Test func aSecondReadWithTheAnchorReturnsOnlyNewWorkouts() async throws {
        let now = Date.now
        let first = swim(byHand: false, daysAgo: 3, now: now)
        var service = PreviewHealthKitService(delay: .zero, sampleSwims: [first])
        let start = now.addingTimeInterval(-90 * 24 * 60 * 60)

        let firstRead = try await service.swimsAdded(since: nil, startingFrom: start)
        let added = swim(byHand: false, daysAgo: 1, now: now)
        service.sampleSwims.append(added)
        let secondRead = try await service.swimsAdded(since: firstRead.anchor, startingFrom: start)

        #expect(firstRead.swims == [first])
        #expect(secondRead.swims == [added])
    }

    @Test func workoutsBeforeTheStartAreLeftOut() async throws {
        let now = Date.now
        let old = swim(byHand: false, daysAgo: 10, now: now)
        let recent = swim(byHand: false, daysAgo: 1, now: now)
        let service = PreviewHealthKitService(delay: .zero, sampleSwims: [recent, old])

        let read = try await service.swimsAdded(since: nil, startingFrom: now.addingTimeInterval(-2 * 24 * 60 * 60))

        #expect(read.swims == [recent])
    }
}
