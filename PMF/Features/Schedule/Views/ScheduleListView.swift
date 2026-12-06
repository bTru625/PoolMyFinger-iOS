//
//  ScheduleListView.swift
//  PMF
//
//  Created by Brett Trudel on 2026-11-09.
//

import SwiftUI

/// Swim Times tab. Open to guests.
struct ScheduleListView: View {
    @Bindable var viewModel: ScheduleViewModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AppSession.self) private var session
    @State private var showAboutData = false
    /// The Plan a swim sheet, from the toolbar (nothing chosen) or a pressed slot (preset).
    @State private var planSwim: PlanSwimPresentation?
    @FocusState private var isSearchFocused: Bool
    /// Swim Times is the tab on screen (not Home, not a pushed pool): a shake only counts here.
    @State private var isOnScreen = false
    /// "Clear Search?", asked after a shake while there is search text.
    @State private var isConfirmingClearSearch = false

    var body: some View {
        NavigationStack(path: $viewModel.navigationPath) {
            // The scroll view is the screen's root, so the large title collapses as it scrolls.
            content
            // While typing, the search field rides above the keyboard.
            .safeAreaInset(edge: .bottom) {
                if viewModel.isSearchActive { activeSearchBar }
            }
            .navigationTitle("Swim Times")
            .navigationBarTitleDisplayMode(.large)
            .pmfScreenBackground()
            .toolbar {
                // An empty principal item replaces the small title that would otherwise appear
                // in the nav bar once the large "Swim Times" title scrolls away.
                ToolbarItem(placement: .principal) {
                    Text("").accessibilityHidden(true)
                }
                // Search used to move into the nav bar here once the title collapsed. Now it stays
                // in the bottom accessory, which the system slides beside the minimized tab bar.
                // if viewModel.isNavBarCollapsed {
                //     ToolbarItem(placement: .principal) {
                //         ScheduleSearchAccessory(viewModel: viewModel, style: .navBar)
                //             .transition(.opacity)
                //     }
                // }
                // Guests only (CLAUDE.md section 6): signed-in users don't need it.
                if !session.isSignedIn {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Log in") { session.showAuth(.logIn) }
                    }
                } else {
                    // Signed in only: guests never see a plan action (CLAUDE.md section 6).
                    // A square clear-glass button, like the weather button in Apple Maps. The
                    // accent colour is only on the icon: tinting the glass made it look solid.
                    ToolbarItem(placement: .topBarTrailing) {
                        PMFGlassIconButton(
                            systemName: "calendar.badge.plus",
                            label: "Plan a swim",
                            iconColor: PMFColor.accent,
                            isSquare: true
                        ) { planSwim = .new() }
                    }
                    .sharedBackgroundVisibility(.hidden)
                }
            }
            .sheet(isPresented: $viewModel.isFilterSheetPresented) {
                ScheduleFilterSheet(viewModel: viewModel)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showAboutData) { AboutDataSheet() }
            .onAppear { isOnScreen = true }
            .onDisappear { isOnScreen = false }
            // Shaking the phone with text in the search bar offers to clear it.
            .onShake {
                guard isOnScreen, viewModel.navigationPath.isEmpty, !viewModel.searchText.isEmpty else { return }
                isConfirmingClearSearch = true
            }
            .alert("Clear Search?", isPresented: $isConfirmingClearSearch) {
                Button("Yes") { viewModel.searchText = "" }
                Button("No", role: .cancel) {}
            }
            .planSwimSheet(item: $planSwim)
            .navigationDestination(for: Pool.self) { pool in
                // Pool detail highlights the times that match the filter it was opened with.
                PoolDetailView(pool: pool, filter: viewModel.filter)
            }
            .navigationDestination(for: ScheduleRoute.self) { route in
                switch route {
                case .reportProblem(let pool):
                    ReportProblemPlaceholderView(pool: pool)
                }
            }
        }
        .task { await viewModel.load() }
        // Checks for newer schedules (304 when unchanged) when the app comes back and when the
        // date changes, so "today" is never yesterday (contract: catalog caching, 2026-12-05).
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await viewModel.load() } }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            Task { await viewModel.load() }
        }
        .pmfToast($viewModel.toast)
        // Looks the "near a postal code" location up whenever that code changes.
        .task(id: viewModel.filter.nearPostalCode) { await viewModel.updateNearLocation() }
    }

    private var content: some View {
        ScrollView {
            // Re-evaluates each minute so "Free swim now" and "Next" stay current.
            TimelineView(.everyMinute) { context in
                poolList(now: context.date)
            }
            .padding(.horizontal, PMFSpacing.l)
            .padding(.bottom, PMFSpacing.l)
        }
        .scrollDismissesKeyboard(.interactively)
        // No translucent blur sliding in behind the nav bar (and the Plan a swim button) on scroll.
        .scrollEdgeEffectHidden(true, for: .top)
        // The large title is gone once the content has scrolled up by about its height.
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top > Self.titleCollapseOffset
        } action: { _, pastTitle in
            withAnimation(.smooth(duration: 0.25)) { viewModel.scrolled(pastTitle: pastTitle) }
        }
        .onChange(of: viewModel.searchText) { viewModel.updateNavBarCollapsed() }
    }

    /// How far the list scrolls before the large title has collapsed into the nav bar.
    private static let titleCollapseOffset: CGFloat = 40

    private func poolList(now: Date) -> some View {
        let pools = viewModel.visiblePools(at: now)
        return LazyVStack(spacing: PMFSpacing.l) {
                dataCredit

                if pools.isEmpty && !viewModel.isLoading {
                    if viewModel.searchText.isEmpty && viewModel.filter.isActive {
                        ContentUnavailableView {
                            Label("No pools match", systemImage: "line.3.horizontal.decrease")
                        } description: {
                            Text("Try removing a filter.")
                        } actions: {
                            Button("Clear all filters") { viewModel.clearAllFilters() }
                        }
                    } else {
                        ContentUnavailableView.search(text: viewModel.searchText)
                    }
                } else {
                    ForEach(pools) { pool in
                        // The whole card opens pool detail (S4); the expand button inside still works.
                        NavigationLink(value: pool) {
                            PoolCardView(
                                pool: pool,
                                now: now,
                                selectedDays: viewModel.filter.days,
                                // Guests see plain slot cards (CLAUDE.md section 6).
                                onPlanSlot: session.isSignedIn ? { item in
                                    planSwim = .new(PlanSwimRequest(pool: pool, slot: item.slot, date: item.date))
                                } : nil
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Opens pool details")
                    }
                }
        }
    }

    private var activeSearchBar: some View {
        HStack(spacing: PMFSpacing.s) {
            HStack(spacing: PMFSpacing.s) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(PMFColor.textSecondary)
                TextField("Search", text: $viewModel.searchText)
                    .focused($isSearchFocused)
                    .textInputAutocapitalization(.never)
                    .submitLabel(.search)
                    .onSubmit { isSearchFocused = false }
                if !viewModel.searchText.isEmpty {
                    Button {
                        viewModel.searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(PMFColor.textSecondary)
                    }
                    .accessibilityLabel("Clear search")
                }
                ScheduleFilterButton(viewModel: viewModel)
            }
            .padding(.leading, PMFSpacing.l)
            .padding(.trailing, PMFSpacing.s)
            .frame(minHeight: 44)
            .glassEffect(.regular, in: .capsule)
        }
        .padding(.horizontal, PMFSpacing.l)
        .padding(.vertical, PMFSpacing.s)
        .onAppear { isSearchFocused = true }
        // Closing the keyboard (return, or scrolling the list) hands back to the accessory.
        .onChange(of: isSearchFocused) { _, focused in
            if !focused { viewModel.isSearchActive = false }
        }
    }

    private var dataCredit: some View {
        HStack(spacing: PMFSpacing.xs) {
            Text("Pool data: Ville de Montréal open data (CC-BY 4.0).")
            Button("About this data") { showAboutData = true }
        }
        .font(.caption)
        .foregroundStyle(PMFColor.textSecondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

}

#Preview("Signed in") {
    ScheduleListView(viewModel: ScheduleViewModel())
        .environment(AppSession(mode: .signedIn))
}

#Preview("Guest") {
    ScheduleListView(viewModel: ScheduleViewModel())
        .environment(AppSession(mode: .guest))
}
