//
//  ScheduleViewModel.swift
//  PMF
//

import CoreLocation
import SwiftUI

@MainActor
@Observable
final class ScheduleViewModel {
    private(set) var pools: [Pool] = []
    private(set) var isLoading = false
    /// "You're offline …" after a load that showed the saved copy (or nothing).
    var toast: PMFToastMessage?
    /// The list shows the copy saved for offline use; a toast says so once per offline spell.
    private(set) var isShowingSavedCopy = false
    var searchText = ""
    var filter = ScheduleFilter()
    /// Set by the search accessory's filter button; ScheduleListView presents the sheet.
    var isFilterSheetPresented = false
    /// Swim Times navigation (pool detail, Plan a swim). RootView hides the search accessory
    /// when anything is pushed.
    var navigationPath = NavigationPath()

    /// True while the user is typing a search. The bottom accessory then hands over to a field
    /// that rides above the keyboard (ScheduleListView), so they can see what they type.
    var isSearchActive = false

    /// True once the large "Swim Times" title has collapsed into the inline nav bar. The search
    /// bar then moves from the bottom accessory into the nav bar, in line with the title.
    private(set) var isNavBarCollapsed = false
    private var isScrolledPastTitle = false

    /// Drives the badge on the filter button.
    var activeFilterCount: Int { filter.activeCount }

    // MARK: Near a postal code

    /// What the filter sheet's postal code field holds. Kept here so it survives closing the sheet.
    private(set) var postalCodeDraft = ""
    /// The "Near a postal code" toggle. It only has an effect once the draft is a valid code.
    private(set) var useNearPostalCode = false
    /// Where the postal code is on the map, once looked up. Pools sort by distance from it.
    private(set) var nearLocation: CLLocation?

    private let repository: ScheduleRepository
    private let locator: PostalCodeLocator

    init(
        repository: ScheduleRepository = APIScheduleRepository(),
        locator: PostalCodeLocator = MapKitPostalCodeLocator()
    ) {
        self.repository = repository
        self.locator = locator
    }

    /// Fills the field from the postal code saved in Preferences, when it's empty. Leaves the
    /// toggle alone: opening the sheet never changes the results by itself.
    func autofillPostalCode(from saved: String) {
        guard postalCodeDraft.isEmpty, let code = PostalCode(saved) else { return }
        postalCodeDraft = code.value
        refreshNearPostalCode()
    }

    /// Typing the first character into an empty field turns the toggle on.
    func setPostalCodeDraft(_ text: String) {
        let startedTyping = postalCodeDraft.isEmpty && !text.isEmpty
        postalCodeDraft = text
        if startedTyping { useNearPostalCode = true }
        refreshNearPostalCode()
    }

    func setUseNearPostalCode(_ on: Bool) {
        useNearPostalCode = on
        refreshNearPostalCode()
    }

    /// The draft is something to look up, but isn't a valid postal code (yet).
    var postalCodeDraftIsInvalid: Bool {
        !postalCodeDraft.trimmingCharacters(in: .whitespaces).isEmpty && PostalCode(postalCodeDraft) == nil
    }

    private func refreshNearPostalCode() {
        filter.nearPostalCode = useNearPostalCode ? PostalCode(postalCodeDraft) : nil
        if filter.nearPostalCode == nil { nearLocation = nil }
    }

    /// Looks the postal code up on the map. ScheduleListView runs this whenever it changes.
    func updateNearLocation() async {
        guard let code = filter.nearPostalCode else { nearLocation = nil; return }
        let location = try? await locator.location(for: code)
        guard !Task.isCancelled, filter.nearPostalCode == code else { return }
        nearLocation = location
    }

    func remove(_ removal: ScheduleFilter.Removal) {
        filter.remove(removal)
        if removal == .nearPostalCode { useNearPostalCode = false }
    }

    func clearAllFilters() {
        filter.clearAll()
        useNearPostalCode = false
        nearLocation = nil
    }

    /// Called as the list scrolls. `pastTitle` is true when the large title has collapsed.
    func scrolled(pastTitle: Bool) {
        isScrolledPastTitle = pastTitle
        updateNavBarCollapsed()
    }

    /// Stays collapsed while a search is typed: fewer results shorten the list, which would
    /// otherwise scroll it back to the top and swap the field out from under the keyboard.
    func updateNavBarCollapsed() {
        if isScrolledPastTitle {
            isNavBarCollapsed = true
        } else if searchText.isEmpty {
            isNavBarCollapsed = false
        }
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let catalog = try await repository.fetchCatalog()
            pools = catalog.pools
            let wasShowingSavedCopy = isShowingSavedCopy
            isShowingSavedCopy = catalog.savedAt != nil
            if isShowingSavedCopy, !wasShowingSavedCopy {
                toast = .error(Self.savedCopyText(for: catalog.reason))
            }
        } catch {
            // Nothing saved yet: keep what's on screen (if anything) and say why.
            toast = .error(Self.loadFailedText(for: error as? APIError))
        }
        // An Outdoor choice can't linger once the filter is gone.
        if !showsPoolTypeFilter { filter.poolTypes = [] }
    }

    static func savedCopyText(for reason: APIError?) -> String {
        reason == .offline ? "You're offline. Showing saved swim times." : "Couldn't update swim times. Showing saved ones."
    }

    static func loadFailedText(for error: APIError?) -> String {
        error == .offline ? "You're offline. Connect to see swim times." : "Couldn't load swim times. Try again in a moment."
    }

    /// The Pool Type (Indoor / Outdoor) filter only makes sense while some outdoor pool is open.
    /// An outdoor pool with no free-swim slots is closed for the season, so it doesn't count.
    var showsPoolTypeFilter: Bool {
        pools.contains { $0.types.contains(.outdoor) && !$0.slots.isEmpty }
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
        if let origin = nearLocation, filter.nearPostalCode != nil {
            // Nearest first; pools without coordinates go last.
            return matches.sorted { a, b in
                let da = distance(of: a, from: origin)
                let db = distance(of: b, from: origin)
                if da != db { return da < db }
                return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
            }
        }
        return matches.sorted { a, b in
            let aNow = isFreeSwimNow(a, at: now)
            let bNow = isFreeSwimNow(b, at: now)
            if aNow != bNow { return aNow }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
    }

    private func distance(of pool: Pool, from origin: CLLocation) -> CLLocationDistance {
        guard let latitude = pool.latitude, let longitude = pool.longitude else { return .greatestFiniteMagnitude }
        return origin.distance(from: CLLocation(latitude: latitude, longitude: longitude))
    }

    private func isFreeSwimNow(_ pool: Pool, at now: Date) -> Bool {
        if case .freeSwimNow = pool.status(at: now) { return true }
        return false
    }
}
