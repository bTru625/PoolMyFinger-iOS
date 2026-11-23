//
//  ScheduleSearchAccessory.swift
//  PMF
//

import SwiftUI

/// The search bar for Swim Times, shown in the system's bottom accessory slot
/// above the tab bar (RootView installs it). The system supplies the glass
/// container, so this view is just the content.
struct ScheduleSearchAccessory: View {
    enum Style {
        /// In the tab bar's bottom accessory (the system supplies the glass).
        case accessory
        /// In the nav bar once the large title has collapsed.
        case navBar
    }

    @Bindable var viewModel: ScheduleViewModel
    var style: Style = .accessory

    var body: some View {
        field
            .padding(.horizontal, style == .accessory ? PMFSpacing.l : PMFSpacing.m)
    }

    private var field: some View {
        HStack(spacing: PMFSpacing.s) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(PMFColor.textSecondary)
            // Looks like a field; tapping it hands over to the real field above the keyboard
            // (ScheduleListView), because the system accessory can't ride the keyboard.
            Button {
                viewModel.isSearchActive = true
            } label: {
                Text(viewModel.searchText.isEmpty ? "Search" : viewModel.searchText)
                    .foregroundStyle(viewModel.searchText.isEmpty ? PMFColor.textSecondary : PMFColor.text)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Search")
            .accessibilityValue(viewModel.searchText)
            .accessibilityHint("Searches pools, addresses and boroughs")
            filterButton
        }
    }

    private var filterButton: some View {
        Button {
            viewModel.isFilterSheetPresented = true
        } label: {
            Image(systemName: "line.3.horizontal.decrease")
                .font(.body.weight(.semibold))
                .foregroundStyle(PMFColor.primary)
                .frame(width: 36, height: 36)
                .overlay(alignment: .topTrailing) {
                    if viewModel.activeFilterCount > 0 {
                        Text("\(viewModel.activeFilterCount)")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(PMFColor.onPrimary)
                            .padding(4)
                            .background(PMFColor.primary, in: Circle())
                    }
                }
        }
        .accessibilityLabel("Filters")
        .accessibilityValue(viewModel.activeFilterCount == 0 ? "None active" : "\(viewModel.activeFilterCount) active")
        .accessibilityHint("Opens the filter sheet")
    }
}
