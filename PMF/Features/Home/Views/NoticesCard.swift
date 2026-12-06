//
//  NoticesCard.swift
//  PMF
//
//  Home's Notifications card, at the bottom of Home (CLAUDE.md section 7.4). Swim invites
//  (Accept, Decline) and Swim Buddy requests (Accept, Decline and a red Block icon that asks first) are notices like the
//  others (2026-12-05). Calendar notices ask what to do about an event the user deleted or moved
//  in Google Calendar; the rest are information, cleared with OK. Hidden when empty.
//  Each notice is its own card inside this one, and a notice about a swim shows that swim as a
//  card that opens the swim's page (2026-12-05).
//

import SwiftUI

struct NoticesCard: View {
    let notices: [AppNotice]
    /// The "Notifications" heading above the cards. Off on the Notifications page, whose large
    /// title says it.
    var showsTitle = true
    /// The swim a notice is about, for the card inside it. nil shows none.
    var swimSummary: (AppNotice) -> NoticeSwimSummary? = { _ in nil }
    /// A swim card was tapped.
    var onOpenSwim: (AppNotice) -> Void = { _ in }
    let onInvite: (AppNotice, InviteAnswer) -> Void
    let onBuddyRequest: (AppNotice, BuddyRequestAnswer) -> Void
    let onAnswer: (AppNotice, CalendarNoticeAnswer) -> Void
    let onDismiss: (AppNotice) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            if showsTitle {
                Text("Notifications")
                    .font(.headline)
                    .foregroundStyle(PMFColor.text)
                    .accessibilityAddTraits(.isHeader)
            }
            ForEach(notices) { notice in
                noticeRow(notice)
            }
        }
        // The parent has no background of its own: each notice is its own card on the page.
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func noticeRow(_ notice: AppNotice) -> some View {
        VStack(alignment: .leading, spacing: PMFSpacing.s) {
            Text(notice.message)
                .font(PMFFont.body)
                .foregroundStyle(PMFColor.text)
                .fixedSize(horizontal: false, vertical: true)
            if let summary = swimSummary(notice) {
                swimCard(summary) { onOpenSwim(notice) }
            }
            if notice.asksQuestion {
                switch notice.kind {
                case .calendarEventDeleted:
                    Button("Cancel the swim") { onAnswer(notice, .cancelSwim) }
                        .buttonStyle(.pmfSecondary)
                    Button("Keep it off my calendar") { onAnswer(notice, .keepOff) }
                        .buttonStyle(.pmfSecondary)
                    Button("Put it back") { onAnswer(notice, .putBack) }
                        .buttonStyle(.pmfPrimary)
                case .calendarEventMoved:
                    Button("Put it back") { onAnswer(notice, .putBack) }
                        .buttonStyle(.pmfPrimary)
                    Button("Cancel this swim") { onAnswer(notice, .cancelSwim) }
                        .buttonStyle(.pmfSecondary)
                case .swimInvite:
                    HStack(spacing: PMFSpacing.s) {
                        Button("Accept") { onInvite(notice, .accept) }
                            .buttonStyle(.pmfPrimary)
                        Button("Decline") { onInvite(notice, .decline) }
                            .buttonStyle(.pmfSecondary)
                    }
                case .buddyRequest:
                    HStack(spacing: PMFSpacing.s) {
                        Button("Accept") { onBuddyRequest(notice, .accept) }
                            .buttonStyle(.pmfPrimary)
                        Button("Decline") { onBuddyRequest(notice, .decline) }
                            .buttonStyle(.pmfSecondary)
                        // Home asks "Block?" before sending it.
                        Button { onBuddyRequest(notice, .block) } label: {
                            Image(systemName: "nosign")
                        }
                        .buttonStyle(.pmfDestructiveIcon)
                        .accessibilityLabel("Block")
                    }
                case .calendarNeedsReconnect, .info:
                    EmptyView()
                }
            } else {
                Button("OK") { onDismiss(notice) }
                    .buttonStyle(.pmfSecondary)
            }
        }
        .padding(PMFSpacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PMFColor.surface, in: RoundedRectangle(cornerRadius: PMFRadius.card, style: .continuous))
    }

    /// The swim as a card: date tile, day and time, pool. Opens the swim's page.
    private func swimCard(_ summary: NoticeSwimSummary, open: @escaping () -> Void) -> some View {
        Button(action: open) {
            HStack(spacing: PMFSpacing.m) {
                SwimDateTile(date: summary.startsAt)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(summary.dayLabel(at: .now)) · \(summary.timeRange)")
                        .font(PMFFont.secondary.weight(.semibold))
                        .foregroundStyle(PMFColor.text)
                    Label(summary.poolName, systemImage: "mappin.and.ellipse")
                        .font(.caption)
                        .foregroundStyle(PMFColor.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(PMFColor.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(PMFSpacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(PMFColor.background, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous)
                    .strokeBorder(PMFColor.separator, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the swim")
    }
}

#Preview {
    NoticesCard(
        notices: [
            AppNotice(id: UUID(), kind: .swimInvite(inviteID: UUID()), swimID: nil,
                      message: "Test Ana invited you to swim at Piscine Test Ville-Marie on Dec 15 at 5:00 pm.",
                      createdAt: .now, isRead: false, isResolved: false),
            AppNotice(id: UUID(), kind: .buddyRequest(buddyID: UUID()), swimID: nil,
                      message: "Test Ben wants to be your Swim Buddy.",
                      createdAt: .now, isRead: false, isResolved: false),
            AppNotice(id: UUID(), kind: .calendarEventDeleted, swimID: UUID(),
                      message: "You deleted your Dec 3 swim from Google Calendar. Cancel the swim too?",
                      createdAt: .now, isRead: false, isResolved: false),
            AppNotice(id: UUID(), kind: .info, swimID: nil, message: "Test Ben can't make it anymore.",
                      createdAt: .now, isRead: false, isResolved: true),
        ],
        onInvite: { _, _ in }, onBuddyRequest: { _, _ in }, onAnswer: { _, _ in }, onDismiss: { _ in }
    )
    .padding()
    .pmfScreenBackground()
}
