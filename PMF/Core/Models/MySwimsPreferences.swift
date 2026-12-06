//
//  MySwimsPreferences.swift
//  PMF
//

import Foundation

/// Settings for the My Swims tab kept on the phone.
nonisolated enum MySwimsPreferences {
    /// Whether My Swims shows the "Connect Apple Health" button (default on). Turned off by
    /// long-pressing the button, back on from the Apple Health page in Profile.
    static let showsConnectHealthKey = "showsConnectHealthOnMySwims"
}
