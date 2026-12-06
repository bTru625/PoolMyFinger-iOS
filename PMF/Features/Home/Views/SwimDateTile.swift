//
//  SwimDateTile.swift
//  PMF
//

import SwiftUI

/// The small weekday-over-day tile in front of a swim, in primary teal on a quiet fill.
struct SwimDateTile: View {
    let date: Date

    var body: some View {
        VStack(spacing: 0) {
            Text(date.formatted(.dateTime.weekday(.abbreviated)))
                .font(.caption2.weight(.bold))
                .textCase(.uppercase)
            Text(date.formatted(.dateTime.day()))
                .font(.title3.weight(.bold))
        }
        .foregroundStyle(PMFColor.primary)
        .frame(minWidth: 44)
        .padding(.vertical, PMFSpacing.xs)
        .background(PMFColor.tint, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
        .accessibilityHidden(true)
    }
}
