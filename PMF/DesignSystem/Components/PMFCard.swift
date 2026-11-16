//
//  PMFCard.swift
//  PMF
//
//  Created by Brett Trudel on 2026-11-09.
//

import SwiftUI

/// Solid card surface. Content stays solid; glass is for controls and navigation.
struct PMFCardModifier: ViewModifier {
    var padding: CGFloat = PMFSpacing.xl

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                PMFColor.surface,
                in: RoundedRectangle(cornerRadius: PMFRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: PMFRadius.card, style: .continuous)
                    .strokeBorder(PMFColor.separator, lineWidth: 1)
            )
    }
}

extension View {
    func pmfCard(padding: CGFloat = PMFSpacing.xl) -> some View {
        modifier(PMFCardModifier(padding: padding))
    }
}
