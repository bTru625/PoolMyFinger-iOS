//
//  MySwimsView.swift
//  PMF
//

import SwiftUI

/// My Swims tab (F1, signed in only): a left-aligned large "My Swim History" title (no nav bar). From the top: the past swims one week at a
/// time (arrows or swipe between weeks; tapping one opens its details in a bottom sheet, with
/// edit and delete in its ⋯ menu), the accent "Connect Apple Health" card (until connected), the
/// graphs card (time and distance by week and by month; hidden until something is logged), and
/// the accomplishments card last. "Log a swim" is in the tab bar's bottom accessory (RootView).
struct MySwimsView: View {
    @Bindable var viewModel: MySwimsViewModel
    /// Start of the week the Past swims list shows; nil means the newest week.
    @State private var selectedWeek: Date?
    /// Which way the last week change went, so the new week slides in from that side.
    @State private var movedForward = false
    @State private var isConnectingHealth = false
    @State private var isHidingConnectHealth = false
    @AppStorage(MySwimsPreferences.showsConnectHealthKey) private var showsConnectHealth = true
    @Environment(AppleHealthLink.self) private var appleHealth: AppleHealthLink?
    @Environment(\.appleHealthDestination) private var appleHealthDestination

    var body: some View {
        NavigationStack(path: $viewModel.navigationPath) {
            ScrollView {
                let now = Date()
                VStack(alignment: .leading, spacing: PMFSpacing.l) {
                    Text("My Swim History")
                        .font(PMFFont.screenTitle)
                        .foregroundStyle(PMFColor.text)
                        .accessibilityAddTraits(.isHeader)
                    if appleHealth?.isConnected == false, showsConnectHealth {
                        connectHealthCard
                    }
                    pastSwims
                    if viewModel.hasSwims {
                        SwimProgressView(viewModel: viewModel, now: now)
                    }
                    SwimAccomplishmentsCard(accomplishments: viewModel.accomplishments())
                }
                .padding(PMFSpacing.l)
            }
            .toolbar(.hidden, for: .navigationBar)
            .pmfScreenBackground()
            .task { await viewModel.load() }
            // An Apple Health sync added or replaced swims while this tab was open.
            .onChange(of: appleHealth?.swimsChanged) {
                Task { await viewModel.load() }
            }
            .sheet(isPresented: $isConnectingHealth) {
                NavigationStack { appleHealthDestination() }
            }
            // "Log a swim" is in the tab bar's bottom accessory (RootView, LogSwimAccessory), so
            // the system slides it down beside the tab bar when that minimizes. A bottom safe-area
            // inset didn't move: minimizing the tab bar doesn't change the safe area.
            // .safeAreaInset(edge: .bottom, alignment: .trailing) {
            //     LogSwimButton { viewModel.logSwim() }
            //         .padding(.horizontal, PMFSpacing.l)
            //         .padding(.bottom, PMFSpacing.s)
            // }
            .sheet(item: $viewModel.selectedSession) { session in
                SwimDetailSheet(
                    session: session,
                    repository: viewModel.repository,
                    onChanged: { await viewModel.load() },
                    onDelete: { await viewModel.deleteSession(id: $0) }
                )
            }
            .navigationDestination(for: MySwimsRoute.self) { route in
                switch route {
                case .logSwim:
                    LogSwimView(repository: viewModel.repository, preselectedPlannedSwimID: viewModel.pendingPlannedSwimID, onSaved: { _ in
                        await viewModel.load()
                    })
                }
            }
        }
    }

    // MARK: Apple Health

    /// Shown while this account hasn't connected Apple Health.
    private var connectHealthCard: some View {
        // Not a Button, so a long press can offer to hide it while a tap still connects.
        HStack(spacing: PMFSpacing.m) {
                Image(systemName: "heart.fill")
                    .foregroundStyle(PMFColor.onHighlight)
                    .accessibilityHidden(true)
                Text("Connect Apple Health")
                    .font(PMFFont.body.weight(.semibold))
                    .foregroundStyle(PMFColor.onHighlight)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(PMFColor.onHighlight)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(PMFSpacing.l)
            .background(PMFColor.accent, in: RoundedRectangle(cornerRadius: PMFRadius.card, style: .continuous))
            .contentShape(Rectangle())
            .onTapGesture { isConnectingHealth = true }
            .onLongPressGesture { isHidingConnectHealth = true }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(named: "Hide this button") { isHidingConnectHealth = true }
            .alert("Would you like to hide this button?", isPresented: $isHidingConnectHealth) {
                Button("Yes") { showsConnectHealth = false }
                Button("Cancel", role: .cancel) {}
            }
    }

    // MARK: Past swims

    /// Past swims one calendar week at a time (the same weeks as the graphs). Arrows beside the
    /// week, or a swipe, move between weeks: swipe right for the week before, left for the next.
    private var pastSwims: some View {
        let now = Date()
        let weeks = viewModel.swimWeekStarts(through: now)
        // Falls back to the newest week when nothing is picked or the data changed underneath.
        let current = weeks.firstIndex { $0 == selectedWeek } ?? (weeks.count - 1)
        return VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Past swims")
                .pmfEyebrow()
            if viewModel.hasSwims, weeks.indices.contains(current) {
                weekHeader(weeks: weeks, index: current)
                weekSwims(weeks[current])
                    .id(weeks[current])
                    .transition(.asymmetric(
                        insertion: .move(edge: movedForward ? .trailing : .leading).combined(with: .opacity),
                        removal: .opacity
                    ))
                    .frame(maxWidth: .infinity, alignment: .top)
                    .contentShape(Rectangle())
                    .simultaneousGesture(swipe(weeks: weeks, index: current))
            } else if viewModel.hasLoaded {
                Text("No swims logged yet")
                    .font(PMFFont.body)
                    .foregroundStyle(PMFColor.textSecondary)
            }
        }
        .clipped()
    }

    private func weekHeader(weeks: [Date], index: Int) -> some View {
        HStack {
            Button { move(weeks: weeks, from: index, by: -1) } label: {
                Image(systemName: "chevron.left")
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
            }
            .disabled(index == 0)
            .accessibilityLabel("Previous week")
            Spacer()
            Text(weekTitle(weeks[index], isCurrent: index == weeks.count - 1))
                .font(PMFFont.chip)
                .foregroundStyle(PMFColor.text)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button { move(weeks: weeks, from: index, by: 1) } label: {
                Image(systemName: "chevron.right")
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
            }
            .disabled(index == weeks.count - 1)
            .accessibilityLabel("Next week")
        }
        .foregroundStyle(PMFColor.primary)
    }

    @ViewBuilder
    private func weekSwims(_ weekStart: Date) -> some View {
        let swims = viewModel.pastSwims(inWeekStarting: weekStart)
        if swims.isEmpty {
            Text("No swims this week")
                .font(PMFFont.body)
                .foregroundStyle(PMFColor.textSecondary)
                .frame(maxWidth: .infinity, minHeight: 120)
        } else {
            LazyVStack(spacing: PMFSpacing.s) {
                ForEach(swims) { session in
                    Button {
                        viewModel.select(session)
                    } label: {
                        SwimSessionCard(session: session)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    /// "This week" or the week's first and last day ("Nov 9 – 15", "Nov 30 – Dec 6").
    private func weekTitle(_ start: Date, isCurrent: Bool) -> String {
        let calendar = Calendar.current
        let end = calendar.dateInterval(of: .weekOfYear, for: start)
            .flatMap { calendar.date(byAdding: .day, value: -1, to: $0.end) } ?? start
        let first = start.formatted(.dateTime.month(.abbreviated).day())
        let sameMonth = calendar.component(.month, from: start) == calendar.component(.month, from: end)
        let last = sameMonth
            ? end.formatted(.dateTime.day())
            : end.formatted(.dateTime.month(.abbreviated).day())
        let range = "\(first) – \(last)"
        return isCurrent ? "This week · \(range)" : range
    }

    private func swipe(weeks: [Date], index: Int) -> some Gesture {
        DragGesture(minimumDistance: 30)
            .onEnded { value in
                let dx = value.translation.width
                // Mostly sideways only, so scrolling the page still works.
                guard abs(dx) > 50, abs(dx) > abs(value.translation.height) * 1.5 else { return }
                move(weeks: weeks, from: index, by: dx > 0 ? -1 : 1)
            }
    }

    private func move(weeks: [Date], from index: Int, by step: Int) {
        let target = index + step
        guard weeks.indices.contains(target) else { return }
        movedForward = step > 0
        withAnimation(.snappy) { selectedWeek = weeks[target] }
    }
}

#Preview("Regular") {
    MySwimsView(viewModel: MySwimsViewModel())
}

#Preview("No swims") {
    MySwimsView(viewModel: MySwimsViewModel(repository: APIMySwimsRepository(client: .fixtures(.empty))))
}
