//
//  PreviewHealthKitService.swift
//  PMF
//
//  A stand-in `HealthKitService` for previews and tests: fictional swims, nothing reaches
//  Apple Health. The app itself will inject `AppleHealthService`.
//

import Foundation

nonisolated struct PreviewHealthKitService: HealthKitService {
    var isAvailable = true
    var delay: Duration = .milliseconds(600)
    /// Fictional test swims (not real Health data).
    var sampleSwims: [AppleHealthSwim] = PreviewHealthKitService.makeSampleSwims()

    func requestReadAccess() async throws {
        guard isAvailable else { throw HealthKitFailure.unavailable }
        try await Task.sleep(for: delay)
    }

    func swims(from start: Date, to end: Date) async throws -> [AppleHealthSwim] {
        guard isAvailable else { throw HealthKitFailure.unavailable }
        try await Task.sleep(for: delay)
        return sampleSwims
            .filter { $0.start >= start && $0.start <= end }
            .sorted { $0.start > $1.start }
    }

    /// Three fictional pool swims over the last two weeks, relative to now.
    static func makeSampleSwims(now: Date = .now) -> [AppleHealthSwim] {
        let day: TimeInterval = 24 * 60 * 60
        return [(2, 1500.0, 2400.0), (6, 1000.0, 1800.0), (13, 2000.0, 3000.0)].map { daysAgo, metres, seconds in
            let start = now.addingTimeInterval(-Double(daysAgo) * day)
            return AppleHealthSwim(
                id: UUID(),
                start: start,
                end: start.addingTimeInterval(seconds),
                location: .pool,
                metres: metres,
                poolLengthMetres: 25,
                strokeCount: Int(metres / 25) * 18
            )
        }
    }
}
