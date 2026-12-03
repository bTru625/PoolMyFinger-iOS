//
//  PreviewHealthKitService.swift
//  PMF
//
//  A stand-in `HealthKitService` for previews and tests: fictional swims, nothing reaches
//  Apple Health. The app itself uses `AppleHealthService`.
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

    /// The anchor is the list of ids already returned, so a second read with it returns
    /// only swims added to `sampleSwims` since.
    func swimsAdded(since anchor: HealthSyncAnchor?, startingFrom start: Date) async throws
        -> HealthSwimBatch
    {
        guard isAvailable else { throw HealthKitFailure.unavailable }
        try await Task.sleep(for: delay)
        let seen = anchor.map(Self.ids(in:)) ?? []
        let added = sampleSwims
            .filter { $0.start >= start && !seen.contains($0.id) }
            .sorted { $0.start < $1.start }
        let all = seen.union(added.map(\.id))
        return HealthSwimBatch(swims: added, anchor: Self.anchor(for: all))
    }

    /// Three fictional pool swims over the last two weeks, relative to now. The oldest was
    /// typed into Health by hand.
    static func makeSampleSwims(now: Date = .now) -> [AppleHealthSwim] {
        let day: TimeInterval = 24 * 60 * 60
        return [(2, 1500.0, 2400.0, false), (6, 1000.0, 1800.0, false), (13, 2000.0, 3000.0, true)]
            .map { daysAgo, metres, seconds, byHand in
                let start = now.addingTimeInterval(-Double(daysAgo) * day)
                return AppleHealthSwim(
                    id: UUID(),
                    start: start,
                    end: start.addingTimeInterval(seconds),
                    location: .pool,
                    metres: metres,
                    poolLengthMetres: 25,
                    wasUserEntered: byHand
                )
            }
    }

    private static func anchor(for ids: Set<UUID>) -> HealthSyncAnchor {
        let text = ids.map(\.uuidString).sorted().joined(separator: ",")
        return HealthSyncAnchor(data: Data(text.utf8))
    }

    private static func ids(in anchor: HealthSyncAnchor) -> Set<UUID> {
        let text = String(decoding: anchor.data, as: UTF8.self)
        return Set(text.split(separator: ",").compactMap { UUID(uuidString: String($0)) })
    }
}
