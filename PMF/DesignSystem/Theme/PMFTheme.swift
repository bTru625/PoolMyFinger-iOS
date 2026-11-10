//
//  PFMTheme.swift
//  PMF
//
//  Created by Brett Trudel on 2026-11-09.
//

import SwiftUI

enum PMFSpacing {
    static let xs: CGFloat = 4
    static let s: CGFloat  = 8
    static let m: CGFloat  = 12
    static let l: CGFloat  = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
}

enum PMFRadius {
    static let chip: CGFloat   = 12
    static let button: CGFloat = 18
    static let card: CGFloat   = 24
}

/// Type styles. System fonts with Dynamic Type text styles, so accessibility sizes work.
enum PMFFont {
    static let screenTitle = Font.largeTitle.weight(.bold)
    static let headline    = Font.title2.weight(.bold)
    static let body        = Font.body
    static let secondary   = Font.subheadline
    static let chip        = Font.subheadline.weight(.semibold)
    static let eyebrow     = Font.caption.weight(.semibold)
    /// Big numbers such as "1,850 m".
    static let metric      = Font.title.weight(.bold)
}

extension View {
    /// Small uppercase label above a heading, e.g. "NEXT SESSION".
    func pmfEyebrow() -> some View {
        self.font(PMFFont.eyebrow)
            .textCase(.uppercase)
            .tracking(1.2)
            .foregroundStyle(PMFColor.textSecondary)
    }

    /// Standard screen background.
    func pmfScreenBackground() -> some View {
        self.background(PMFColor.background.ignoresSafeArea())
    }
}


