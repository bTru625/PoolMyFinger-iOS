//
//  GoalSheetViewModel.swift
//  PMF
//

import SwiftUI

/// Drives the set / edit goal bottom sheet (F4). One goal at a time: saving replaces the
/// current goal, whatever its type. The wheels hold the amount in parts (hours and minutes,
/// km and hundreds of metres); `target` puts them back together in the goal's unit.
@MainActor
@Observable
final class GoalSheetViewModel {
    /// Frequency, Time, Distance: the order on the type picker.
    static let kinds: [WeeklyGoal.Kind] = [.swims, .duration, .distance]
    /// How long a quick raise shows the wheels at the new value before saving.
    static let raisePause: Duration = .milliseconds(750)

    /// The goal being edited; nil when setting a first goal.
    let existing: WeeklyGoal?
    var kind: WeeklyGoal.Kind {
        get { storedKind }
        set {
            guard newValue != storedKind else { return }
            storedKind = newValue
            // Back to the current goal's amount on its own type, the default on the others.
            if let existing, existing.kind == newValue {
                setTarget(existing.target)
            } else {
                setTarget(newValue.defaultTarget)
            }
        }
    }
    /// True while a quick raise or a save is under way: Save, the raise buttons, the type
    /// picker and the wheels are disabled, and the sheet can't be swiped away.
    private(set) var isBusy = false
    private(set) var errorMessage: String?

    // Wheel values.
    var swims = 2
    var hours: Int {
        get { storedHours }
        set {
            storedHours = newValue
            // No 0 hrs 0 min goal.
            if newValue == 0 && minutes == 0 { minutes = 15 }
        }
    }
    /// 0, 15, 30 or 45.
    var minutes = 0
    var kilometres: Int {
        get { storedKilometres }
        set {
            storedKilometres = newValue
            // No 0 km 0 m goal.
            if newValue == 0 && hundredMetres == 0 { hundredMetres = 1 }
        }
    }
    /// 0–9, in hundreds of metres.
    var hundredMetres = 0

    private var storedKind: WeeklyGoal.Kind
    private var storedHours = 1
    private var storedKilometres = 2

    init(existing: WeeklyGoal?) {
        self.existing = existing
        let kind = existing?.kind ?? .swims
        storedKind = kind
        setTarget(existing?.target ?? kind.defaultTarget)
    }

    var title: String { existing == nil ? "Set a weekly goal" : "Edit my goal" }
    var saveTitle: String { existing == nil ? "Set goal" : "Save goal" }

    // MARK: Wheel options

    let swimOptions = Array(WeeklyGoal.Kind.swims.targetRange)
    let hourOptions = Array(0...20)
    /// No 0 when hours is 0.
    var minuteOptions: [Int] { hours == 0 ? [15, 30, 45] : [0, 15, 30, 45] }
    let kilometreOptions = Array(0...50)
    /// No 0 when kilometres is 0.
    var hundredMetreOptions: [Int] { kilometres == 0 ? Array(1...9) : Array(0...9) }

    // MARK: The goal

    /// The wheels' amount in the current type's unit: swims, minutes or metres.
    var target: Int {
        switch kind {
        case .swims: swims
        case .duration: hours * 60 + minutes
        case .distance: kilometres * 1_000 + hundredMetres * 100
        }
    }

    var draft: WeeklyGoal { WeeklyGoal(kind: kind, target: target) }

    /// Moves the current type's wheels to `value` (clamped to the wheels' range, and to whole
    /// 15 minutes or 100 m).
    func setTarget(_ value: Int) {
        let value = min(max(value, kind.targetRange.lowerBound), kind.targetRange.upperBound)
        switch kind {
        case .swims:
            swims = value
        case .duration:
            let rounded = (value / 15) * 15
            minutes = rounded % 60
            hours = rounded / 60
        case .distance:
            let rounded = (value / 100) * 100
            hundredMetres = (rounded % 1_000) / 100
            kilometres = rounded / 1_000
        }
    }

    // MARK: Quick raise

    struct QuickRaise: Identifiable, Hashable {
        let step: Int
        let label: String
        /// The goal after the raise.
        let goal: WeeklyGoal
        var id: Int { step }
    }

    /// The raise buttons: only when editing, only on the current goal's own type, and only
    /// those that stay within the wheels' range.
    var quickRaises: [QuickRaise] {
        guard let existing, existing.kind == kind else { return [] }
        return kind.raiseSteps.compactMap { step in
            let raised = existing.target + step
            guard raised <= kind.targetRange.upperBound else { return nil }
            return QuickRaise(step: step, label: kind.raiseLabel(step), goal: WeeklyGoal(kind: kind, target: raised))
        }
    }

    // MARK: Saving

    /// Saves the wheels' goal. Returns true when saved, so the sheet can close.
    func save(with store: (WeeklyGoal) async throws -> Void) async -> Bool {
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            try await store(draft)
            return true
        } catch {
            errorMessage = "Couldn't save your goal. Try again."
            return false
        }
    }

    /// A quick raise: disables Save, moves the wheels to the raised goal, waits 0.75 s so the
    /// swimmer sees the new value, then saves. Returns true when saved.
    func raise(_ raise: QuickRaise, with store: (WeeklyGoal) async throws -> Void) async -> Bool {
        isBusy = true
        errorMessage = nil
        withAnimation { setTarget(raise.goal.target) }
        try? await Task.sleep(for: Self.raisePause)
        return await save(with: store)
    }
}
