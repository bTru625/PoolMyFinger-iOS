//
//  CFloAboutView.swift
//  PMF
//

import SwiftUI

/// About and Legal > What is C.Flo? A plain-language explanation for swimmers, a little longer
/// than the hint sheet on Home (`CFloInfoSheet`). Keep the two consistent when either changes.
/// This page explains the score only; the calculation is not implemented in the app yet.
struct CFloAboutView: View {
    /// TODO: Set this to the C.Flo GitHub repository URL once the repo exists. While it's nil,
    /// the "Use C.Flo in your own project" row opens a placeholder page instead.
    private static let projectRepositoryURL: URL? = nil

    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PMFSpacing.xl) {
                VStack(alignment: .leading, spacing: PMFSpacing.l) {
                    topic(
                        "What it is",
                        "C.Flo is your consistency score. It rewards swimming steadily, week after week, more than the occasional big week. A calm, regular routine beats an all-out push followed by a long break."
                    )
                    topic(
                        "How it works",
                        "You set a weekly swim goal. Each week, C.Flo compares what you swam with that goal. Meeting your goal moves your score up. Missing a week lets it dip a little, and doing part of your goal still counts in your favour."
                    )
                    topic(
                        "Where you start",
                        "Everyone starts at 1000. Your score appears once you've set a weekly goal and finished your first week with it."
                    )
                    topic(
                        "No streaks to lose",
                        "C.Flo isn't a streak. A missed week doesn't reset anything, so you can always pick up where you left off."
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .pmfCard(padding: PMFSpacing.l)

                ProfileSection(title: "For developers") {
                    projectRow
                }
                .buttonStyle(.plain)
            }
            .padding(PMFSpacing.l)
        }
        .navigationTitle("C.Flo")
        .navigationBarTitleDisplayMode(.inline)
        .pmfScreenBackground()
    }

    private func topic(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: PMFSpacing.xs) {
            Text(title)
                .font(PMFFont.headline)
                .foregroundStyle(PMFColor.text)
            Text(text)
                .font(PMFFont.body)
                .foregroundStyle(PMFColor.textSecondary)
        }
    }

    @ViewBuilder
    private var projectRow: some View {
        if let url = Self.projectRepositoryURL {
            Button {
                openURL(url)
            } label: {
                ProfileRow(
                    title: "Use C.Flo in your own project",
                    systemImage: "chevron.left.forwardslash.chevron.right",
                    trailing: .external
                )
            }
            .accessibilityHint("Opens the C.Flo project on GitHub")
        } else {
            NavigationLink {
                PlaceholderPageView(
                    title: "C.Flo on GitHub",
                    message: "The C.Flo project isn't published yet."
                )
            } label: {
                ProfileRow(
                    title: "Use C.Flo in your own project",
                    systemImage: "chevron.left.forwardslash.chevron.right"
                )
            }
        }
    }
}

#Preview {
    NavigationStack {
        CFloAboutView()
    }
}
