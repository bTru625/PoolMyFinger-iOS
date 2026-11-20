//
//  ScheduleViewModel.swift
//  PMF
//

import SwiftUI

@MainActor
@Observable
final class ScheduleViewModel {
    private(set) var pools: [Pool] = []
    private(set) var isLoading = false
    var searchText = ""
    var filter = ScheduleFilter()
    /// Set by the search accessory's filter button; ScheduleListView presents the sheet.
    var isFilterSheetPresented = false
    /// Swim Times navigation (pool detail, Plan a swim). RootView hides the search accessory
    /// when anything is pushed.
    var navigationPath = NavigationPath()

    /// Drives the badge on the filter button.
    var activeFilterCount: Int { filter.activeCount }

    private let repository: ScheduleRepository

    init(repository: ScheduleRepository = SampleScheduleRepository()) {
        self.repository = repository
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        pools = (try? await repository.fetchPools()) ?? []
    }

    /// Boroughs that have at least one pool, for the neighbourhood filter.
    var availableBoroughs: [String] {
        Set(pools.map(\.region.name)).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    /// Search and filters applied. Default order: "Free swim now" first, then alphabetical.
    func visiblePools(at now: Date) -> [Pool] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = pools.filter { pool in
            let matchesSearch = query.isEmpty
                || pool.name.localizedStandardContains(query)
                || pool.address.localizedStandardContains(query)
                || pool.region.name.localizedStandardContains(query)
            return matchesSearch && filter.matches(pool, now: now)
        }
        return matches.sorted { a, b in
            let aNow = isFreeSwimNow(a, at: now)
            let bNow = isFreeSwimNow(b, at: now)
            if aNow != bNow { return aNow }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
    }

    private func isFreeSwimNow(_ pool: Pool, at now: Date) -> Bool {
        if case .freeSwimNow = pool.status(at: now) { return true }
        return false
    }
}
