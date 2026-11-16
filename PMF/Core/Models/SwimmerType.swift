//
//  SwimmerType.swift
//  PMF
//

import Foundation

/// Who a free-swim slot is for. Pending confirmation from the backend (adults-only, seniors).
enum SwimmerType: String, CaseIterable, Hashable, Sendable {
    case allAges
    case adultsOnly
    case family
    case seniors

    var title: String {
        switch self {
        case .allAges:    "All-Ages"
        case .adultsOnly: "Adults-Only"
        case .family:     "Family"
        case .seniors:    "Seniors"
        }
    }
}
