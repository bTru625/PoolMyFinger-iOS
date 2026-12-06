//
//  HomeView.swift
//  PMF
//

import SwiftUI

/// Tab 1 (signed-in users), H1. Built so far: the welcome line; one top card (C.Flo with the
/// weekly goal ring, or with its phrase and a "Set myself a goal" button when there's no goal;
/// then the next swim and the expandable upcoming swims); and the consistency tracker. Still to
/// come: the log prompt.
struct HomeView: View {
    @State private var viewModel: HomeViewModel
    /// The shared goal; nil in previews that don't set one (they use the sample dashboard's goal).
    @Environment(GoalStore.self) private var goals: GoalStore?
    @Environment(LeaderboardSettings.self) private var leaderboards: LeaderboardSettings?
    @Environment(AppSession.self) private var session: AppSession?
    /// The one-time "Join the Swim Buddies leaderboard?" alert (first accepted buddy).
    @State private var isOfferingBuddiesBoard = false
    @Environment(\.goalSheetDestination) private var goalSheet
    @Environment(\.logSwimDestination) private var logSwim
    @State private var isShowingGoalSheet = false
    /// The Plan a swim sheet, editing a planned swim (long press on it).
    @State private var planSwim: PlanSwimPresentation?
    /// The swim whose invite sheet is open (H4).
    @State private var inviteSwim: ScheduledSwim?
    /// A cancel waiting for confirmation (H3, H5).
    @State private var pendingCancel: PendingCancel?
    @State private var toast: PMFToastMessage?
    /// What's pushed on Home: a swim's page, opened from a notice.
    @State private var path: [HomeRoute] = []
    /// Home is the tab on screen. The C.Flo animation waits for it, so it isn't played unseen.
    @State private var isOnScreen = false
    /// A Swim Buddy request waiting for "Block?" to be confirmed.
    @State private var requestToBlock: AppNotice?

    private struct PendingCancel: Identifiable {
        let swim: ScheduledSwim
        let scope: PlannedSwimDeleteScope
        var id: String { "\(swim.id)-\(scope.rawValue)" }
    }

    /// The long-press actions on planned swims.
    private var swimActions: (edit: (ScheduledSwim) -> Void, invite: (ScheduledSwim) -> Void,
                              cancel: (ScheduledSwim, PlannedSwimDeleteScope) -> Void) {
        ({ planSwim = .edit($0) }, { inviteSwim = $0 }, { pendingCancel = PendingCancel(swim: $0, scope: $1) })
    }

    init(viewModel: HomeViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    /// Uses the sample data. Not a default argument: in Swift 5 mode default values are
    /// evaluated off the main actor, and `HomeViewModel` is main-actor isolated.
    init() {
        self.init(viewModel: HomeViewModel())
    }

    /// The top-left block of the goal version: the C.Flo score (as tall as its content), with
    /// the C.Flo phrase in the space under it. It's as tall as the goal ring beside it.
    private var cfloColumn: some View {
        VStack(spacing: PMFSpacing.xs) {
            CFloCard(score: viewModel.cflo, change: isOnScreen ? viewModel.cfloChange : nil, onChangeFinished: viewModel.finishCFloChange)
            if viewModel.phrase.isEmpty {
                Spacer(minLength: 0)
            } else {
                CFloPhraseCard(text: viewModel.phrase)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// One container card. The top differs by version, the rest is shared:
    /// - With a weekly goal: the C.Flo block on the left and the goal ring on the right.
    /// - Without one: the C.Flo score and, beside it, the phrase (or what to do to get a score),
    ///   then a "Set myself a goal" button.
    /// Then, either way, the Next swim row and the expandable Upcoming swims list (only when
    /// there are planned swims after the next one).
    private func topCard(now: Date) -> some View {
        let upcoming = viewModel.upcomingSwims(at: now)
        return VStack(spacing: PMFSpacing.m) {
            if let goal = viewModel.weeklyGoal {
                HStack(spacing: PMFSpacing.m) {
                    cfloColumn
                    WeeklyGoalCard(progress: goal)
                }
                .fixedSize(horizontal: false, vertical: true)
            } else {
                HStack(spacing: PMFSpacing.m) {
                    CFloCard(score: viewModel.cflo)
                    CFloPhraseCard(text: viewModel.cfloNote)
                }
                .fixedSize(horizontal: false, vertical: true)
                // On the card's own surface, no background of its own.
                Button("Set myself a goal") {
                    isShowingGoalSheet = true
                }
                .buttonStyle(.pmfSecondary)
            }

            NextSwimCard(swim: viewModel.nextSwim(at: now), now: now, onEdit: swimActions.edit,
                         onInvite: swimActions.invite, onCancel: swimActions.cancel,
                         onOpen: { path.append(.swim($0.id)) })

            if !upcoming.isEmpty {
                Divider().overlay(PMFColor.separator)
                UpcomingSwimsCard(swims: upcoming, now: now, onEdit: swimActions.edit,
                                  onInvite: swimActions.invite, onCancel: swimActions.cancel,
                                  onOpen: { path.append(.swim($0.id)) })
            }
        }
        .pmfCard(padding: PMFSpacing.m)
    }

    /// The leaderboard card's lines, and the buddies alert the first time the user has a buddy.
    private func refreshLeaderboards() async {
        guard let leaderboards, session?.isSignedIn != false else { return }
        if !leaderboards.hasLoaded { await leaderboards.load() }
        await viewModel.loadLeaderboards(leaderboards.visibleBoards)
        if leaderboards.shouldOfferBuddiesBoard(userID: session?.user?.id) {
            isOfferingBuddiesBoard = true
        }
    }

    /// A swim card in a notice was tapped: the swim's page, or the invite's.
    private func openSwim(_ notice: AppNotice) {
        if case .swimInvite = notice.kind {
            path.append(.invite(notice.id))
        } else if let id = notice.swimID {
            path.append(.swim(viewModel.plannedSwim(id)?.id ?? id))
        }
    }

    /// The swim's page (H3), or a note when the swim has gone.
    @ViewBuilder
    private func destination(_ route: HomeRoute) -> some View {
        switch route {
        case .swim(let id):
            if let swim = viewModel.plannedSwim(id) {
                SwimDetailView(
                    summary: NoticeSwimSummary(swim), swim: swim,
                    actions: PlannedSwimActions(edit: swimActions.edit, invite: swimActions.invite, cancel: swimActions.cancel),
                    loadPool: { await viewModel.pool(for: $0) },
                    loadBuddies: { await viewModel.buddiesToInvite() },
                    sendInvite: { buddy in
                        let sent = await viewModel.invite([buddy.id], to: swim)
                        showResult(sent ? "Invite sent" : nil)
                        return sent
                    },
                    isLogged: viewModel.hasLogged(swim),
                    onLogSwim: {
                        logSwim(plannedSwimID: swim.id)
                        path.removeAll()
                    }
                )
            } else {
                SwimUnavailableView()
            }
        case .invite(let noticeID):
            if let notice = viewModel.notice(noticeID), notice.asksQuestion, let invited = notice.invitedSwim {
                SwimDetailView(
                    summary: invited, invitedBy: notice.fromText,
                    onAnswerInvite: { answer in
                        Task {
                            let worked = await viewModel.answer(notice, with: answer)
                            showResult(answer == .accept ? "Swim added to your plan" : nil)
                            if worked, !path.isEmpty { path.removeLast() }
                        }
                    },
                    loadPool: { await viewModel.pool(for: $0) }
                )
            } else {
                SwimUnavailableView()
            }
        }
    }

    /// Reloads Home when a Feature Tester switch it shows changes (development builds).
    private var reloadKey: Int {
        #if DEBUG
        DebugSettings.shared.revision
        #else
        0
        #endif
    }

    /// A toast after an action: its error when it failed, otherwise `success` (if any).
    private func showResult(_ success: String?) {
        if let error = viewModel.actionError {
            toast = .error(error)
        } else if let success {
            toast = .success(success)
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            // Re-evaluates each minute so "today" in the Month grid rolls over at midnight.
            TimelineView(.everyMinute) { context in
                ScrollView {
                    VStack(alignment: .leading, spacing: PMFSpacing.l) {
                        // Waits for the data, so "Welcome" doesn't flash before "Welcome back".
                        if viewModel.hasLoaded {
                            Text(viewModel.welcomeText)
                                .font(PMFFont.screenTitle)
                                .foregroundStyle(PMFColor.text)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, PMFSpacing.xs)
                                .padding(.top, PMFSpacing.xxl)
                                .accessibilityAddTraits(.isHeader)
                        }

                        topCard(now: context.date)

                        // This week's leaderboards, when the user can see one (2026-12-05).
                        if !viewModel.leaderboardLines.isEmpty {
                            LeaderboardCard(lines: viewModel.leaderboardLines)
                        }

                        ConsistencyTrackerCard(
                            viewModel: viewModel, now: context.date,
                            onOpenSwim: { path.append(.swim($0)) }
                        )

                        // Notifications sit at the bottom of Home (decided 2026-12-03).
                        if !viewModel.notices.isEmpty {
                            NoticesCard(
                                notices: viewModel.notices,
                                swimSummary: { viewModel.swimSummary(for: $0) },
                                onOpenSwim: openSwim,
                                onInvite: { notice, answer in
                                    Task {
                                        await viewModel.answer(notice, with: answer)
                                        showResult(answer == .accept ? "Swim added to your plan" : nil)
                                    }
                                },
                                onBuddyRequest: { notice, answer in
                                    if answer == .block {
                                        requestToBlock = notice
                                    } else {
                                        Task {
                                            let accepted = await viewModel.answer(notice, with: answer)
                                            showResult(answer == .accept ? "Swim Buddy added" : nil)
                                            // A first buddy unlocks the Swim Buddies board.
                                            if accepted, answer == .accept { await leaderboards?.load() }
                                        }
                                    }
                                },
                                onAnswer: { notice, answer in Task { await viewModel.answer(notice, with: answer); showResult(nil) } },
                                onDismiss: { notice in Task { await viewModel.dismiss(notice); showResult(nil) } }
                            )
                            // Extra room above, so the notifications read apart from the calendar.
                            .padding(.top, PMFSpacing.xl)
                        }
                    }
                    .padding(.horizontal, PMFSpacing.l)
                    .padding(.vertical, PMFSpacing.l)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .pmfScreenBackground()
            .navigationDestination(for: HomeRoute.self) { destination($0) }
        }
        .planSwimSheet(item: $planSwim) {
            Task { await viewModel.load() }
        }
        .sheet(item: $inviteSwim) { swim in
            InviteBuddiesSheet(
                swim: swim,
                loadBuddies: { await viewModel.buddiesToInvite() },
                send: { ids in
                    let sent = await viewModel.invite(ids, to: swim)
                    if sent { toast = .success(ids.count == 1 ? "Invite sent" : "\(ids.count) invites sent") }
                    return sent
                },
                errorMessage: viewModel.actionError
            )
        }
        .alert(
            pendingCancel?.scope == .future ? "Cancel this swim and every later one in the repeat?" : "Cancel this swim?",
            isPresented: Binding(get: { pendingCancel != nil }, set: { if !$0 { pendingCancel = nil } }),
            presenting: pendingCancel
        ) { pending in
            Button(pending.scope == .future ? "Cancel swims" : "Cancel swim", role: .destructive) {
                Task {
                    await viewModel.cancel(pending.swim, scope: pending.scope)
                    showResult(pending.scope == .future ? "Swims cancelled" : "Swim cancelled")
                    // Back from the cancelled swim's page.
                    if viewModel.actionError == nil, !path.isEmpty { path.removeLast() }
                }
            }
            Button("Keep", role: .cancel) {}
        }
        .alert(
            requestToBlock.flatMap(\.fromUsername).map { "Block @\($0)?" } ?? "Block this person?",
            isPresented: Binding(get: { requestToBlock != nil }, set: { if !$0 { requestToBlock = nil } }),
            presenting: requestToBlock
        ) { notice in
            Button("Block", role: .destructive) {
                Task {
                    await viewModel.answer(notice, with: BuddyRequestAnswer.block)
                    showResult(nil)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Are you sure? They won't be able to send you requests, and they won't be told.")
        }
        .pmfToast($toast)
        .onAppear { isOnScreen = true }
        .onDisappear { isOnScreen = false }
        .buddiesLeaderboardAlert(
            isPresented: $isOfferingBuddiesBoard,
            onAnswer: { leaderboards?.markBuddiesBoardOffered(userID: session?.user?.id) },
            onJoin: {
                if await leaderboards?.setBuddiesBoard(true) == false {
                    toast = .error("Couldn't join the Swim Buddies leaderboard. Try again in Preferences.")
                }
            }
        )
        // Reloads the card whenever who-sees-what changes (a switch, a first buddy).
        .task(id: leaderboards?.revision) { await refreshLeaderboards() }
        .task(id: reloadKey) {
            viewModel.userID = session?.user?.id
            await viewModel.load()
            // A buddy may have accepted since, and ranks move: the card and the buddies alert follow.
            await leaderboards?.load()
            await refreshLeaderboards()
            if let goals {
                await goals.loadIfNeeded()
                viewModel.applyGoal(goals.goal)
            }
        }
        .onChange(of: goals?.goal) { _, goal in
            guard goals?.hasLoaded == true else { return }
            viewModel.applyGoal(goal)
        }
        .sheet(isPresented: $isShowingGoalSheet, onDismiss: {
            // Also covers saving the same goal again, which doesn't trigger onChange.
            if let goals, goals.hasLoaded { viewModel.applyGoal(goals.goal) }
        }) { goalSheet() }
    }
}

#Preview("Goal: swims") {
    HomeView()
}

#Preview("Goal: distance") {
    HomeView(viewModel: HomeViewModel(repository: APIHomeRepository(client: .fixtures(.distanceGoal))))
}

#Preview("Goal: duration") {
    HomeView(viewModel: HomeViewModel(repository: APIHomeRepository(client: .fixtures(.durationGoal))))
}

#Preview("New user (no C.Flo history)") {
    HomeView(viewModel: HomeViewModel(repository: APIHomeRepository(client: .fixtures(.newUser))))
}

#Preview("No goal") {
    HomeView(viewModel: HomeViewModel(repository: APIHomeRepository(client: .fixtures(.noGoal))))
}

#Preview("No goal, set one (goal sheet)") {
    HomeView(viewModel: HomeViewModel(repository: APIHomeRepository(client: .fixtures(.noGoal))))
        .environment(GoalStore(repository: APIGoalRepository(client: .fixtures(.noGoal))))
        .environment(\.goalSheetDestination, GoalSheetDestination { AnyView(GoalSheet()) })
}
