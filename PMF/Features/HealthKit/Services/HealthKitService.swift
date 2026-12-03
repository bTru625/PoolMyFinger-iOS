//
//  HealthKitService.swift
//  PMF
//
//  Everything the app reads from Apple Health goes through this protocol, so previews and
//  tests can use a fake and nothing outside `AppleHealthService` imports HealthKit.
//  Read only: swimming workouts and swimming distance. No heart rate, calories or stroke
//  count (CLAUDE.md section 7.8; stroke count dropped 2026-12-03, nothing used it).
//

import Foundation
import SwiftUI

/// Why a Health call failed, in terms the screens can turn into a message.
nonisolated enum HealthKitFailure: Error, Equatable, Sendable {
    /// No Health data store on this device.
    case unavailable
    /// The user dismissed the permission sheet or the request failed.
    case authorizationFailed
    /// The query failed.
    case readFailed
    /// Placeholder while the real service is being built.
    case notBuiltYet
}

nonisolated protocol HealthKitService: Sendable {
    /// Whether this device has Apple Health at all.
    var isAvailable: Bool { get }

    /// Shows the iOS Health permission sheet for the read types (only the first time;
    /// later calls return straight away). iOS never says whether reading was allowed:
    /// a user who said no looks the same as a user with no swims.
    func requestReadAccess() async throws

    /// Pool and unknown-location swimming workouts that started in the range, newest first.
    func swims(from start: Date, to end: Date) async throws -> [AppleHealthSwim]

    /// Pool and unknown-location swimming workouts added to Health since `anchor` (all of
    /// them when it is nil) that started on or after `start`, oldest first, and the anchor
    /// for the next read. `start` is fixed when the user connects: 90 days back, or the
    /// moment they chose "Only new swims".
    func swimsAdded(since anchor: HealthSyncAnchor?, startingFrom start: Date) async throws
        -> HealthSwimBatch
}

extension EnvironmentValues {
    /// The app's `HealthKitService`. The app will set `AppleHealthService`; previews get the stand-in.
    @Entry var healthKitService: any HealthKitService = PreviewHealthKitService()
}
