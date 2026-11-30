//
//  ScheduleRoute.swift
//  PMF
//

import Foundation

/// Pages pushed inside the Swim Times NavigationStack, other than pool detail (`Pool`).
/// Plan a swim is a sheet (`planSwimSheet`), not a pushed page.
enum ScheduleRoute: Hashable {
    case reportProblem(Pool)
}
