//
//  PMFSlotCard.swift
//  PMF
//

import SwiftUI

/// One free-swim time as its own card, big enough to press on its own: the time, a swimmer-type
/// pill, a status, and a chevron (opens something) or a check (picked). Used by Swim Times,
/// pool detail and Plan a swim.
struct PMFSlotCard: View {
    enum Status: Hashable {
        case none
        case now
        case ended
        case cancelled
        /// The user already planned a swim in this session.
        case planned
    }

    let time: String
    var audience: String? = nil
    var status: Status = .none
    var showsChevron = false
    var isSelected = false

    /// Tall enough to press comfortably with a thumb.
    static let minHeight: CGFloat = 56

    private var isInactive: Bool { status == .ended || status == .cancelled || status == .planned }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PMFRadius.button, style: .continuous)
        HStack(spacing: PMFSpacing.m) {
            Text(time)
                .font(PMFFont.body.weight(.semibold))
                .strikethrough(status == .cancelled)
                .foregroundStyle(isInactive ? PMFColor.textSecondary : PMFColor.text)
            // Swimmer type is a pill beside the time, not a line under it.
            if let audience {
                PMFChip(text: audience)
            }
            Spacer(minLength: PMFSpacing.s)
            statusLabel
            if isSelected {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(PMFColor.primary)
                    .accessibilityHidden(true)
            } else if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(PMFColor.primary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, PMFSpacing.l)
        .padding(.vertical, PMFSpacing.m)
        .frame(maxWidth: .infinity, minHeight: Self.minHeight, alignment: .leading)
        .background(PMFColor.tint.opacity(isInactive ? 0.4 : 1), in: shape)
        .overlay(
            shape.strokeBorder(
                isSelected ? PMFColor.primary : PMFColor.separator,
                lineWidth: isSelected ? 2 : 1
            )
        )
        .contentShape(shape)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // Text plus colour, never colour alone.
    @ViewBuilder
    private var statusLabel: some View {
        switch status {
        case .now:
            PMFChip(text: "Now", style: .coral)
        case .ended:
            Text("Ended")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)
        case .cancelled:
            Text("Cancelled")
                .font(PMFFont.chip)
                .foregroundStyle(PMFColor.text)
        case .planned:
            Text("Planned")
                .font(PMFFont.chip)
                .foregroundStyle(PMFColor.textSecondary)
        case .none:
            EmptyView()
        }
    }
}

#Preview("Slot cards") {
    VStack(spacing: PMFSpacing.m) {
        PMFSlotCard(time: "5:00 – 6:00 PM", audience: "Adults only", showsChevron: true)
        PMFSlotCard(time: "5:00 – 6:00 PM", audience: "All ages", isSelected: true)
        PMFSlotCard(time: "5:00 – 6:00 PM", status: .now, showsChevron: true)
        PMFSlotCard(time: "5:00 – 6:00 PM", status: .planned)
        PMFSlotCard(time: "5:00 – 6:00 PM", status: .ended)
        PMFSlotCard(time: "5:00 – 6:00 PM", status: .cancelled)
    }
    .padding()
    .pmfScreenBackground()
}
