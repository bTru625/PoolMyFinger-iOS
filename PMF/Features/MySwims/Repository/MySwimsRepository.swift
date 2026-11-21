//
//  MySwimsRepository.swift
//  PMF
//

import Foundation

/// Where My Swims gets the user's logged swims. Swap the sample for the backend later
/// (follows `ScheduleRepository`).
protocol MySwimsRepository: Sendable {
    func fetchSwims() async throws -> [LoggedSwim]
}

/// Fictional swims for UI work. Remove once the real repository exists.
struct SampleMySwimsRepository: MySwimsRepository {
    enum Scenario: Sendable {
        case regular, empty
    }

    var scenario: Scenario = .regular
    var now: Date = .now

    func fetchSwims() async throws -> [LoggedSwim] {
        guard scenario == .regular else { return [] }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        // (days ago, minutes, metres)
        let sample: [(Int, Int, Int)] = [
            (1, 45, 1500), (3, 60, 2000), (5, 30, 1000), (8, 50, 1800), (10, 40, 1400),
            (12, 60, 2200), (15, 45, 1600), (17, 30, 1000), (20, 60, 2100), (22, 45, 1500),
            (25, 50, 1700), (33, 45, 1500),
        ]
        return sample.compactMap { daysAgo, minutes, metres in
            guard
                let day = calendar.date(byAdding: .day, value: -daysAgo, to: today),
                let date = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: day)
            else { return nil }
            return LoggedSwim(date: date, minutes: minutes, metres: metres)
        }
    }
}
