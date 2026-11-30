//
//  PoolChoiceList.swift
//  PMF
//

import SwiftUI

/// Pushed inside the Plan a swim sheet to pick the pool: "Recent Pools" (swum at in the last
/// two months, most recent first), then every other pool A–Z. Typing searches every pool.
struct PoolChoiceList: View {
    @Bindable var viewModel: PlanSwimViewModel

    var body: some View {
        List {
            if viewModel.isSearching {
                let results = viewModel.searchResults
                if results.isEmpty {
                    ContentUnavailableView.search(text: viewModel.poolSearch)
                        .listRowBackground(Color.clear)
                } else {
                    Section { rows(results) }
                }
            } else {
                let recent = viewModel.recentPools
                if !recent.isEmpty {
                    Section("Recent Pools") { rows(recent) }
                }
                Section(recent.isEmpty ? "Pools" : "All Pools") { rows(viewModel.otherPools) }
            }
        }
        .scrollContentBackground(.hidden)
        .pmfScreenBackground()
        .searchable(
            text: $viewModel.poolSearch,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: "Search pools"
        )
        .navigationTitle("Pool")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func rows(_ pools: [Pool]) -> some View {
        ForEach(pools) { pool in
            Button {
                Task { await viewModel.choosePool(pool) }
            } label: {
                HStack(spacing: PMFSpacing.m) {
                    PMFPoolIcon(isOutdoor: pool.types == [.outdoor])
                    VStack(alignment: .leading, spacing: 2) {
                        Text(pool.name)
                            .font(PMFFont.body)
                            .foregroundStyle(PMFColor.text)
                        Text(pool.region.name)
                            .font(PMFFont.secondary)
                            .foregroundStyle(PMFColor.textSecondary)
                    }
                    Spacer(minLength: 0)
                    if pool.id == viewModel.pool?.id {
                        Image(systemName: "checkmark")
                            .foregroundStyle(PMFColor.primary)
                            .accessibilityHidden(true)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .listRowBackground(PMFColor.surface)
            .accessibilityAddTraits(pool.id == viewModel.pool?.id ? .isSelected : [])
        }
    }
}
