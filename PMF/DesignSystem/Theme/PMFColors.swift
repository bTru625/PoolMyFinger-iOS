
import SwiftUI
import UIKit

// Hex helpers
extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red:   CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8)  & 0xFF) / 255,
            blue:  CGFloat( hex        & 0xFF) / 255,
            alpha: 1
        )
    }
}

extension Color {
    /// A colour that switches automatically between light and dark mode.
    init(light: UInt32, dark: UInt32) {
        self.init(UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

// Pool & Coral palette
enum PMFColor {
    /// Screen background.
    static let background = Color(light: 0xF3F9F9, dark: 0x071418)
    /// Cards and grouped rows.
    static let surface    = Color(light: 0xFFFFFF, dark: 0x0B1D20)
    /// Quiet fills: segmented control track, icon tiles, secondary buttons.
    static let tint       = Color(light: 0xDCEFEF, dark: 0x132B2F)
    /// Teal. Runs the interface: primary buttons, active tab, toggles, links.
    static let primary    = Color(light: 0x217C84, dark: 0x6FCBCB)
    /// Coral. Reserved for the moments that matter: today's session, streaks, reminders.
    static let accent     = Color(light: 0xF4A892, dark: 0xF6B09C)
    /// Soft coral fill for chips and badges. Its dark-mode brown is reserved for warnings
    /// (decided 2026-11-29): use `highlight` for badges that aren't warnings.
    static let accent2    = Color(light: 0xFCE2D9, dark: 0x4A332E)
    /// Fill for a badge that marks something happening now ("Free swim now", "Now"). Soft coral
    /// in light mode, the pink accent in dark mode (never the brown `accent2`).
    static let highlight  = Color(light: 0xFCE2D9, dark: 0xF6B09C)
    /// Main text.
    static let text       = Color(light: 0x14343A, dark: 0xE5F3F3)

    // Derived (not in the palette swatches)

    /// Text and icons on a `primary` fill. White on dark teal, near-black on light aqua.
    static let onPrimary     = Color(light: 0xFFFFFF, dark: 0x0B1D20)
    /// Text and icons on a `highlight` or `accent` fill. Dark in both modes, so it stays readable
    /// on the pink (9.6:1 in dark mode; light text on the pink would be 1.6:1).
    static let onHighlight   = Color(light: 0x14343A, dark: 0x0B1D20)
    /// Secondary text.
    static let textSecondary = text.opacity(0.65)
    /// Hairline card border.
    static let separator     = primary.opacity(0.12)
}


