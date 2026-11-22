//
//  ExerciseDraft.swift
//  PMF
//

import Foundation

/// An exercise being edited (F6), with its numbers as typed text.
struct ExerciseDraft: Hashable {
    let id: UUID
    var stroke: Stroke
    var metres: String
    var durationMinutes: String
    var durationSeconds: String
    /// The Rest toggle. Off by default; the rest time only counts when it's on.
    var hasRest: Bool
    var restMinutes: String
    var restSeconds: String
    var repeatCount: Int

    init(_ exercise: SwimExercise) {
        id = exercise.id
        stroke = exercise.stroke
        metres = exercise.metres.map(String.init) ?? ""
        durationMinutes = exercise.durationSeconds.map { String($0 / 60) } ?? ""
        durationSeconds = exercise.durationSeconds.map { String($0 % 60) } ?? ""
        hasRest = (exercise.restSeconds ?? 0) > 0
        restMinutes = exercise.restSeconds.map { String($0 / 60) } ?? ""
        restSeconds = exercise.restSeconds.map { String($0 % 60) } ?? ""
        repeatCount = exercise.repeatCount
    }

    var exercise: SwimExercise {
        SwimExercise(
            id: id,
            stroke: stroke,
            metres: Self.number(metres),
            durationSeconds: Self.seconds(minutes: durationMinutes, seconds: durationSeconds),
            restSeconds: hasRest ? Self.seconds(minutes: restMinutes, seconds: restSeconds) : nil,
            repeatCount: min(max(repeatCount, SwimExercise.repeatRange.lowerBound), SwimExercise.repeatRange.upperBound)
        )
    }

    var isValid: Bool { exercise.isValid }

    /// A positive whole number, or nil.
    static func number(_ text: String) -> Int? {
        guard let value = Int(text.trimmingCharacters(in: .whitespaces)), value > 0 else { return nil }
        return value
    }

    /// Minutes and seconds as total seconds, or nil when both are empty or zero.
    static func seconds(minutes: String, seconds: String) -> Int? {
        let total = (number(minutes) ?? 0) * 60 + (number(seconds) ?? 0)
        return total > 0 ? total : nil
    }
}

extension SwimExercise {
    /// "400 m · 8:00 · rest 0:30", leaving out what wasn't given.
    var detailText: String {
        var parts: [String] = []
        if let metres { parts.append(SwimTimeText.metres(metres)) }
        if let durationSeconds { parts.append(SwimTimeText.clock(durationSeconds)) }
        if let restSeconds { parts.append("rest \(SwimTimeText.clock(restSeconds))") }
        return parts.joined(separator: " · ")
    }
}

extension Array where Element: Identifiable {
    /// Replaces the element with the same id, or appends it.
    mutating func upsert(_ element: Element) {
        if let index = firstIndex(where: { $0.id == element.id }) {
            self[index] = element
        } else {
            append(element)
        }
    }

    mutating func remove(id: Element.ID) {
        removeAll { $0.id == id }
    }
}
