//
//  AppleHealthService.swift
//  PMF
//
//  The real `HealthKitService`, on top of `HKHealthStore`. Reads swimming workouts only:
//  their id, start, end, distance, location, lap length and whether they were entered by
//  hand. Nothing is written to Health.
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
    ]

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    func requestReadAccess() async throws {
        guard isAvailable else { throw HealthKitFailure.unavailable }
        do {
            try await store.requestAuthorization(toShare: [], read: Self.readTypes)
        } catch {
            throw HealthKitFailure.authorizationFailed
        }
    }

    func swims(from start: Date, to end: Date) async throws -> [AppleHealthSwim] {
        guard isAvailable else { throw HealthKitFailure.unavailable }
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.workout(Self.swimmingWorkouts(from: start, to: end))],
            sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)]
        )
        do {
            return try await descriptor.result(for: store).compactMap(Self.swim(from:))
        } catch {
            throw HealthKitFailure.readFailed
        }
    }

    func swimsAdded(since anchor: HealthSyncAnchor?, startingFrom start: Date) async throws
        -> HealthSwimBatch
    {
        guard isAvailable else { throw HealthKitFailure.unavailable }
        let descriptor = HKAnchoredObjectQueryDescriptor(
            predicates: [.workout(Self.swimmingWorkouts(from: start, to: nil))],
            anchor: anchor.flatMap(Self.queryAnchor(from:))
        )
        do {
            let result = try await descriptor.result(for: store)
            // Health can also report deleted workouts; a swim already logged stays logged.
            let swims = result.addedSamples
                .compactMap(Self.swim(from:))
                .sorted { $0.start < $1.start }
            return HealthSwimBatch(swims: swims, anchor: try Self.syncAnchor(from: result.newAnchor))
        } catch let failure as HealthKitFailure {
            throw failure
        } catch {
            throw HealthKitFailure.readFailed
        }
    }

    // MARK: Mapping

    /// Swimming workouts that started in the range (`end` nil: no upper bound).
    private static func swimmingWorkouts(from start: Date, to end: Date?) -> NSPredicate {
        NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForWorkouts(with: .swimming),
            HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate),
        ])
    }

    /// Turns a workout into an `AppleHealthSwim`, or nil for an open-water swim.
    private static func swim(from workout: HKWorkout) -> AppleHealthSwim? {
        let metadata = workout.metadata ?? [:]
        let locationValue = (metadata[HKMetadataKeySwimmingLocationType] as? NSNumber)?.intValue
        let location: AppleHealthSwim.Location
        switch locationValue.flatMap(HKWorkoutSwimmingLocationType.init(rawValue:)) {
        case .openWater: return nil
        case .pool: location = .pool
        default: location = .unknown
        }
        let lapLength = (metadata[HKMetadataKeyLapLength] as? HKQuantity)?.doubleValue(for: .meter())
        let wasUserEntered = (metadata[HKMetadataKeyWasUserEntered] as? NSNumber)?.boolValue ?? false
        return AppleHealthSwim(
            id: workout.uuid,
            start: workout.startDate,
            end: workout.endDate,
            location: location,
            metres: metres(of: workout),
            poolLengthMetres: lapLength,
            wasUserEntered: wasUserEntered
        )
    }

    /// The workout's swimming distance. Workouts saved by a watch carry it as statistics;
    /// older ones, and some typed into the Health app, only have `totalDistance`.
    private static func metres(of workout: HKWorkout) -> Double? {
        let distance = HKQuantityType(.distanceSwimming)
        if let sum = workout.statistics(for: distance)?.sumQuantity() {
            return sum.doubleValue(for: .meter())
        }
        // `totalDistance` is deprecated since iOS 18 but is the only distance some workouts have.
        return workout.totalDistance?.doubleValue(for: .meter())
    }

    // MARK: Anchors

    private static func syncAnchor(from anchor: HKQueryAnchor) throws -> HealthSyncAnchor {
        let data = try NSKeyedArchiver.archivedData(withRootObject: anchor, requiringSecureCoding: true)
        return HealthSyncAnchor(data: data)
    }

    /// The saved anchor, or nil (read everything again) when it can't be decoded.
    private static func queryAnchor(from anchor: HealthSyncAnchor) -> HKQueryAnchor? {
        try? NSKeyedUnarchiver.unarchivedObject(ofClass: HKQueryAnchor.self, from: anchor.data)
    }
}
