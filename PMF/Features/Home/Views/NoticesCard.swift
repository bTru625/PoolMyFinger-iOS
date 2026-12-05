//
//  NoticesCard.swift
//  PMF
//
//  Home's Notifications card, at the bottom of Home (CLAUDE.md section 7.4). Swim invites
//  (Accept, Decline) and Swim Buddy requests (Accept, Decline, Block) are notices like the
//  others (2026-12-05). Calendar notices ask what to do about an event the user deleted or moved
//  in Google Calendar; the rest are information, cleared with OK. Hidden when empty.
//

import SwiftUI

struct NoticesCard: View {
    let notices: [AppNotice]
    let onInvite: (AppNotice, InviteAnswer) -> Void
    let onBuddyRequest: (AppNotice, BuddyRequestAnswer) -> Void
    let onAnswer: (AppNotice, CalendarNoticeAnswer) -> Void
    let onDismiss: (AppNotice) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Notifications")
                .font(.headline)
                .foregroundStyle(PMFColor.text)
                .accessibilityAddTraits(.isHeader)
            ForEach(notices) { notice in
                noticeRow(notice)
                if notice.id != notices.last?.id {
                    Divider().overlay(PMFColor.separator)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pmfCard(padding: PMFSpacing.m)
    }

    private func noticeRow(_ notice: AppNotice) -> some View {
        VStack(alignment: .leading, spacing: PMFSpacing.s) {
            Text(notice.message)
                .font(PMFFont.body)
                .foregroundStyle(PMFColor.text)
                .fixedSize(horizontal: false, vertical: true)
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
                    }
                    Button("Block", role: .destructive) { onBuddyRequest(notice, .block) }
                        .font(PMFFont.chip)
                case .calendarNeedsReconnect, .info:
                    EmptyView()
                }
            } else {
                Button("OK") { onDismiss(notice) }
                    .buttonStyle(.pmfSecondary)
            }
        }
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
