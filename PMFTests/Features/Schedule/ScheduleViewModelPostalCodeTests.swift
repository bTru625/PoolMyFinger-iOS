//
//  ScheduleViewModelPostalCodeTests.swift
//  PMFTests
//

import Foundation
import Testing
@testable import PMF

@MainActor
struct ScheduleViewModelPostalCodeTests {
    @Test func autofillFillsTheFieldButLeavesTheToggleOff() {
        let viewModel = ScheduleViewModel()
        viewModel.autofillPostalCode(from: "h2x1y4")
        #expect(viewModel.postalCodeDraft == "H2X 1Y4")
        #expect(!viewModel.useNearPostalCode)
        #expect(viewModel.filter.nearPostalCode == nil)
    }

    @Test func autofillIgnoresAnInvalidSavedCode() {
        let viewModel = ScheduleViewModel()
        viewModel.autofillPostalCode(from: "nope")
        #expect(viewModel.postalCodeDraft.isEmpty)
    }

    @Test func autofillDoesNotOverwriteWhatTheUserTyped() {
        let viewModel = ScheduleViewModel()
        viewModel.setPostalCodeDraft("H3")
        viewModel.autofillPostalCode(from: "H2X 1Y4")
        #expect(viewModel.postalCodeDraft == "H3")
    }

    @Test func startingToTypeTurnsTheToggleOn() {
        let viewModel = ScheduleViewModel()
        viewModel.setPostalCodeDraft("H")
        #expect(viewModel.useNearPostalCode)
        // Not valid yet, so nothing is filtered.
        #expect(viewModel.filter.nearPostalCode == nil)
        viewModel.setPostalCodeDraft("H2X 1Y4")
        #expect(viewModel.filter.nearPostalCode?.value == "H2X 1Y4")
    }

    @Test func editingAnAutofilledCodeDoesNotFlipTheToggle() {
        let viewModel = ScheduleViewModel()
        viewModel.autofillPostalCode(from: "H2X 1Y4")
        viewModel.setPostalCodeDraft("H2X 1Y")
        #expect(!viewModel.useNearPostalCode)
    }

    @Test func toggleSwitchesTheFilterOnAndOff() {
        let viewModel = ScheduleViewModel()
        viewModel.autofillPostalCode(from: "H2X 1Y4")
        viewModel.setUseNearPostalCode(true)
        #expect(viewModel.filter.nearPostalCode != nil)
        #expect(viewModel.activeFilterCount == 1)
        viewModel.setUseNearPostalCode(false)
        #expect(viewModel.filter.nearPostalCode == nil)
    }

    @Test func removingTheChipAndClearAllTurnTheToggleOff() {
        let viewModel = ScheduleViewModel()
        viewModel.setPostalCodeDraft("H2X 1Y4")
        viewModel.remove(.nearPostalCode)
        #expect(!viewModel.useNearPostalCode)

        viewModel.setUseNearPostalCode(true)
        viewModel.clearAllFilters()
        #expect(!viewModel.useNearPostalCode)
        #expect(!viewModel.filter.isActive)
    }

    @Test func nearChipShowsTheCode() {
        var filter = ScheduleFilter()
        filter.nearPostalCode = PostalCode("H2X 1Y4")
        #expect(filter.chips().map(\.title) == ["Near H2X 1Y4"])
    }
}

@MainActor
struct ScheduleViewModelPoolTypeFilterTests {
    private func viewModel(with pools: [Pool]) async -> ScheduleViewModel {
        struct Repo: ScheduleRepository {
            let pools: [Pool]
            func fetchPools() async throws -> [Pool] { pools }
        }
        let viewModel = ScheduleViewModel(repository: Repo(pools: pools))
        await viewModel.load()
        return viewModel
    }

    private func pool(_ types: [PoolType], slots: Int) -> Pool {
        Pool(
            name: "Piscine Test", address: "1 rue Test", region: Region(name: "Test"), types: types,
            slots: (0..<slots).map { _ in FreeSwimSlot(dayOfWeek: 2, startMinutes: 600, endMinutes: 660, audience: nil) },
            lastVerified: Date()
        )
    }

    @Test func shownWhenAnOutdoorPoolHasSlots() async {
        let vm = await viewModel(with: [pool([.indoor], slots: 1), pool([.outdoor], slots: 1)])
        #expect(vm.showsPoolTypeFilter)
    }

    @Test func hiddenWithNoOutdoorPools() async {
        let vm = await viewModel(with: [pool([.indoor], slots: 2)])
        #expect(!vm.showsPoolTypeFilter)
    }

    @Test func hiddenWhenOutdoorPoolsHaveNoSlotsAndClearsOutdoorChoice() async {
        let vm = await viewModel(with: [pool([.indoor], slots: 1), pool([.outdoor], slots: 0)])
        #expect(!vm.showsPoolTypeFilter)
        vm.filter.poolTypes = [.outdoor]
        await vm.load()
        #expect(vm.filter.poolTypes.isEmpty)
    }
}

@MainActor
struct ScheduleViewModelOfflineTests {
    private struct Repo: ScheduleRepository {
        let catalog: @Sendable () throws -> PoolCatalog
        func fetchPools() async throws -> [Pool] { try catalog().pools }
        func fetchCatalog() async throws -> PoolCatalog { try catalog() }
    }

    private func testPool() -> Pool {
        Pool(name: "Piscine Test", address: "1 rue Test", region: Region(name: "Test"),
             types: [.indoor], slots: [], lastVerified: Date())
    }

    @Test func theSavedCopyShowsWithOneToast() async {
        let pool = testPool()
        let model = ScheduleViewModel(repository: Repo { PoolCatalog(pools: [pool], savedAt: .now, reason: .offline) })
        await model.load()
        #expect(model.pools.count == 1)
        #expect(model.toast?.text == "You're offline. Showing saved swim times.")

        model.toast = nil
        await model.load()
        #expect(model.toast == nil)
    }

    @Test func offlineWithNothingSavedSaysSoAndKeepsTheList() async {
        let model = ScheduleViewModel(repository: Repo { throw APIError.offline })
        await model.load()
        #expect(model.pools.isEmpty)
        #expect(model.toast?.text == "You're offline. Connect to see swim times.")
    }
}
