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
    @Environment(AppSession.self) private var session
    @State private var showAboutData = false
    @State private var filterDetent: PresentationDetent = .large

    var body: some View {
        NavigationStack {
            // Re-evaluates each minute so "Free swim now" and "Next" stay current.
            TimelineView(.everyMinute) { context in
                content(now: context.date)
            }
            .navigationTitle("Swim Times")
            .pmfScreenBackground()
            .toolbar {
                // Guests only (CLAUDE.md section 6): signed-in users don't need it.
                if !session.isSignedIn {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Log in") { session.showAuth(.logIn) }
                    }
                }
            }
            .sheet(isPresented: $viewModel.isFilterSheetPresented) {
                ScheduleFilterSheet(viewModel: viewModel, detent: $filterDetent)
                    .presentationDetents([ScheduleFilterSheet.miniDetent, .large], selection: $filterDetent)
                    .presentationDragIndicator(.visible)
                    .presentationBackgroundInteraction(.enabled(upThrough: ScheduleFilterSheet.miniDetent))
            }
            .sheet(isPresented: $showAboutData) { AboutDataSheet() }
        }
        .task { await viewModel.load() }
    }

    private func content(now: Date) -> some View {
        let pools = viewModel.visiblePools(at: now)
        return ScrollView {
            LazyVStack(spacing: PMFSpacing.l) {
                dataCredit

                if pools.isEmpty && !viewModel.isLoading {
                    if viewModel.searchText.isEmpty && viewModel.filter.isActive {
                        ContentUnavailableView {
                            Label("No pools match", systemImage: "line.3.horizontal.decrease")
                        } description: {
                            Text("Try removing a filter.")
                        } actions: {
                            Button("Clear all filters") { viewModel.filter.clearAll() }
                        }
                    } else {
                        ContentUnavailableView.search(text: viewModel.searchText)
                    }
                } else {
                    ForEach(pools) { pool in
                        PoolCardView(pool: pool, now: now)
                    }
                }
            }
            .padding(.horizontal, PMFSpacing.l)
            .padding(.bottom, PMFSpacing.l)
        }
        .scrollDismissesKeyboard(.interactively)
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

private struct AboutDataSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Text("Pool locations come from the City of Montréal's open data (Piscines municipales), licensed CC-BY 4.0. Schedules are collected from the City's pool pages and can change without notice, so each pool shows when it was last verified.")
                .padding(PMFSpacing.l)
                .frame(maxHeight: .infinity, alignment: .top)
                .navigationTitle("About this data")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
        .presentationDetents([.medium])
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
