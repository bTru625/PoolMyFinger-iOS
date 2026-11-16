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
                    locationTypeSection
                    daySection
                    timeSection
                    boroughSection
                }
                .transition(.opacity)
            }
        }
        .padding(.horizontal, PMFSpacing.l)
    }

    // MARK: Header

    private var titleRow: some View {
        HStack {
            Text("Filters")
                .font(PMFFont.headline)
                .foregroundStyle(PMFColor.text)
            Spacer()
            Button("Clear all") { viewModel.filter.clearAll() }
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
                        viewModel.filter.remove(chip.removal)
                    } label: {
                        Label(chip.title, systemImage: "xmark")
                            .labelStyle(TrailingIconLabelStyle())
                            .font(PMFFont.chip)
                            .foregroundStyle(PMFColor.text)
                            .padding(.horizontal, PMFSpacing.m)
                            .padding(.vertical, PMFSpacing.s)
                            .background(PMFColor.accent2, in: Capsule())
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
            Text("Pools open right now with at least 30 minutes left, or starting within the next hour. Choosing a day or time turns this off.")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)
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
        section("Indoor or outdoor") {
            PMFFlowLayout {
                PMFFilterChip(title: "Indoor", isSelected: viewModel.filter.poolTypes.contains(.indoor)) {
                    toggle(.indoor, in: &viewModel.filter.poolTypes)
                }
                PMFFilterChip(title: "Outdoor", isSelected: viewModel.filter.poolTypes.contains(.outdoor)) {
                    toggle(.outdoor, in: &viewModel.filter.poolTypes)
                }
            }
            Text("Outdoor pools are seasonal.")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)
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

    private var timeSection: some View {
        section("Time") {
            Toggle("Only at certain times", isOn: Binding(
                get: { viewModel.filter.hasTimeRange },
                set: { viewModel.filter.setTimeRangeActive($0) }
            ))
            .tint(PMFColor.primary)

            if viewModel.filter.hasTimeRange {
                DatePicker("From", selection: startBinding, displayedComponents: .hourAndMinute)
                DatePicker("To", selection: endBinding, displayedComponents: .hourAndMinute)
                Toggle("Only slots fully inside my range", isOn: $viewModel.filter.requireFullyInside)
                    .tint(PMFColor.primary)
                Text(viewModel.filter.days.isEmpty
                     ? "With no day chosen, this looks at every day of the week."
                     : "Shows every slot that overlaps this range.")
                    .font(PMFFont.secondary)
                    .foregroundStyle(PMFColor.textSecondary)
            }
        }
    }

    private var boroughSection: some View {
        section("Neighbourhood") {
            PMFFlowLayout {
                ForEach(viewModel.availableBoroughs, id: \.self) { borough in
                    PMFFilterChip(title: borough, isSelected: viewModel.filter.boroughs.contains(borough)) {
                        toggle(borough, in: &viewModel.filter.boroughs)
                    }
                }
            }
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
