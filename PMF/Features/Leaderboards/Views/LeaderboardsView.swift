//
//  LeaderboardsView.swift
//  PMF
//
//  This week's leaderboards (claude/pmf-leaderboards-decisions.md): a Swim Buddies | Public
//  picker when the user can see both, then the board. Rows: rank, name and distance; the user's
//  own row says "You". Buddies rows whose whole week came from Apple Health show a heart and
//  "Verified". On the public board the user's own row is pinned below the top 20 when it isn't
//  among them. Nobody at 0 m is listed, so a board can be empty ("No swims yet this week").
//

import SwiftUI

struct LeaderboardsView: View {
    @Environment(LeaderboardSettings.self) private var settings: LeaderboardSettings?
    @State private var viewModel: LeaderboardsViewModel

    init(initialBoard: LeaderboardBoard, viewModel: LeaderboardsViewModel? = nil) {
        _viewModel = State(initialValue: viewModel ?? LeaderboardsViewModel(initialBoard: initialBoard))
    }

    private var visibleBoards: [LeaderboardBoard] {
        settings?.visibleBoards ?? LeaderboardBoard.allCases
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PMFSpacing.l) {
                header
                content
            }
            .padding(PMFSpacing.l)
        }
        .navigationBarTitleDisplayMode(.inline)
        .pmfScreenBackground()
        .refreshable { await viewModel.load() }
        .task(id: viewModel.selected) {
            viewModel.keepSelection(within: visibleBoards)
            await viewModel.load()
        }
    }

    /// The page title under the back button, then the board's name, or a toggle between the two
    /// boards when the user can see both.
    private var header: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.s) {
            Text("Weekly Leaderboard")
                .font(PMFFont.screenTitle)
                .foregroundStyle(PMFColor.text)
                .accessibilityAddTraits(.isHeader)
            if visibleBoards.count > 1 {
                Picker("Leaderboard", selection: $viewModel.selected) {
                    ForEach(visibleBoards) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            } else if let board = visibleBoards.first {
                Text(board.title)
                    .font(PMFFont.body)
                    .foregroundStyle(PMFColor.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var content: some View {
        if let board = viewModel.current {
            if board.entries.isEmpty && board.pinnedMe == nil {
                message("No swims yet this week")
            } else {
                VStack(spacing: 0) {
                    ForEach(board.entries) { entry in
                        LeaderboardRowView(entry: entry, showsVerified: board.board == .buddies)
                        if entry.id != board.entries.last?.id || board.pinnedMe != nil {
                            Divider().overlay(PMFColor.separator)
                        }
                    }
                    if let mine = board.pinnedMe {
                        LeaderboardRowView(entry: mine, showsVerified: board.board == .buddies)
                    }
                }
                .pmfCard(padding: 0)
            }
        } else if let error = viewModel.loadErrorMessage {
            VStack(spacing: PMFSpacing.s) {
                message(error)
                Button("Try again") { Task { await viewModel.load() } }
                    .font(PMFFont.chip)
                    .foregroundStyle(PMFColor.primary)
            }
            .frame(maxWidth: .infinity)
        } else {
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: 120)
        }
    }

    private func message(_ text: String) -> some View {
        Text(text)
            .font(PMFFont.secondary)
            .foregroundStyle(PMFColor.textSecondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, PMFSpacing.xl)
    }
}

/// "#2  Ana  ♥ Verified        12.4 km". The user's own row is tinted and says "You".
private struct LeaderboardRowView: View {
    let entry: LeaderboardEntry
    let showsVerified: Bool

    var body: some View {
        HStack(spacing: PMFSpacing.m) {
            Text("#\(entry.rank)")
                .font(PMFFont.headline)
                .monospacedDigit()
                .foregroundStyle(PMFColor.textSecondary)
                .frame(minWidth: 36, alignment: .leading)
            VStack(alignment: .leading, spacing: PMFSpacing.xs) {
                HStack(spacing: PMFSpacing.s) {
                    Text(entry.name)
                        .font(PMFFont.body.weight(entry.isMe ? .semibold : .regular))
                        .foregroundStyle(PMFColor.text)
                        .lineLimit(1)
                    if entry.isMe {
                        PMFChip(text: "You", style: .coral)
                    }
                }
                if showsVerified, entry.isVerified {
                    VerifiedBadge()
                }
            }
            Spacer(minLength: PMFSpacing.s)
            Text(LeaderboardDistance.text(entry.distanceMeters))
                .font(PMFFont.body)
                .monospacedDigit()
                .foregroundStyle(PMFColor.text)
        }
        .padding(.horizontal, PMFSpacing.l)
        .padding(.vertical, PMFSpacing.m)
        .background(entry.isMe ? PMFColor.tint : Color.clear)
        .accessibilityElement(children: .combine)
    }
}

/// A heart and "Verified": the whole week's distance came from Apple Health.
private struct VerifiedBadge: View {
    var body: some View {
        Label("Verified", systemImage: "heart.fill")
            .font(PMFFont.chip)
            .foregroundStyle(PMFColor.primary)
            .labelStyle(.titleAndIcon)
            .accessibilityLabel("Verified with Apple Health")
    }
}

#Preview("Both boards") {
    let settings = LeaderboardSettings(repository: PreviewLeaderboardSettings())
    NavigationStack {
        LeaderboardsView(
            initialBoard: .buddies,
            viewModel: LeaderboardsViewModel(initialBoard: .buddies, repository: PreviewLeaderboards())
        )
    }
    .environment(settings)
    .task { await settings.load() }
}

/// Previews only: fictional boards.
private struct PreviewLeaderboards: LeaderboardRepository {
    func fetch(_ board: LeaderboardBoard) async throws -> Leaderboard {
        switch board {
        case .buddies:
            Leaderboard(board: .buddies, entries: [
                LeaderboardEntry(rank: 1, name: "Test Ana", distanceMeters: 8_200, healthKitMeters: 8_200, isMe: false),
                LeaderboardEntry(rank: 2, name: "Test Swimmer", distanceMeters: 6_500, healthKitMeters: 1_500, isMe: true),
                LeaderboardEntry(rank: 3, name: "Test Ben", distanceMeters: 2_100, healthKitMeters: 2_100, isMe: false),
            ])
        case .public:
            Leaderboard(board: .public, entries: (1...20).map {
                LeaderboardEntry(rank: $0, name: "test_swimmer_\($0)", distanceMeters: 30_000 - $0 * 1_000,
                                 healthKitMeters: 30_000 - $0 * 1_000, isMe: false)
            }, pinnedMe: LeaderboardEntry(rank: 24, name: "test_swimmer", distanceMeters: 6_000, healthKitMeters: 6_000, isMe: true))
        }
    }
}

private struct PreviewLeaderboardSettings: LeaderboardSettingsRepository {
    func fetch() async throws -> (onBuddies: Bool, onPublic: Bool, hasBuddy: Bool) { (true, true, true) }
    func setBuddiesBoard(_ isOn: Bool) async throws {}
    func setPublicBoard(_ isOn: Bool) async throws {}
}
