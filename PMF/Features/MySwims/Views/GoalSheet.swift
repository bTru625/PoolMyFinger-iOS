//
//  GoalSheet.swift
//  PMF
//

import SwiftUI

/// The set / edit goal bottom sheet (F4). Opened from Home ("Set myself a goal") and Profile
/// ("Add Goal" / "Edit My Goal") through `GoalSheetDestination`. Pick a type, set the amount on
/// the wheels, then Save; when editing, the quick raise buttons raise the goal and save in one
/// tap. Closes on save. Reads and saves through the `GoalStore` in the environment.
struct GoalSheet: View {
    @Environment(GoalStore.self) private var goals: GoalStore?

    var body: some View {
        GoalSheetContent(viewModel: GoalSheetViewModel(existing: goals?.goal)) { goal in
            try await goals?.save(goal)
        }
    }
}

private struct GoalSheetContent: View {
    @State private var viewModel: GoalSheetViewModel
    let store: (WeeklyGoal) async throws -> Void

    @Environment(\.dismiss) private var dismiss
    /// The sheet is as tall as its content (it changes when the raise buttons come and go).
    @State private var contentHeight: CGFloat = 480
    /// Space under the content for the home indicator, when the sheet reaches the screen edge.
    @State private var bottomInset: CGFloat = 0

    init(viewModel: GoalSheetViewModel, store: @escaping (WeeklyGoal) async throws -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.store = store
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.l) {
            Text(viewModel.title)
                .font(PMFFont.headline)
                .foregroundStyle(PMFColor.text)
                .accessibilityAddTraits(.isHeader)

            Picker("Goal type", selection: $viewModel.kind) {
                ForEach(GoalSheetViewModel.kinds, id: \.self) { kind in
                    Text(kind.title).tag(kind)
                }
            }
            .pickerStyle(.segmented)
            .disabled(viewModel.isBusy)

            VStack(spacing: PMFSpacing.xs) {
                wheels
                    .disabled(viewModel.isBusy)
                Text("per week")
                    .font(PMFFont.secondary)
                    .foregroundStyle(PMFColor.textSecondary)
                    .frame(maxWidth: .infinity)
            }

            if !viewModel.quickRaises.isEmpty {
                quickRaiseRow
            }

            if let message = viewModel.errorMessage {
                Text(message)
                    .font(PMFFont.secondary)
                    .foregroundStyle(Color.red)
            }

            Button(viewModel.isBusy ? "Saving…" : viewModel.saveTitle) {
                Task {
                    if await viewModel.save(with: store) { dismiss() }
                }
            }
            .buttonStyle(.pmfPrimary)
            .disabled(viewModel.isBusy)
            .accessibilityHint("Sets your goal to \(viewModel.draft.summary)")
        }
        .padding(.horizontal, PMFSpacing.l)
        .padding(.top, PMFSpacing.xl)
        .padding(.bottom, PMFSpacing.l)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        .frame(maxHeight: .infinity, alignment: .top)
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { bottomInset = $0 }
        .presentationDetents([.height(contentHeight + bottomInset)])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(viewModel.isBusy)
        .animation(.default, value: viewModel.quickRaises.isEmpty)
    }

    // MARK: Wheels

    @ViewBuilder
    private var wheels: some View {
        HStack(spacing: 0) {
            switch viewModel.kind {
            case .swims:
                wheel("Swims", selection: $viewModel.swims, options: viewModel.swimOptions) {
                    $0 == 1 ? "1 swim" : "\($0) swims"
                }
            case .duration:
                wheel("Hours", selection: $viewModel.hours, options: viewModel.hourOptions) {
                    $0 == 1 ? "1 hr" : "\($0) hrs"
                }
                wheel("Minutes", selection: $viewModel.minutes, options: viewModel.minuteOptions) {
                    "\($0) min"
                }
            case .distance:
                wheel("Kilometres", selection: $viewModel.kilometres, options: viewModel.kilometreOptions) {
                    "\($0) km"
                }
                wheel("Metres", selection: $viewModel.hundredMetres, options: viewModel.hundredMetreOptions) {
                    "\($0 * 100) m"
                }
            }
        }
        .frame(height: 180)
    }

    private func wheel(
        _ label: String,
        selection: Binding<Int>,
        options: [Int],
        text: @escaping (Int) -> String
    ) -> some View {
        Picker(label, selection: selection) {
            ForEach(options, id: \.self) { value in
                Text(text(value)).tag(value)
            }
        }
        .pickerStyle(.wheel)
        .frame(maxWidth: .infinity)
        // Side-by-side wheels otherwise steal each other's touches.
        .clipped()
    }

    // MARK: Quick raise

    private var quickRaiseRow: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.s) {
            Text("Quick raise").pmfEyebrow()
            HStack(spacing: PMFSpacing.m) {
                ForEach(viewModel.quickRaises) { raise in
                    Button(raise.label) {
                        Task {
                            if await viewModel.raise(raise, with: store) { dismiss() }
                        }
                    }
                    .buttonStyle(.pmfSecondary)
                    .disabled(viewModel.isBusy)
                    .accessibilityHint("Raises your goal to \(raise.goal.summary) and saves it")
                }
            }
        }
        .transition(.opacity)
    }
}

#Preview("Edit (5 swims)") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            GoalSheetContent(viewModel: GoalSheetViewModel(existing: WeeklyGoal(kind: .swims, target: 5))) { _ in
                try await Task.sleep(for: .milliseconds(250))
            }
        }
}

#Preview("Edit (2.5 km)") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            GoalSheetContent(viewModel: GoalSheetViewModel(existing: WeeklyGoal(kind: .distance, target: 2_500))) { _ in }
        }
}

#Preview("Set first goal") {
    Color.clear
        .sheet(isPresented: .constant(true)) { GoalSheet() }
        .environment(GoalStore(repository: APIGoalRepository(client: .fixtures(.noGoal))))
}
