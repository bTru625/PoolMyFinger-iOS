//
//  ScheduleRoute.swift
//  PMF
//

import Foundation

/// Pages pushed inside the Swim Times NavigationStack, other than pool detail (`Pool`)
/// and Plan a swim (`PlanSwimRequest`).
enum ScheduleRoute: Hashable {
    case reportProblem(Pool)
}
