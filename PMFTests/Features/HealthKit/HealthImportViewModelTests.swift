//
//  HealthImportViewModelTests.swift
//  PMFTests
//
//  Uses PreviewHealthKitService's fictional swims.
//

import Foundation
import Testing
@testable import PMF

@MainActor
struct HealthImportViewModelTests {
    @Test func startsUnavailableWithoutHealth() {
        let viewModel = HealthImportViewModel(service: PreviewHealthKitService(isAvailable: false))
        #expect(viewModel.state == .unavailable)
    }

    @Test func connectReadsTheLast90Days() async {
        let now = Date.now
        let day: TimeInterval = 24 * 60 * 60
        var swims = PreviewHealthKitService.makeSampleSwims(now: now)
        let old = AppleHealthSwim(
            id: UUID(), start: now.addingTimeInterval(-100 * day), end: now.addingTimeInterval(-100 * day + 1800),
            location: .pool, metres: 1000, poolLengthMetres: 25, strokeCount: nil
        )
        swims.append(old)
        let service = PreviewHealthKitService(delay: .zero, sampleSwims: swims)
        let viewModel = HealthImportViewModel(service: service)

        await viewModel.connect(now: now)

        #expect(viewModel.state == .connected)
        #expect(viewModel.swims.count == 3)
        #expect(!viewModel.swims.contains(old))
        #expect(viewModel.swims.map(\.start) == viewModel.swims.map(\.start).sorted(by: >))
    }
}
