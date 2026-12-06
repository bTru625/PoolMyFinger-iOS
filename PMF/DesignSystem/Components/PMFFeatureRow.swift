//
//  PMFFeatureRow.swift
//  PMF
//
//  An icon, a title and a line of detail: the first-launch welcome's feature list and guest
//  Profile's "Swim with an account" card.
//

import SwiftUI

struct PMFFeatureRow: View {
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: PMFSpacing.m) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(PMFColor.primary)
                .frame(width: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: PMFSpacing.xs) {
                Text(title).font(.headline).foregroundStyle(PMFColor.text)
                Text(detail)
                    .font(PMFFont.secondary)
                    .foregroundStyle(PMFColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
