//
//  ProfileComponents.swift
//  PMF
//
//  Small building blocks shared by the Profile screens.
//

import SwiftUI

/// A card holding a column of rows separated by hairlines, with an optional eyebrow title above.
struct ProfileSection<Content: View>: View {
    var title: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.s) {
            if let title {
                Text(title)
                    .pmfEyebrow()
                    .padding(.horizontal, PMFSpacing.l)
            }
            VStack(spacing: 0) {
                Group(subviews: content) { subviews in
                    ForEach(subviews.indices, id: \.self) { index in
                        if index > 0 {
                            Divider()
                                .overlay(PMFColor.separator)
                                .padding(.leading, PMFSpacing.l + 32 + PMFSpacing.m)
                        }
                        subviews[index]
                    }
                }
            }
            .pmfCard(padding: 0)
        }
    }
}

/// One row in a ProfileSection: icon tile, title, optional value or badge, and a trailing mark.
struct ProfileRow: View {
    enum Trailing {
        /// Pushes another screen.
        case chevron
        /// Leaves the app (e.g. opens iOS Settings).
        case external
        case hidden
    }

    let title: String
    let systemImage: String
    var value: String? = nil
    var badgeCount: Int = 0
    var trailing: Trailing = .chevron
    var isDestructive = false

    var body: some View {
        HStack(spacing: PMFSpacing.m) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(isDestructive ? Color.red : PMFColor.primary)
                .frame(width: 32, height: 32)
                .background(PMFColor.tint, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .accessibilityHidden(true)

            Text(title)
                .font(PMFFont.body)
                .foregroundStyle(isDestructive ? Color.red : PMFColor.text)

            Spacer(minLength: PMFSpacing.s)

            if let value {
                Text(value)
                    .font(PMFFont.secondary)
                    .foregroundStyle(PMFColor.textSecondary)
                    .lineLimit(1)
            }

            if badgeCount > 0 {
                ProfileCountBadge(count: badgeCount)
            }

            switch trailing {
            case .chevron:
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(PMFColor.textSecondary)
                    .accessibilityHidden(true)
            case .external:
                Image(systemName: "arrow.up.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(PMFColor.textSecondary)
                    .accessibilityHidden(true)
            case .hidden:
                EmptyView()
            }
        }
        .padding(.horizontal, PMFSpacing.l)
        .padding(.vertical, PMFSpacing.m)
        .contentShape(Rectangle())
    }
}

/// Coral count badge, e.g. the number of incoming Swim Buddy requests.
struct ProfileCountBadge: View {
    let count: Int

    var body: some View {
        Text(count, format: .number)
            .font(PMFFont.eyebrow)
            .foregroundStyle(PMFColor.text)
            .padding(.horizontal, PMFSpacing.s)
            .padding(.vertical, 2)
            .background(PMFColor.accent2, in: Capsule())
            .accessibilityLabel(count == 1 ? "1 new request" : "\(count) new requests")
    }
}

/// Round avatar with the first letter of a name.
struct ProfileAvatar: View {
    let name: String
    var size: CGFloat = 44

    var body: some View {
        Text(name.first.map { String($0).uppercased() } ?? "?")
            .font(size > 50 ? .title.weight(.bold) : .headline)
            .foregroundStyle(PMFColor.onPrimary)
            .frame(width: size, height: size)
            .background(PMFColor.primary, in: Circle())
            .accessibilityHidden(true)
    }
}

#Preview("Section") {
    ScrollView {
        VStack(spacing: PMFSpacing.l) {
            ProfileSection(title: "Settings") {
                ProfileRow(title: "Swim Buddies", systemImage: "person.2", badgeCount: 2)
                ProfileRow(title: "Preferences", systemImage: "slider.horizontal.3")
                ProfileRow(title: "Notifications", systemImage: "bell", trailing: .external)
            }
            ProfileSection {
                ProfileRow(title: "Delete account", systemImage: "trash", trailing: .hidden, isDestructive: true)
            }
        }
        .padding(PMFSpacing.l)
    }
    .pmfScreenBackground()
}
