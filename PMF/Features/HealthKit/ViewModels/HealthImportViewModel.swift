//
//  HealthImportViewModel.swift
//  PMF
//
//  Drives Connect Apple Health (L1). Connecting shows the iOS permission sheet, then reads
//  the last 90 days of swims. "Only new swims" and saving imported swims to My Swims come later.
//

import Foundation

@MainActor
@Observable
final class HealthImportViewModel {
    enum State: Equatable {
        /// This device has no Apple Health.
        case unavailable
        case notConnected
        case connecting
        /// Permission asked and swims read (the list may be empty).
        case connected
        case failed(String)
    }

    /// How far back the first import reaches (CLAUDE.md section 7.8).
    static let importDays = 90

    private(set) var state: State
    private(set) var swims: [AppleHealthSwim] = []

    private let service: any HealthKitService

    init(service: any HealthKitService) {
        self.service = service
        state = service.isAvailable ? .notConnected : .unavailable
    }

    func connect(now: Date = .now) async {
        guard state != .unavailable, state != .connecting else { return }
        state = .connecting
        do {
            try await service.requestReadAccess()
            let start = Calendar.current.date(byAdding: .day, value: -Self.importDays, to: now) ?? now
            swims = try await service.swims(from: start, to: now)
            state = .connected
        } catch let failure as HealthKitFailure {
            state = failure == .unavailable ? .unavailable : .failed(Self.message(for: failure))
        } catch {
            state = .failed(Self.message(for: .readFailed))
        }
    }

    private static func message(for failure: HealthKitFailure) -> String {
        switch failure {
        case .unavailable: "Apple Health isn't available on this device."
        case .authorizationFailed: "Couldn't connect to Apple Health. Try again."
        case .readFailed: "Couldn't read your swims from Apple Health. Try again."
        case .notBuiltYet: "Apple Health import isn't finished yet."
        }
    }
}
