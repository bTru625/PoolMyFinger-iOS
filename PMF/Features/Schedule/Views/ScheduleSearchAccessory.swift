//
//  ScheduleSearchAccessory.swift
//  PMF
//

import SwiftUI

/// The search bar for Swim Times, shown in the system's bottom accessory slot
/// above the tab bar (RootView installs it). The system supplies the glass
/// container, so this view is just the content.
struct ScheduleSearchAccessory: View {
    @Bindable var viewModel: ScheduleViewModel

    var body: some View {
        HStack(spacing: PMFSpacing.s) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(PMFColor.textSecondary)
            TextField("Search pools, addresses, boroughs", text: $viewModel.searchText)
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
            filterButton
        }
        .padding(.horizontal, PMFSpacing.l)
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
