//
//  NoticesCard.swift
//  PMF
//
//  Home's in-app notices (CLAUDE.md section 7.4): swim invites to accept or decline, and the
//  backend's notices. Calendar notices ask what to do about an event the user deleted or moved
//  in Google Calendar; the others are information, cleared with OK. Hidden when empty.
//

import SwiftUI

struct NoticesCard: View {
    let invites: [SwimInvite]
    let notices: [AppNotice]
    let onAccept: (SwimInvite) -> Void
    let onDecline: (SwimInvite) -> Void
    let onAnswer: (AppNotice, CalendarNoticeAnswer) -> Void
    let onDismiss: (AppNotice) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Notices")
                .font(.headline)
                .foregroundStyle(PMFColor.text)
                .accessibilityAddTraits(.isHeader)
            ForEach(invites) { invite in
                inviteRow(invite)
                if invite.id != invites.last?.id || !notices.isEmpty {
                    Divider().overlay(PMFColor.separator)
                }
            }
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

    private func inviteRow(_ invite: SwimInvite) -> some View {
        VStack(alignment: .leading, spacing: PMFSpacing.s) {
            Text("\(invite.fromName) invited you to swim")
                .font(PMFFont.body.weight(.semibold))
                .foregroundStyle(PMFColor.text)
            Text("\(invite.poolName) · \(invite.startsAt.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())), \(invite.startsAt.formatted(date: .omitted, time: .shortened))")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)
            HStack(spacing: PMFSpacing.s) {
                Button("Accept") { onAccept(invite) }
                    .buttonStyle(.pmfPrimary)
                Button("Decline") { onDecline(invite) }
                    .buttonStyle(.pmfSecondary)
            }
        }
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
        invites: [SwimInvite(id: UUID(), fromName: "Test Ana", poolName: "Piscine Test Ville-Marie",
                             startsAt: .now.addingTimeInterval(86_400), endsAt: .now.addingTimeInterval(90_000))],
        notices: [
            AppNotice(id: UUID(), kind: .calendarEventDeleted, swimID: UUID(),
                      message: "You deleted your Dec 3 swim from Google Calendar. Cancel the swim too?",
                      createdAt: .now, isRead: false, isResolved: false),
            AppNotice(id: UUID(), kind: .info, swimID: nil, message: "Test Ben can't make it anymore.",
                      createdAt: .now, isRead: false, isResolved: true),
        ],
        onAccept: { _ in }, onDecline: { _ in }, onAnswer: { _, _ in }, onDismiss: { _ in }
    )
    .padding()
    .pmfScreenBackground()
}
