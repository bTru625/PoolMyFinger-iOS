//
//  FixtureShift.swift
//  PMF
//
//  Keeps fixed fixture files current. The files are written for `FixtureServer.referenceDay`;
//  on load every calendar date ("2026-11-25") and timestamp ("2026-11-21T12:00:00-05:00")
//  moves by the same number of whole days (keeping its Montréal wall-clock time), and every
//  "weekday" value moves with it. A Wednesday slot cancelled on a Wednesday stays consistent
//  whatever day you run the app; only the fictional schedule's days rotate.
//  "week_start" values move by whole weeks, so they stay on the first day of a week.
//

import Foundation

nonisolated struct FixtureShift: Sendable {
    /// Whole days from the reference day to today (negative before it).
    let days: Int
    let calendar: Calendar

    init(referenceDay: String, now: Date, calendar: Calendar = WireFormat.montreal) {
        self.calendar = calendar
        if let reference = WireFormat.day(referenceDay, calendar: calendar) {
            days = calendar.dateComponents([.day], from: reference, to: calendar.startOfDay(for: now)).day ?? 0
        } else {
            days = 0
        }
    }

    /// The days shift rounded down to whole weeks.
    var weeks: Int {
        Int((Double(days) / 7).rounded(.down)) * 7
    }

    /// A copy of a parsed JSON value (from `JSONSerialization`) with its dates moved.
    func apply(to value: Any) -> Any {
        shifted(value, key: nil)
    }

    /// An ISO 8601 timestamp in Montréal time, like the backend writes.
    func timestamp(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        formatter.timeZone = calendar.timeZone
        return formatter.string(from: date)
    }

    private func shifted(_ value: Any, key: String?) -> Any {
        switch value {
        case let object as [String: Any]:
            var copy: [String: Any] = [:]
            for (childKey, child) in object {
                copy[childKey] = shifted(child, key: childKey)
            }
            return copy
        case let array as [Any]:
            return array.map { shifted($0, key: key) }
        case let text as String:
            return shiftedText(text, key: key)
        default:
            return value
        }
    }

    private func shiftedText(_ text: String, key: String?) -> String {
        if key == "weekday", let index = WireFormat.weekdays.firstIndex(of: text) {
            return WireFormat.weekdays[((index + days) % 7 + 7) % 7]
        }
        let amount = key == "week_start" ? weeks : days
        guard amount != 0 else { return text }
        if text.count == 10, let day = WireFormat.day(text, calendar: calendar) {
            guard let moved = calendar.date(byAdding: .day, value: amount, to: day) else { return text }
            return WireFormat.dayString(moved, calendar: calendar)
        }
        if text.count >= 20, text.contains("T"), let date = JSONCoding.parseDate(text) {
            guard let moved = calendar.date(byAdding: .day, value: amount, to: date) else { return text }
            return timestamp(moved)
        }
        return text
    }
}

/// Reads the bundled fixture files (`PMF/Resources/Fixtures/<name>.json`).
nonisolated enum FixtureFiles {
    static func data(named name: String) throws -> Data {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json")
            ?? Bundle.main.url(forResource: name, withExtension: "json", subdirectory: "Fixtures")
        else { throw FixtureError.missingFile(name) }
        return try Data(contentsOf: url)
    }

    /// The file parsed with `JSONSerialization`, dates shifted.
    static func json(named name: String, shift: FixtureShift) throws -> Any {
        let object = try JSONSerialization.jsonObject(with: data(named: name), options: [.fragmentsAllowed])
        return shift.apply(to: object)
    }
}

nonisolated enum FixtureError: Error, CustomStringConvertible {
    case missingFile(String)

    var description: String {
        switch self {
        case .missingFile(let name): "\(name).json is not in the app bundle (PMF/Resources/Fixtures)"
        }
    }
}
