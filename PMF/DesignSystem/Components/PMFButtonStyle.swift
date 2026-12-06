//
//  PMFButtonStyle.swift
//  PMF
//
//  Created by Brett Trudel on 2026-11-09.
//

import SwiftUI

/// Solid teal. The main action on a screen ("Start session").
struct PMFPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(PMFColor.onPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, PMFSpacing.l)
            .background(
                PMFColor.primary,
                in: RoundedRectangle(cornerRadius: PMFRadius.button, style: .continuous)
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

/// Soft aqua fill. Secondary action ("Reschedule").
struct PMFSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(PMFColor.text)
            .frame(maxWidth: .infinity)
            .padding(.vertical, PMFSpacing.l)
            .background(
                PMFColor.tint,
                in: RoundedRectangle(cornerRadius: PMFRadius.button, style: .continuous)
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

/// A square button in the warning colour (`accent2`) with an icon only, the same height as the
/// primary and secondary buttons beside it. For actions that are hard to undo (Block); the caller
/// asks "Are you sure?" first.
struct PMFDestructiveIconButtonStyle: ButtonStyle {
    /// A headline line plus the primary button's vertical padding, so it scales with Dynamic Type.
    @ScaledMetric(relativeTo: .headline) private var side: CGFloat = 54

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(PMFColor.text)
            .frame(width: side, height: side)
            .background(
                PMFColor.accent2,
                in: RoundedRectangle(cornerRadius: PMFRadius.button, style: .continuous)
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PMFPrimaryButtonStyle {
    static var pmfPrimary: PMFPrimaryButtonStyle { .init() }
}

extension ButtonStyle where Self == PMFSecondaryButtonStyle {
    static var pmfSecondary: PMFSecondaryButtonStyle { .init() }
}

extension ButtonStyle where Self == PMFDestructiveIconButtonStyle {
    static var pmfDestructiveIcon: PMFDestructiveIconButtonStyle { .init() }
}
