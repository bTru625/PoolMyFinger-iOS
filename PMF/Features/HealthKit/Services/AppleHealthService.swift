//
//  AppleHealthService.swift
//  PMF
//
//  The real `HealthKitService`, on top of `HKHealthStore`. Skeleton for now: availability
//  works, the permission request and the workout query are TODOs.
//

import Foundation
import HealthKit

/// `HKHealthStore` is thread-safe, so sharing one store across tasks is fine.
nonisolated final class AppleHealthService: HealthKitService, @unchecked Sendable {
    private let store = HKHealthStore()

    /// The only types the app asks to read. No write types: the app never writes to Health.
    static let readTypes: Set<HKObjectType> = [
        HKObjectType.workoutType(),
        HKQuantityType(.distanceSwimming),
        HKQuantityType(.swimmingStrokeCount),
    ]

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    func requestReadAccess() async throws {
        guard isAvailable else { throw HealthKitFailure.unavailable }
        // TODO: store.requestAuthorization(toShare: [], read: Self.readTypes)
        throw HealthKitFailure.notBuiltYet
    }

    func swims(from start: Date, to end: Date) async throws -> [AppleHealthSwim] {
        guard isAvailable else { throw HealthKitFailure.unavailable }
        // TODO: query swimming workouts in the range, keep pool and unknown locations
        // (HKMetadataKeySwimmingLocationType), read HKMetadataKeyLapLength and the
        // distance and stroke statistics, map each to an AppleHealthSwim.
        throw HealthKitFailure.notBuiltYet
    }
}
