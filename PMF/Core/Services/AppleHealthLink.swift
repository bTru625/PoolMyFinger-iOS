//
//  AppleHealthLink.swift
//  PMF
//
//  What other features need to know about Apple Health without importing the HealthKit
//  feature: whether this account connected it, and a counter that goes up whenever a sync
//  added or changed logged swims (My Swims and Home reload on it). RootView owns one and puts
//  it in the environment; the HealthKit feature keeps it up to date.
//

import Observation

@MainActor
@Observable
final class AppleHealthLink {
    /// True once the signed-in account connected Apple Health on this phone.
    var isConnected = false
    /// Goes up each time a sync added or replaced logged swims.
    private(set) var swimsChanged = 0

    func noteSwimsChanged() {
        swimsChanged += 1
    }
}
