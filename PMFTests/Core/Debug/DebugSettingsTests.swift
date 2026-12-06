//
//  DebugSettingsTests.swift
//  PMFTests
//
//  The Feature Tester's switches (development builds) and the C.Flo raise on Home.
//

#if DEBUG
import Foundation
import Testing
@testable import PMF

@MainActor
struct DebugSettingsTests {
    private func settings() -> DebugSettings {
        let suite = "PMFTests.DebugSettingsTests.\(UUID().uuidString)"
        return DebugSettings(defaults: UserDefaults(suiteName: suite)!)
    }

    private var calendar: Calendar { .backendWeeks }

    private func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    @Test func switchesHomeShowsBumpTheRevision() {
        let model = settings()
        model.raiseCFlo(by: 10)
        model.setGoalOverride(.on)
        model.setShowsSampleNotices(true)
        model.setShowsSampleNotices(true)
        #expect(model.cfloBoost == 10)
        #expect(model.revision == 3)
    }

    @Test func resetClearsEverything() {
        let model = settings()
        model.raiseCFlo(by: 50)
        model.setGoalOverride(.off)
        model.setSampleScenario(.empty)
        model.reset()
        #expect(model.cfloBoost == 0)
        #expect(model.goalOverride == .data)
        #expect(model.sampleScenario == .regular)
        #expect(!model.usesSampleData)
    }

    @Test func testsNeverSeeTheAppsSwitches() {
        #expect(DebugSettings.shared.cfloBoost == 0)
        #expect(DebugSettings.shared.goalOverride == .data)
        #expect(!DebugSettings.shared.showsSampleNotices)
        #expect(DebugDefaults.sampleScenario == nil)
    }

    @Test func raisingAddsToThisWeeksScore() {
        let now = day(2026, 12, 2)
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: now)!.start
        let history = [CFloEntry(weekStart: day(2026, 11, 23), rating: 1040), CFloEntry(weekStart: thisWeek, rating: 1050)]
        let raised = APIHomeRepository.raising(history, by: 10, now: now, calendar: calendar)
        #expect(raised.map(\.rating) == [1040, 1060])
    }

    @Test func raisingStartsThisWeekFromTheLatestScore() {
        let now = day(2026, 12, 2)
        let raised = APIHomeRepository.raising([CFloEntry(weekStart: day(2026, 11, 23), rating: 1040)], by: 50, now: now, calendar: calendar)
        #expect(raised.map(\.rating) == [1040, 1090])
        #expect(APIHomeRepository.raising([], by: 50, now: now, calendar: calendar).map(\.rating) == [1050])
        #expect(APIHomeRepository.raising([], by: 0, now: now, calendar: calendar).isEmpty)
    }
}
#endif
