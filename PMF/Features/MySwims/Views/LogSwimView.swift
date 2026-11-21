//
//  LogSwimView.swift
//  PMF
//

import SwiftUI

/// Log a swim (F5). Pushed inside the My Swims NavigationStack from the "Log a swim" button.
/// From the top: planned swim pull-down (blank by default), one card with the date, start time
/// and pool, the workout (Quick Log sheet, or Manually Log pushing the Log Workout view), read-only
/// totals, notes, then Save.
struct LogSwimView: View {
    let onSaved: () async -> Void

    @State private var viewModel: LogSwimViewModel
    @AppStorage(PostalCode.storageKey) private var savedPostalCode = ""
    @Environment(\.dismiss) private var dismiss

    @State private var isQuickLogging = false
    @State private var isLoggingWorkout = false
    @State private var isPickingPool = false

    init(
        repository: MySwimsRepository,
        locator: PostalCodeLocator = MapKitPostalCodeLocator(),
        onSaved: @escaping () async -> Void = {}
    ) {
        self.onSaved = onSaved
        _viewModel = State(initialValue: LogSwimViewModel(repository: repository, locator: locator))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PMFSpacing.l) {
                plannedSwimCard
                whenAndPoolCard
                workoutCard
                totalsCard
                notesCard
                saveSection
            }
            .padding(PMFSpacing.l)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Log a swim")
        .navigationBarTitleDisplayMode(.inline)
        .pmfScreenBackground()
        .task {
            guard !viewModel.hasLoaded else { return }
            await viewModel.load(postalCode: savedPostalCode)
        }
        .sheet(isPresented: $isQuickLogging) {
            QuickLogSheet { viewModel.quickLog($0) }
        }
        .navigationDestination(isPresented: $isLoggingWorkout) {
            LogWorkoutView(items: viewModel.items) { viewModel.setWorkout($0) }
        }
        .sheet(isPresented: $isPickingPool) {
            PoolPickerSheet(
                list: { viewModel.poolPickerList(query: $0) },
                selection: viewModel.location,
                onPickPool: { viewModel.pickPool($0) },
                onPickOther: { viewModel.pickOtherPool() },
                onClear: { viewModel.clearPool() }
            )
        }
    }

    // MARK: Planned swim

    private var plannedSwimCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Pre-Planned Swim").pmfEyebrow()
            Menu {
                Picker("Planned swim", selection: $viewModel.plannedSwimID) {
                    Text("None").tag(UUID?.none)
                    ForEach(viewModel.loggablePlannedSwims) { swim in
                        Text(plannedSwimText(swim)).tag(UUID?.some(swim.id))
                    }
                }
            } label: {
                menuLabel(viewModel.plannedSwim.map { plannedSwimText($0) } ?? " - ")
            }
            .disabled(viewModel.loggablePlannedSwims.isEmpty)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pmfCard(padding: PMFSpacing.l)
    }

    private func plannedSwimText(_ swim: ScheduledSwim) -> String {
        let day = swim.startsAt.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        let time = swim.startsAt.formatted(date: .omitted, time: .shortened)
        return "\(day), \(time) · \(swim.poolName)"
    }

    // MARK: Date, start time and pool

    private var whenAndPoolCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            // Text("When").pmfEyebrow()
            DatePicker(
                "Date",
                selection: $viewModel.startedAt,
                in: ...viewModel.latestStart,
                displayedComponents: .date
            )
            .font(PMFFont.body)
            .foregroundStyle(PMFColor.text)
            .tint(PMFColor.primary)

            DatePicker(
                "Start time",
                selection: $viewModel.startedAt,
                in: ...viewModel.latestStart,
                displayedComponents: .hourAndMinute
            )
            .font(PMFFont.body)
            .foregroundStyle(PMFColor.text)
            .tint(PMFColor.primary)

            //Text("Pool").pmfEyebrow()
            Button {
                isPickingPool = true
            } label: {
                menuLabel(viewModel.location?.displayName ?? "No pool")
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the pool list")

            if viewModel.isOtherPool {
                TextField("Pool name (optional)", text: $viewModel.otherPoolName)
                    .font(PMFFont.body)
                    .padding(PMFSpacing.m)
                    .background(PMFColor.tint, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
            }
/*
            HStack {
                Text("Pool length")
                    .font(PMFFont.body)
                    .foregroundStyle(PMFColor.text)
                Spacer()
                Menu {
                    Picker("Pool length", selection: $viewModel.poolLengthMetres) {
                        ForEach(LogSwimViewModel.poolLengths, id: \.self) { length in
                            Text("\(length) m pool").tag(length)
                        }
                    }
                } label: {
                    PMFChip(text: "\(viewModel.poolLengthMetres) m pool")
                }
                .accessibilityLabel("Pool length, \(viewModel.poolLengthMetres) metres")
            }
 */
        }
        .pmfCard(padding: PMFSpacing.l)
    }

    // MARK: Workout

    /// The workout so far (tap it to change it in Log Workout), then Quick Log (only before
    /// anything is logged) and Manually Log.
    private var workoutCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Log Workout").pmfEyebrow()

            ForEach(viewModel.items) { item in
                Button {
                    isLoggingWorkout = true
                } label: {
                    WorkoutItemSummary(item: item)
                        .padding(PMFSpacing.m)
                        .background(PMFColor.tint, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens Log Workout")
            }

            HStack(spacing: PMFSpacing.m) {
                if viewModel.canQuickLog {
                    Button("Quick Log") { isQuickLogging = true }
                        .buttonStyle(.pmfSecondary)
                }
                Button("Manually Log") { isLoggingWorkout = true }
                    .buttonStyle(.pmfSecondary)
            }
        }
        .pmfCard(padding: PMFSpacing.l)
    }

    // MARK: Totals

    /// Read only: distance and time (exercise times plus counted rest).
    private var totalsCard: some View {
        let draft = viewModel.draft
        return VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Totals").pmfEyebrow()
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(SwimTimeText.metres(draft.totalMetres))
                        .font(PMFFont.metric)
                        .foregroundStyle(PMFColor.text)
                    Text("Distance")
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(SwimTimeText.summary(draft.totalSeconds))
                        .font(PMFFont.metric)
                        .foregroundStyle(PMFColor.text)
                    Text("Time")
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .pmfCard(padding: PMFSpacing.l)
    }

    // MARK: Notes and save

    private var notesCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Notes").pmfEyebrow()
            TextField("How did it go? (optional)", text: $viewModel.notes, axis: .vertical)
                .lineLimit(3...6)
                .font(PMFFont.body)
                .padding(PMFSpacing.m)
                .background(PMFColor.tint, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
        }
        .pmfCard(padding: PMFSpacing.l)
    }

    private var saveSection: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.s) {
            if let message = viewModel.errorMessage {
                Text(message)
                    .font(PMFFont.secondary)
                    .foregroundStyle(Color.red)
            }
            Button(viewModel.isSaving ? "Saving…" : "Save swim") {
                Task {
                    if await viewModel.save() {
                        await onSaved()
                        dismiss()
                    }
                }
            }
            .buttonStyle(.pmfPrimary)
            .disabled(!viewModel.canSave)
        }
    }

    // MARK: Pieces

    /// A full-width field that opens a menu or a sheet.
    private func menuLabel(_ text: String) -> some View {
        HStack {
            Text(text)
                .font(PMFFont.body)
                .foregroundStyle(PMFColor.text)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Spacer(minLength: PMFSpacing.s)
            Image(systemName: "chevron.up.chevron.down")
                .font(.caption.weight(.semibold))
                .foregroundStyle(PMFColor.textSecondary)
                .accessibilityHidden(true)
        }
        .padding(PMFSpacing.m)
        .background(PMFColor.tint, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
        .contentShape(Rectangle())
    }
}

#Preview("Regular") {
    NavigationStack {
        LogSwimView(
            repository: SampleMySwimsRepository(),
            locator: FixedPostalCodeLocator(fixedLocation: nil)
        )
    }
}

#Preview("New swimmer") {
    NavigationStack {
        LogSwimView(
            repository: SampleMySwimsRepository(scenario: .empty),
            locator: FixedPostalCodeLocator(fixedLocation: nil)
        )
    }
}
