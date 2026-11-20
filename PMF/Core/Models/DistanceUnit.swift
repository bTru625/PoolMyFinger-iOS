//  LEGACY! Only using metres now. 
//
//  DistanceUnit.swift
//  PMF
//

import Foundation

/// How distances are entered and shown (Profile > Preferences, P3). Saved on the phone.
/// One length is the pool's length (25 m unless the user changes it when logging a swim).
enum DistanceUnit: String, CaseIterable, Identifiable, Sendable {
    case metres
    case lengths

    /// AppStorage key, shared by Preferences (sets it) and the My Swims tab (reads it).
    static let storageKey = "distanceUnit"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .metres:  "Metres"
        case .lengths: "Lengths"
        }
    }
}
