//
//  HealthImportViewModelTests.swift
//  PMFTests
//
//  Connect Apple Health: the two import choices, the first sync, and the leaderboard offer.
//  Uses PreviewHealthKitService's fictional swims and the fixture backend.
//

import Foundation
import Testing
@testable import PMF

@MainActor
struct HealthImportViewModelTests {
    private func store() -> HealthSyncStore {
        HealthSyncStore(userID: UUID(), defaults: UserDefaults(suiteName: "HealthImport-\(UUID().uuidString)")!)
    }

    private func viewModel(_ service: PreviewHealthKitService, store: HealthSyncStore?) -> HealthImportViewModel {
        HealthImportViewModel(
            service: service,
            repository: APIHealthSyncRepository(client: .fixtures(.empty)),
            store: store
        )
    }

    @Test func startsUnavailableWithoutHealth() {
        let model = viewModel(PreviewHealthKitService(isAvailable: false), store: store())
        #expect(model.state == .unavailable)
    }

    @Test func importingTheLast90DaysAddsTheSwimsAndOffersLeaderboardsOnce() async {
        let now = Date.now
        let store = store()
        let model = viewModel(PreviewHealthKitService(delay: .zero, sampleSwims: PreviewHealthKitService.makeSampleSwims(now: now)), store: store)

        let result = await model.connect(.last90Days, now: now)

        #expect(model.state == .connected)
        #expect(result?.added == 3)
        #expect(model.offersLeaderboards)
        #expect(store.isConnected)
        #expect(store.readsFrom == now.addingTimeInterval(-90 * 24 * 60 * 60))

        let again = viewModel(PreviewHealthKitService(delay: .zero), store: store)
        #expect(again.state == .connected)
        #expect(!again.offersLeaderboards)
    }

    @Test func onlyNewSwimsLeavesThePastOut() async {
        let now = Date.now
        let model = viewModel(PreviewHealthKitService(delay: .zero, sampleSwims: PreviewHealthKitService.makeSampleSwims(now: now)), store: store())

        let result = await model.connect(.onlyNew, now: now)

        #expect(model.state == .connected)
        #expect(result?.added == 0)
    }

    @Test func toastTextCountsTheSwims() {
        #expect(HealthImportViewModel.toastText(for: HealthSync.Result()) == nil)
        #expect(HealthImportViewModel.toastText(for: HealthSync.Result(added: 1)) == "1 swim added from Apple Health")
        #expect(HealthImportViewModel.toastText(for: HealthSync.Result(added: 2)) == "2 swims added from Apple Health")
    }
}
