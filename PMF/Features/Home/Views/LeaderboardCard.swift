//
//  LeaderboardCard.swift
//  PMF
//
//  Home's way into the leaderboards (decided 2026-12-05), under the top card. One line per
//  board the user can see, Swim Buddies first; tapping a line opens the Leaderboards page on
//  that board. Hidden when the user can see no board.
//

import SwiftUI

struct LeaderboardCard: View {
    let lines: [LeaderboardCardLine]
    @Environment(\.leaderboardsDestination) private var leaderboards

    var body: some View {
        VStack(spacing: 0) {
            ForEach(lines, id: \.board) { line in
                NavigationLink {
                    leaderboards(line.board)
                } label: {
                    row(line)
                }
                .buttonStyle(.plain)
                if line.board != lines.last?.board {
                    Divider().overlay(PMFColor.separator)
                }
            }
        }
        .pmfCard(padding: 0)
    }

    private func row(_ line: LeaderboardCardLine) -> some View {
        HStack(spacing: PMFSpacing.m) {
            Image(systemName: line.board == .buddies ? "person.2.fill" : "trophy.fill")
                .font(.body.weight(.semibold))
                .foregroundStyle(PMFColor.primary)
                .frame(width: 32, height: 32)
                .background(PMFColor.tint, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: PMFSpacing.xs) {
                Text(line.board.cardTitle)
                    .pmfEyebrow()
                Text(line.headline)
                    .font(PMFFont.body.weight(.semibold))
                    .foregroundStyle(PMFColor.text)
                if let detail = line.detail {
                    Text(detail)
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                }
            }
            Spacer(minLength: PMFSpacing.s)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(PMFColor.textSecondary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, PMFSpacing.l)
        .padding(.vertical, PMFSpacing.m)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack {
        LeaderboardCard(lines: [
            LeaderboardCardLine(board: .buddies, headline: "#2 · 1.7 km behind Test Ana", detail: "6.5 km this week"),
            LeaderboardCardLine(board: .public, headline: "#24", detail: "6.0 km verified with wearable"),
        ])
        .padding()
        .pmfScreenBackground()
    }
}
