//
//  PMFSegmentedAppearance.swift
//  PMF
//

import SwiftUI
import UIKit

/// Colours the system segmented pickers (Month / All Time, Swims / Time / Distance, the
/// appearance picker) in the app's palette. The pickers keep their default look and size;
/// only the colours change: a quiet `tint` track, a `primary` teal selected segment, and
/// text in `onPrimary` (selected) or `text` (not selected).
enum PMFSegmentedAppearance {
    /// Call once at launch (PMFApp).
    @MainActor
    static func apply() {
        let control = UISegmentedControl.appearance()
        control.backgroundColor = UIColor(PMFColor.tint)
        control.selectedSegmentTintColor = UIColor(PMFColor.primary)
        control.setTitleTextAttributes([.foregroundColor: UIColor(PMFColor.onPrimary)], for: .selected)
        control.setTitleTextAttributes([.foregroundColor: UIColor(PMFColor.text)], for: .normal)
    }
}
