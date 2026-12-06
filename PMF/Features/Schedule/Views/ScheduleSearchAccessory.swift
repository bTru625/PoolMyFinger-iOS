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
            ScheduleFilterButton(viewModel: viewModel)
        }
    }
}

/// The filter button with its count badge. It sits in the search bar in both forms: the
/// accessory and the field above the keyboard, so it never disappears while typing.
struct ScheduleFilterButton: View {
    @Bindable var viewModel: ScheduleViewModel

    @State private var clearedCount = 0

    var body: some View {
        // Not a Button, so a long press can clear the filters while a tap still opens the sheet.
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
            .contentShape(Rectangle())
            .onTapGesture { viewModel.isFilterSheetPresented = true }
            .onLongPressGesture {
                guard viewModel.activeFilterCount > 0 else { return }
                viewModel.clearAllFilters()
                clearedCount += 1
            }
            .sensoryFeedback(.success, trigger: clearedCount)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { viewModel.isFilterSheetPresented = true }
            .accessibilityAction(named: "Clear filters") {
                guard viewModel.activeFilterCount > 0 else { return }
                viewModel.clearAllFilters()
            }
        .accessibilityLabel("Filters")
        .accessibilityValue(viewModel.activeFilterCount == 0 ? "None active" : "\(viewModel.activeFilterCount) active")
        .accessibilityHint("Opens the filter sheet")
    }
}
