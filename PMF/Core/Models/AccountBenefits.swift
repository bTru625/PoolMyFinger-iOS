//
//  AccountBenefits.swift
//  PMF
//
//  What the app offers, as the first-launch welcome (A1) lists it (wording decided
//  2026-12-05). Guest Profile's "Swim with an account" card shows the two that need an account,
//  so the two screens never say it differently.
//

import Foundation

struct AccountBenefit: Identifiable, Hashable, Sendable {
    let symbol: String
    let title: String
    let detail: String

    var id: String { title }

    static let findFreeSwims = AccountBenefit(
        symbol: "figure.pool.swim",
        title: "Find free swims",
        detail: "Find times to swim for free at any Montréal public pool, filter by day, time, and area."
    )
    static let scheduleSwims = AccountBenefit(
        symbol: "calendar.badge.plus",
        title: "Schedule your swims",
        detail: "Save swims, connect your calendars, and plan swims with your Swim Buddies."
    )
    static let buildConsistency = AccountBenefit(
        symbol: "chart.bar.fill",
        title: "Build Consistency",
        detail: "Log your swims, achieve your goals, establish your flow!"
    )

    /// The first-launch welcome's list.
    static let welcome = [findFreeSwims, scheduleSwims, buildConsistency]
    /// What an account adds (guest Profile).
    static let withAccount = [scheduleSwims, buildConsistency]
}
