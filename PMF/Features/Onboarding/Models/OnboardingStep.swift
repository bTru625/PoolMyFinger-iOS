//
//  OnboardingStep.swift
//  PMF
//

import Foundation

/// The pages of new-user onboarding, in order. The progress indicator shows `number` of `count`.
enum OnboardingStep: Int, CaseIterable, Hashable, Sendable {
    /// Name and username.
    case profile
    /// A weekly goal, or later.
    case goal
    /// Connect Apple Health, or skip (placeholder until Phase 2).
    case health

    static var count: Int { allCases.count }

    /// 1-based, for "Step 2 of 3".
    var number: Int { rawValue + 1 }
    var previous: OnboardingStep? { OnboardingStep(rawValue: rawValue - 1) }
    var next: OnboardingStep? { OnboardingStep(rawValue: rawValue + 1) }
}
