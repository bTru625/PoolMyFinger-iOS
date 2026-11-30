//
//  PlanSwimView.swift
//  PMF
//

import SwiftUI

/// Plan a swim (S5), a full-height bottom sheet. Opened from a pressed slot (pool, date and
/// time preset), from Swim Times' "Plan a swim" button (nothing chosen yet), or to edit a
/// planned swim. From the top: pool, date (a calendar of the days the pool has free swim), that
/// day's free-swim times, the start and end time (the end can run on into sessions that join
/// on, 15 minutes apart or less), Repeat weekly, Google Calendar, and Plan.
/// Swim Buddies are invited once the swim exists (not built yet).
struct PlanSwimView: View {
    @State private var viewModel: PlanSwimViewModel
    let onSaved: @MainActor (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendarSettingsDestination) private var calendarSettings

    init(
        presentation: PlanSwimPresentation,
        repository: PlannerRepository = APIPlannerRepository(),
        onSaved: @escaping @MainActor (String) -> Void = { _ in }
    ) {
        _viewModel = State(initialValue: PlanSwimViewModel(presentation: presentation, repository: repository))
        self.onSaved = onSaved
    }

    var body: some View {
        NavigationStack(path: $viewModel.path) {
            content
                .navigationTitle(viewModel.isEditing ? "Edit swim" : "Plan a swim")
                .navigationBarTitleDisplayMode(.inline)
                .pmfScreenBackground()
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                }
                .safeAreaInset(edge: .bottom) { saveBar }
                .navigationDestination(for: PlanSwimViewModel.Route.self) { route in
                    switch route {
                    case .pickPool:
                        PoolChoiceList(viewModel: viewModel)
                    case .calendarSettings:
                        calendarSettings()
                    }
                }
        }
        .task { await viewModel.load() }
        .task(id: viewModel.conflictKey) { await viewModel.refreshConflicts() }
        .onChange(of: viewModel.path) { _, path in
            // Back from the Google Calendar page: its state may have changed.
            if path.isEmpty { Task { await viewModel.refreshConnection() } }
        }
    }

    // MARK: Layout

    @ViewBuilder
    private var content: some View {
        if !viewModel.hasLoaded {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let message = viewModel.loadError {
            ContentUnavailableView {
                Label("Couldn't load pools", systemImage: "wifi.exclamationmark")
            } description: {
                Text(message)
            }
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: PMFSpacing.l) {
                    VStack(spacing: 0) {
                        poolRow
                        Divider().overlay(PMFColor.separator)
                        dateRow
                    }
                    .pmfCard(padding: 0)

                    if viewModel.isShowingCalendar {
                        calendarCard
                    }

                    timesSection

                    if viewModel.slot != nil {
                        timeCard
                        breakWarning
                        if viewModel.canRepeat { repeatCard }
                        calendarRow
                        conflictWarning
                    }

                    if let message = viewModel.errorMessage {
                        warning(message, systemImage: "exclamationmark.circle")
                    }
                }
                .padding(PMFSpacing.l)
            }
        }
    }

    // MARK: Pool and date

    private var poolRow: some View {
        Button {
            viewModel.path.append(.pickPool)
        } label: {
            choiceRow(
                title: "Pool",
                value: viewModel.pool?.name ?? "Choose a pool",
                systemImage: "mappin.and.ellipse",
                isPlaceholder: viewModel.pool == nil,
                trailing: "chevron.right"
            )
        }
        .buttonStyle(.plain)
    }

    private var dateRow: some View {
        Button {
            withAnimation(.snappy) { viewModel.isShowingCalendar.toggle() }
        } label: {
            choiceRow(
                title: "Date",
                value: viewModel.date?.formatted(.dateTime.weekday(.wide).month(.wide).day()) ?? "Choose a date",
                systemImage: "calendar",
                isPlaceholder: viewModel.date == nil,
                trailing: viewModel.isShowingCalendar ? "chevron.up" : "chevron.down"
            )
        }
        .buttonStyle(.plain)
        .disabled(viewModel.pool == nil)
        .opacity(viewModel.pool == nil ? 0.5 : 1)
    }

    private func choiceRow(
        title: String, value: String, systemImage: String, isPlaceholder: Bool, trailing: String
    ) -> some View {
        HStack(spacing: PMFSpacing.m) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(PMFColor.primary)
                .frame(width: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(PMFFont.secondary)
                    .foregroundStyle(PMFColor.textSecondary)
                Text(value)
                    .font(PMFFont.body.weight(.semibold))
                    .foregroundStyle(isPlaceholder ? PMFColor.textSecondary : PMFColor.text)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: PMFSpacing.s)
            Image(systemName: trailing)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(PMFColor.primary)
                .accessibilityHidden(true)
        }
        .padding(PMFSpacing.l)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var calendarCard: some View {
        Group {
            if viewModel.isLoadingDates {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 200)
            } else {
                AvailableDatesCalendar(
                    availableDays: viewModel.availableDays,
                    selection: viewModel.date,
                    onSelect: { date in withAnimation(.snappy) { viewModel.chooseDate(date) } }
                )
            }
        }
        .pmfCard(padding: PMFSpacing.s)
    }

    // MARK: Free-swim times

    @ViewBuilder
    private var timesSection: some View {
        if let pool = viewModel.pool, let date = viewModel.date, !viewModel.isShowingCalendar {
            VStack(alignment: .leading, spacing: PMFSpacing.m) {
                Text("Free swim times")
                    .font(PMFFont.headline)
                    .foregroundStyle(PMFColor.text)
                    .accessibilityAddTraits(.isHeader)
                let choices = viewModel.slotChoices
                if viewModel.isLoadingDates {
                    ProgressView().frame(maxWidth: .infinity)
                } else if choices.isEmpty {
                    Text("No free swim at \(pool.name) on \(date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())).")
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                } else {
                    ForEach(Array(choices.enumerated()), id: \.element.id) { index, choice in
                        if index > 0, PlanSwimRules.joins(choices[index - 1].slot, choice.slot) {
                            joinConnector(from: choices[index - 1].slot, to: choice.slot)
                        }
                        Button {
                            withAnimation(.snappy) { viewModel.choose(choice.slot) }
                        } label: {
                            PMFSlotCard(
                                time: PMFTime.range(start: choice.slot.startMinutes, end: choice.slot.endMinutes),
                                audience: choice.slot.audience?.title,
                                status: choice.isPlanned ? .planned : (choice.hasEnded ? .ended : .none),
                                isSelected: choice.slot == viewModel.slot
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(!choice.isSelectable)
                    }
                }
            }
        }
    }

    /// Between two sessions that join up: the swim can run on from one into the next.
    private func joinConnector(from earlier: FreeSwimSlot, to later: FreeSwimSlot) -> some View {
        let gap = later.startMinutes - earlier.endMinutes
        return Label(gap == 0 ? "Continues" : "Continues · \(gap)-min break", systemImage: "arrow.down")
            .font(PMFFont.secondary)
            .foregroundStyle(PMFColor.textSecondary)
            .frame(maxWidth: .infinity)
            .accessibilityLabel(gap == 0 ? "The next session continues on" : "The next session continues after a \(gap)-minute break")
    }

    // MARK: Start and end, repeat, calendar

    private var timeCard: some View {
        VStack(spacing: 0) {
            timePicker("Start", selection: viewModel.startMinutes, options: viewModel.startOptions,
                       label: { PMFTime.string(fromMinutes: $0) }) {
                viewModel.setStart($0)
            }
            Divider().overlay(PMFColor.separator)
            timePicker("End", selection: viewModel.endMinutes, options: viewModel.endOptions,
                       label: { viewModel.endLabel($0) }) {
                viewModel.setEnd($0)
            }
        }
        .pmfCard(padding: 0)
    }

    /// A joined swim that spans a gap: the pool lists a break between the sessions.
    @ViewBuilder
    private var breakWarning: some View {
        let minutes = viewModel.breakMinutes
        if minutes > 0 {
            warning("Includes a \(minutes)-min break between sessions.", systemImage: "clock.badge.exclamationmark")
        }
    }

    /// A pop-up button of times in 5-minute steps inside the chosen slot (the end can run on
    /// into joined sessions).
    private func timePicker(
        _ title: String, selection: Int, options: [Int], label: @escaping (Int) -> String,
        onChange: @escaping (Int) -> Void
    ) -> some View {
        HStack {
            Text(title)
                .font(PMFFont.body)
                .foregroundStyle(PMFColor.text)
            Spacer()
            Picker(title, selection: Binding(get: { selection }, set: onChange)) {
                ForEach(options, id: \.self) { minutes in
                    Text(label(minutes)).tag(minutes)
                }
            }
            .pickerStyle(.menu)
            .tint(PMFColor.primary)
            .labelsHidden()
        }
        .padding(.horizontal, PMFSpacing.l)
        .padding(.vertical, PMFSpacing.s)
    }

    private var repeatCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.xs) {
            Toggle("Repeat weekly", isOn: $viewModel.repeatsWeekly)
                .font(PMFFont.body)
                .foregroundStyle(PMFColor.text)
                .tint(PMFColor.primary)
            if viewModel.repeatsWeekly, let summary = viewModel.repeatSummary {
                Text(summary)
                    .font(PMFFont.secondary)
                    .foregroundStyle(PMFColor.textSecondary)
                if let shortened = viewModel.shortenedSummary {
                    Label(shortened, systemImage: "exclamationmark.triangle")
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                }
            }
        }
        .pmfCard(padding: PMFSpacing.l)
    }

    /// Every planned swim goes into the Pool My Finger calendar while Google Calendar is
    /// connected (decided 2026-11-29), so this is a status row, not a toggle. Changing it is in
    /// Profile > Google Calendar, pushed here too.
    private var calendarRow: some View {
        Button {
            viewModel.path.append(.calendarSettings)
        } label: {
            HStack(spacing: PMFSpacing.m) {
                Image(systemName: calendarIcon)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(PMFColor.primary)
                    .frame(width: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(calendarTitle)
                        .font(PMFFont.body)
                        .foregroundStyle(PMFColor.text)
                    if let connection = viewModel.connection, connection.status == .active {
                        Text(connection.accountEmail)
                            .font(PMFFont.secondary)
                            .foregroundStyle(PMFColor.textSecondary)
                    }
                }
                Spacer(minLength: PMFSpacing.s)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(PMFColor.primary)
                    .accessibilityHidden(true)
            }
            .padding(PMFSpacing.l)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pmfCard(padding: 0)
    }

    private var calendarTitle: String {
        switch viewModel.connection?.status {
        case .active: "Adds to your Google Calendar"
        case .needsReconnect: "Reconnect Google Calendar"
        case nil: "Connect Google Calendar"
        }
    }

    private var calendarIcon: String {
        viewModel.connection?.status == .active ? "calendar.badge.checkmark" : "calendar.badge.plus"
    }

    @ViewBuilder
    private var conflictWarning: some View {
        let conflicts = viewModel.conflicts
        if !conflicts.isEmpty {
            let shown = conflicts.prefix(3).map {
                $0.start.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
            }
            let more = conflicts.count > 3 ? " and \(conflicts.count - 3) more" : ""
            warning(
                "Something in your calendar overlaps: \(shown.joined(separator: ", "))\(more).",
                systemImage: "calendar.badge.exclamationmark"
            )
        }
    }

    /// Warnings use the brown `accent2` (reserved for warnings and errors).
    private func warning(_ text: String, systemImage: String) -> some View {
        Label(text, systemImage: systemImage)
            .font(PMFFont.secondary)
            .foregroundStyle(PMFColor.text)
            .padding(PMFSpacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(PMFColor.accent2, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
    }

    // MARK: Save

    private var saveBar: some View {
        Button {
            Task {
                if let message = await viewModel.save() {
                    onSaved(message)
                    dismiss()
                }
            }
        } label: {
            if viewModel.isSaving {
                ProgressView().tint(PMFColor.onPrimary)
            } else {
                Text(viewModel.saveTitle)
            }
        }
        .buttonStyle(.pmfPrimary)
        .disabled(!viewModel.canSave)
        .opacity(viewModel.canSave || viewModel.isSaving ? 1 : 0.5)
        .padding(.horizontal, PMFSpacing.l)
        .padding(.vertical, PMFSpacing.s)
        .background(PMFColor.background.opacity(0.95))
    }
}

#Preview("From a slot") {
    let pool = PMFFixtures.pools()[0]
    PlanSwimView(presentation: .new(PlanSwimRequest(
        pool: pool,
        slot: pool.slots[0],
        date: Calendar.current.startOfDay(for: Date())
    )))
}

#Preview("Nothing chosen") {
    PlanSwimView(presentation: .new())
}

#Preview("No Google Calendar") {
    PlanSwimView(
        presentation: .new(),
        repository: APIPlannerRepository(client: .fixtures(.newUser), calendarService: APICalendarService(client: .fixtures(.newUser)))
    )
}

#Preview("Edit") {
    PlanSwimView(presentation: .edit(ScheduledSwim(
        id: WireID.uuid(502, .scheduledSwim),
        poolID: CatalogMapping.appPoolID(2),
        poolName: "Piscine Test Plateau",
        startsAt: Calendar.current.date(byAdding: .day, value: 2, to: .now) ?? .now,
        endsAt: Calendar.current.date(byAdding: .hour, value: 49, to: .now) ?? .now,
        slotID: 9063
    )))
}
