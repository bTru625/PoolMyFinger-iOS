//
//  PMFChip.swift
//  PMF
//
//  Created by Brett Trudel on 2026-11-09.
//

import SwiftUI

struct PMFChip: View {
    enum Style { case coral, aqua }

    let text: String
    var style: Style = .aqua

    var body: some View {
        Text(text)
            .font(PMFFont.chip)
            .foregroundStyle(PMFColor.text)
            .padding(.horizontal, PMFSpacing.m)
            .padding(.vertical, PMFSpacing.s)
            .background(
                style == .coral ? PMFColor.accent2 : PMFColor.tint,
                in: Capsule()
            )
    }
}

