//
//  SwimDetailSheet.swift
//  PMF
//

import SwiftUI

/// A past swim's bottom sheet (F7): read-only values, with a ⋯ menu in the top corner to edit or
/// delete the log. Editing turns the same sheet into the Log a swim layout, starting from the
/// saved values; saving or cancelling brings the details back. Deleting asks first.
struct SwimDetailSheet: View {
    let repository: MySwimsRepository
    /// Called after an edit is saved, so the list behind the sheet reloads.
    let onChanged: () async -> Void
    /// Deletes the swim and reloads the list. Returns true when it was deleted.
    let onDelete: (UUID) async -> Bool

    @State private var session: SwimSession
    @State private var isEditing = false
    @State private var pendingDelete: PendingDelete?
    @State private var isDeleting = false
    @State private var detent: PresentationDetent = .medium
    @Environment(\.dismiss) private var dismiss

    init(
        session: SwimSession,
        repository: MySwimsRepository,
        onChanged: @escaping () async -> Void,
        onDelete: @escaping (UUID) async -> Bool
    ) {
        self.repository = repository
        self.onChanged = onChanged
        self.onDelete = onDelete
        _session = State(initialValue: session)
    }

    var body: some View {
        NavigationStack {
            if isEditing {
                LogSwimView(
                    repository: repository,
                    editing: session,
                    onCancel: { isEditing = false },
                    onSaved: { saved in
                        session = saved
                        await onChanged()
                        isEditing = false
                    }
                )
            } else {
                details
            }
        }
        .presentationDetents([.medium, .large], selection: $detent)
        .presentationDragIndicator(.visible)
        .onChange(of: isEditing) { _, editing in
            // The form needs the room.
            if editing { detent = .large }
        }
        .deleteConfirmation($pendingDelete) { _ in
            Task { await delete() }
        }
    }

    // MARK: Details

    private var details: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PMFSpacing.l) {
                headerCard
                totalsCard
                workoutCard
                if let notes = session.notes, !notes.isEmpty {
                    notesCard(notes)
                }
            }
            .padding(PMFSpacing.l)
        }
        .navigationTitle("Swim")
        .navigationBarTitleDisplayMode(.inline)
        .pmfScreenBackground()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Edit", systemImage: "pencil") { isEditing = true }
                    Button("Delete", systemImage: "trash", role: .destructive) {
                        pendingDelete = PendingDelete(id: session.id, noun: "swim")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.body.weight(.semibold))
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .disabled(isDeleting)
                .accessibilityLabel("More options")
            }
        }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.xs) {
            HStack(alignment: .firstTextBaseline) {
                Text(session.startedAt.formatted(.dateTime.weekday(.wide).month(.wide).day().year()))
                    .font(PMFFont.headline)
                    .foregroundStyle(PMFColor.text)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: PMFSpacing.s)
                if session.source == .appleHealth {
                    PMFChip(text: "Apple Health")
                }
            }
            Text(session.startedAt.formatted(date: .omitted, time: .shortened))
                .font(PMFFont.body)
                .foregroundStyle(PMFColor.textSecondary)
            if let pool = session.location?.displayName {
                Text(pool)
                    .font(PMFFont.body)
                    .foregroundStyle(PMFColor.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pmfCard(padding: PMFSpacing.l)
    }

    private var totalsCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Totals").pmfEyebrow()
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.totalMetres > 0 ? SwimTimeText.metres(session.totalMetres) : "–")
                        .font(PMFFont.metric)
                        .foregroundStyle(PMFColor.text)
                    Text("Distance")
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(session.totalSeconds > 0 ? SwimTimeText.summary(session.totalSeconds) : "–")
                        .font(PMFFont.metric)
                        .foregroundStyle(PMFColor.text)
                    Text("Time")
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .pmfCard(padding: PMFSpacing.l)
    }

    private var workoutCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Workout").pmfEyebrow()
            ExpandedWorkout(session: session)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pmfCard(padding: PMFSpacing.l)
    }

    private func notesCard(_ notes: String) -> some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Notes").pmfEyebrow()
            Text(notes)
                .font(PMFFont.body)
                .foregroundStyle(PMFColor.text)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pmfCard(padding: PMFSpacing.l)
    }

    // MARK: Deleting

    private func delete() async {
        isDeleting = true
        let deleted = await onDelete(session.id)
        isDeleting = false
        if deleted { dismiss() }
    }
}

#Preview("Manual swim") {
    Color.clear.sheet(isPresented: .constant(true)) {
        SwimDetailSheet(
            session: SwimSession(
                startedAt: .now,
                location: .other(name: "Hotel pool (test)"),
                notes: "Felt strong.",
                items: [
                    .exercise(SwimExercise(stroke: .frontCrawl, metres: 400, durationSeconds: 480, restSeconds: 60, repeatCount: 2)),
                    .set(SwimSet(rounds: 2, items: [
                        .exercise(SwimExercise(stroke: .kick, metres: 50, durationSeconds: 70)),
                        .rest(SwimRest(seconds: 20)),
                    ])),
                ]
            ),
            repository: APIMySwimsRepository(client: .fixtures(.regular)),
            onChanged: {},
            onDelete: { _ in true }
        )
    }
}

#Preview("Apple Health swim") {
    Color.clear.sheet(isPresented: .constant(true)) {
        SwimDetailSheet(
            session: SwimSession(
                startedAt: .now,
                items: [.exercise(SwimExercise(stroke: .mixed, metres: 1200, durationSeconds: 1_680))],
                source: .appleHealth
            ),
            repository: APIMySwimsRepository(client: .fixtures(.regular)),
            onChanged: {},
            onDelete: { _ in true }
        )
    }
}
