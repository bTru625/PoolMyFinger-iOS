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

extension ButtonStyle where Self == PMFPrimaryButtonStyle {
    static var pmfPrimary: PMFPrimaryButtonStyle { .init() }
}

extension ButtonStyle where Self == PMFSecondaryButtonStyle {
    static var pmfSecondary: PMFSecondaryButtonStyle { .init() }
}


