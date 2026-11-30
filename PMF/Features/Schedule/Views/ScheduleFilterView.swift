//
//  ScheduleFilterView.swift
//  PMF
//
//  Created by Brett Trudel on 2026-11-09.
//

import SwiftUI

/// The filter options shown inside the Swim Times filter sheet (`ScheduleFilterSheet`).
/// `.mini` shows the first two groups (Swim now, swimmer type); `.full` shows everything.
/// The sheet owns the container, grabber, detents and "Show N results" button.
struct ScheduleFilterView: View {
    enum Mode { case mini, full }

    @Bindable var viewModel: ScheduleViewModel
    var mode: Mode = .full
    /// Postal code saved in Preferences (P3); pre-fills the "Near a postal code" field.
    @AppStorage(PostalCode.storageKey) private var savedPostalCode = ""

    private var calendar: Calendar { .current }

    var body: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.xl) {
            if mode == .full {
                Group {
                    titleRow
                    activeChips
                }
                .transition(.opacity)
            }
            swimNowSection
            swimmerTypeSection
            if mode == .full {
                Group {
                    if viewModel.showsPoolTypeFilter { locationTypeSection }
                    daySection
                    timeSection
                    postalCodeSection
                    boroughSection
                }
                .transition(.opacity)
            }
        }
        .padding(.horizontal, PMFSpacing.l)
        .onAppear { viewModel.autofillPostalCode(from: savedPostalCode) }
    }

    // MARK: Header

    private var titleRow: some View {
        HStack {
            Text("Filters")
                .font(PMFFont.headline)
                .foregroundStyle(PMFColor.text)
            Spacer()
            Button("Clear all") { viewModel.clearAllFilters() }
                .font(PMFFont.chip)
                .disabled(!viewModel.filter.isActive)
        }
    }

    @ViewBuilder
    private var activeChips: some View {
        let chips = viewModel.filter.chips()
        if !chips.isEmpty {
            PMFFlowLayout {
                ForEach(chips) { chip in
                    Button {
                        viewModel.remove(chip.removal)
                    } label: {
                        Label(chip.title, systemImage: "xmark")
                            .labelStyle(TrailingIconLabelStyle())
                            .font(PMFFont.chip)
                            .foregroundStyle(PMFColor.onHighlight)
                            .padding(.horizontal, PMFSpacing.m)
                            .padding(.vertical, PMFSpacing.s)
                            .background(PMFColor.highlight, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove filter: \(chip.title)")
                }
            }
        }
    }

    // MARK: Sections

    private var swimNowSection: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.s) {
            Toggle("Swim now", isOn: Binding(
                get: { viewModel.filter.swimNow },
                set: { viewModel.filter.setSwimNow($0) }
            ))
            .font(.headline)
            .tint(PMFColor.primary)
            // The explainer under the toggle was removed; kept for reference:
            // "Pools open right now with at least 30 minutes left, or starting within the next hour.
            //  Choosing a day or time turns this off."
        }
        .pmfCard(padding: PMFSpacing.l)
    }

    private var swimmerTypeSection: some View {
        section("Swimmer type", trailing: {
            if !viewModel.filter.swimmerTypes.isEmpty {
                Button("Clear") { viewModel.filter.swimmerTypes = [] }
                    .font(PMFFont.chip)
            }
        }) {
            PMFFlowLayout {
                ForEach(SwimmerType.allCases, id: \.self) { type in
                    PMFFilterChip(title: type.title, isSelected: viewModel.filter.swimmerTypes.contains(type)) {
                        toggle(type, in: &viewModel.filter.swimmerTypes)
                    }
                }
            }
        }
    }

    private var locationTypeSection: some View {
        section("Pool Type") {
            PMFFlowLayout {
                PMFFilterChip(title: "Indoor", isSelected: viewModel.filter.poolTypes.contains(.indoor)) {
                    toggle(.indoor, in: &viewModel.filter.poolTypes)
                }
                PMFFilterChip(title: "Outdoor", isSelected: viewModel.filter.poolTypes.contains(.outdoor)) {
                    toggle(.outdoor, in: &viewModel.filter.poolTypes)
                }
            }
        }
    }

    private var daySection: some View {
        let today = calendar.component(.weekday, from: Date())
        let tomorrow = today % 7 + 1
        return section("Day") {
            PMFFlowLayout {
                PMFFilterChip(title: "Today", isSelected: viewModel.filter.days == [today]) {
                    viewModel.filter.setOnlyDay(today)
                }
                PMFFilterChip(title: "Tomorrow", isSelected: viewModel.filter.days == [tomorrow]) {
                    viewModel.filter.setOnlyDay(tomorrow)
                }
            }
            PMFFlowLayout {
                ForEach(ScheduleFilter.weekOrder, id: \.self) { day in
                    PMFFilterChip(
                        title: calendar.shortWeekdaySymbols[day - 1],
                        isSelected: viewModel.filter.days.contains(day)
                    ) {
                        viewModel.filter.toggleDay(day)
                    }
                }
            }
        }
    }

    /// Its own card, no title: the toggle is the heading, and the options open inside the card.
    private var timeSection: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Toggle("Only at certain times", isOn: Binding(
                get: { viewModel.filter.hasTimeRange },
                set: { viewModel.filter.setTimeRangeActive($0) }
            ))
            .font(.headline)
            .tint(PMFColor.primary)

            if viewModel.filter.hasTimeRange {
                DatePicker("From", selection: startBinding, displayedComponents: .hourAndMinute)
                DatePicker("To", selection: endBinding, displayedComponents: .hourAndMinute)
                Toggle("Only slots fully inside my range", isOn: $viewModel.filter.requireFullyInside)
                    .tint(PMFColor.primary)
            }
        }
        .pmfCard(padding: PMFSpacing.l)
    }

    /// Not saved anywhere: the code lives in the view model for this session only. Saving a
    /// postal code is done in Profile > Preferences; this field just starts from that value.
    private var postalCodeSection: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Toggle("Near a Postal Code", isOn: Binding(
                get: { viewModel.useNearPostalCode },
                set: { viewModel.setUseNearPostalCode($0) }
            ))
            .font(.headline)
            .tint(PMFColor.primary)

            TextField("e.g. H2X 1Y4", text: Binding(
                get: { viewModel.postalCodeDraft },
                set: { viewModel.setPostalCodeDraft($0) }
            ))
            .textInputAutocapitalization(.characters)
            .autocorrectionDisabled()
            .textContentType(.postalCode)
            .padding(PMFSpacing.m)
            .background(PMFColor.tint, in: RoundedRectangle(cornerRadius: PMFRadius.chip))
            .accessibilityLabel("Postal code")
        }
    }

    /// A pull-down menu where every item is a checkmark (not a radio button), so several
    /// neighbourhoods can be picked. The menu stays open between taps.
    private var boroughSection: some View {
        section("Neighbourhood", trailing: {
            if !viewModel.filter.boroughs.isEmpty {
                Button("Clear") { viewModel.filter.boroughs = [] }
                    .font(PMFFont.chip)
            }
        }) {
            Menu {
                ForEach(viewModel.availableBoroughs, id: \.self) { borough in
                    Toggle(borough, isOn: Binding(
                        get: { viewModel.filter.boroughs.contains(borough) },
                        set: { isOn in
                            if isOn { viewModel.filter.boroughs.insert(borough) }
                            else { viewModel.filter.boroughs.remove(borough) }
                        }
                    ))
                }
            } label: {
                HStack {
                    Text(boroughMenuTitle)
                        .foregroundStyle(viewModel.filter.boroughs.isEmpty ? PMFColor.textSecondary : PMFColor.text)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(PMFColor.primary)
                }
                .padding(PMFSpacing.m)
                .background(PMFColor.tint, in: RoundedRectangle(cornerRadius: PMFRadius.chip))
            }
            .menuActionDismissBehavior(.disabled)
            .accessibilityLabel("Neighbourhood")
            .accessibilityValue(boroughMenuTitle)
        }
    }

    private var boroughMenuTitle: String {
        let selected = viewModel.filter.boroughs
        switch selected.count {
        case 0: return "Any neighbourhood"
        case 1: return selected.first ?? ""
        default: return "\(selected.count) neighbourhoods"
        }
    }

    // MARK: Helpers

    private func section<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        section(title, trailing: { EmptyView() }, content: content)
    }

    private func section<Content: View, Trailing: View>(
        _ title: String,
        @ViewBuilder trailing: () -> Trailing,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            HStack {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(PMFColor.text)
                Spacer()
                trailing()
            }
            content()
        }
    }

    private func toggle<T: Hashable>(_ value: T, in set: inout Set<T>) {
        if set.contains(value) { set.remove(value) } else { set.insert(value) }
    }

    private var startBinding: Binding<Date> {
        Binding(
            get: { date(fromMinutes: viewModel.filter.timeStartMinutes ?? ScheduleFilter.defaultTimeStart) },
            set: {
                viewModel.filter.setTime(
                    start: minutes(from: $0),
                    end: viewModel.filter.timeEndMinutes ?? ScheduleFilter.defaultTimeEnd
                )
            }
        )
    }

    private var endBinding: Binding<Date> {
        Binding(
            get: { date(fromMinutes: viewModel.filter.timeEndMinutes ?? ScheduleFilter.defaultTimeEnd) },
            set: {
                viewModel.filter.setTime(
                    start: viewModel.filter.timeStartMinutes ?? ScheduleFilter.defaultTimeStart,
                    end: minutes(from: $0)
                )
            }
        )
    }

    private func date(fromMinutes minutes: Int) -> Date {
        calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date()
    }

    private func minutes(from date: Date) -> Int {
        calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
    }
}

/// Text first, icon after: used for removable chips.
private struct TrailingIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: PMFSpacing.xs) {
            configuration.title
            configuration.icon.font(.caption.weight(.bold))
        }
    }
}

#Preview("Full") {
    ScheduleFilterView(viewModel: ScheduleViewModel(), mode: .full)
}

#Preview("Mini") {
    ScheduleFilterView(viewModel: ScheduleViewModel(), mode: .mini)
}
