//
//  PMFChip.swift
//  PMF
//
//  Created by Brett Trudel on 2026-11-09.
//

import SwiftUI

struct PMFChip: View {
    /// `primary` is the pool type badge (Indoor / Outdoor) everywhere it appears.
    enum Style { case coral, aqua, primary }

    let text: String
    var style: Style = .aqua

    var body: some View {
        Text(text)
            .font(PMFFont.chip)
            .foregroundStyle(foreground)
            .padding(.horizontal, PMFSpacing.m)
            .padding(.vertical, PMFSpacing.s)
            .background(background, in: Capsule())
    }

    private var foreground: Color {
        switch style {
        case .coral: PMFColor.onHighlight
        case .aqua: PMFColor.text
        case .primary: PMFColor.onPrimary
        }
    }

    private var background: Color {
        switch style {
        case .coral: PMFColor.highlight
        case .aqua: PMFColor.tint
        case .primary: PMFColor.primary
        }
    }
}

