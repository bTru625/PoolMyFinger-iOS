//
//  DebugSettings.swift
//  PMF
//
//  Development builds only (#if DEBUG): the switches Profile > Feature Tester sets and the
//  features read, so the tester can change Home and the data layer without importing them.
//  Kept in UserDefaults under "debug.", so they last across launches until reset.
//

#if DEBUG
import Foundation
import Observation

/// Reads the stored switches without the main actor: the data layer (`AppDataSource`,
/// `FixtureServer.shared`) decides at launch, before any view exists.
nonisolated enum DebugDefaults {
    static let usesSampleDataKey = "debug.usesSampleData"
    static let sampleScenarioKey = "debug.sampleScenario"
    static let cfloBoostKey = "debug.cfloBoost"
    static let cfloBaseKey = "debug.cfloBase"
    static let goalOverrideKey = "debug.goalOverride"
    static let showsSampleNoticesKey = "debug.showsSampleNotices"

    /// Unit tests always use their own fixtures, whatever the tester set in the app.
    static var isRunningTests: Bool {
        let environment = ProcessInfo.processInfo.environment
        return environment["XCTestConfigurationFilePath"] != nil || environment["XCTestBundlePath"] != nil
    }

    /// The app answers from the bundled sample data instead of the backend (from the next launch).
    static var usesSampleData: Bool {
        !isRunningTests && UserDefaults.standard.bool(forKey: usesSampleDataKey)
    }

    /// Which sample data the app serves (from the next launch); nil means the regular set.
    static var sampleScenario: FixtureScenario? {
        guard !isRunningTests, let raw = UserDefaults.standard.string(forKey: sampleScenarioKey) else { return nil }
        return FixtureScenario(rawValue: raw)
    }
}

/// The tester's switches, observed by the screens that use them. Changing one that Home shows
/// bumps `revision`, and Home reloads.
@MainActor
@Observable
final class DebugSettings {
    /// Unit tests get their own empty settings, so a switch set in the app can't change them.
    static let shared: DebugSettings = {
        guard DebugDefaults.isRunningTests else { return DebugSettings() }
        let suite = "PMFTests.DebugSettings"
        UserDefaults().removePersistentDomain(forName: suite)
        return DebugSettings(defaults: UserDefaults(suiteName: suite) ?? .standard)
    }()

    /// How Home's top card treats the weekly goal.
    enum GoalOverride: String, CaseIterable, Identifiable {
        /// Whatever the data says.
        case data
        /// Always the goal version (a fictional 3 of 5 swims when there is no goal).
        case on
        /// Always the no-goal version.
        case off

        var id: String { rawValue }

        var label: String {
            switch self {
            case .data: "Use data"
            case .on: "Goal"
            case .off: "No goal"
            }
        }
    }

    /// Added to this week's C.Flo on Home. 0 shows the real score.
    private(set) var cfloBoost: Int
    /// The score the C.Flo animation starts from, in place of last week's. nil uses the real one.
    private(set) var cfloBase: Int?
    /// Home plays the C.Flo animation once more, even if this week's was already shown.
    private var cfloReplayRequested = false
    private(set) var goalOverride: GoalOverride
    /// Home's Notifications card also shows a set of made-up notices.
    private(set) var showsSampleNotices: Bool
    /// Stored for the next launch; the running app keeps what it started with.
    private(set) var usesSampleData: Bool
    private(set) var sampleScenario: FixtureScenario
    /// Goes up whenever something Home shows changes.
    private(set) var revision = 0
    /// A screen opened from the Feature Tester is showing: it gets an "Exit Dev Test" button.
    /// Not stored: a relaunch ends the test.
    private(set) var isInDevTest = false
    /// Goes up when "Exit Dev Test" is tapped; RootView then closes the screen and shows Home.
    private(set) var exitCount = 0

    /// What the running app started with, to tell when a relaunch is needed.
    private let launchedBySwitch = DebugDefaults.usesSampleData
    private let launchedScenario = DebugDefaults.sampleScenario ?? .regular
    /// The scheme's PMF_FIXTURES=1 turns sample data on whatever the switch says.
    private let schemeUsesSampleData = ProcessInfo.processInfo.environment["PMF_FIXTURES"] == "1"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        cfloBoost = defaults.integer(forKey: DebugDefaults.cfloBoostKey)
        cfloBase = defaults.object(forKey: DebugDefaults.cfloBaseKey) as? Int
        goalOverride = defaults.string(forKey: DebugDefaults.goalOverrideKey).flatMap(GoalOverride.init) ?? .data
        showsSampleNotices = defaults.bool(forKey: DebugDefaults.showsSampleNoticesKey)
        usesSampleData = defaults.bool(forKey: DebugDefaults.usesSampleDataKey)
        sampleScenario = defaults.string(forKey: DebugDefaults.sampleScenarioKey).flatMap(FixtureScenario.init) ?? .regular
    }

    /// Also makes Home treat the next load as the first open of the week, so the C.Flo
    /// animation plays again.
    func raiseCFlo(by points: Int) {
        cfloReplayRequested = true
        setCFloBoost(cfloBoost + points)
    }

    func setCFloBoost(_ value: Int) {
        guard value != cfloBoost else { return }
        cfloBoost = value
        defaults.set(value, forKey: DebugDefaults.cfloBoostKey)
        revision += 1
    }

    /// nil goes back to the real previous score.
    func setCFloBase(_ value: Int?) {
        guard value != cfloBase else { return }
        cfloBase = value
        if let value {
            defaults.set(value, forKey: DebugDefaults.cfloBaseKey)
        } else {
            defaults.removeObject(forKey: DebugDefaults.cfloBaseKey)
        }
        revision += 1
    }

    /// Asks Home to play the C.Flo animation the next time it loads.
    func requestCFloReplay() {
        cfloReplayRequested = true
        revision += 1
    }

    /// True once after `requestCFloReplay()`.
    func takeCFloReplay() -> Bool {
        defer { cfloReplayRequested = false }
        return cfloReplayRequested
    }

    func setGoalOverride(_ value: GoalOverride) {
        guard value != goalOverride else { return }
        goalOverride = value
        defaults.set(value.rawValue, forKey: DebugDefaults.goalOverrideKey)
        revision += 1
    }

    func setShowsSampleNotices(_ value: Bool) {
        guard value != showsSampleNotices else { return }
        showsSampleNotices = value
        defaults.set(value, forKey: DebugDefaults.showsSampleNoticesKey)
        revision += 1
    }

    func setUsesSampleData(_ value: Bool) {
        usesSampleData = value
        defaults.set(value, forKey: DebugDefaults.usesSampleDataKey)
    }

    func setSampleScenario(_ value: FixtureScenario) {
        sampleScenario = value
        defaults.set(value.rawValue, forKey: DebugDefaults.sampleScenarioKey)
    }

    /// The sample data switches differ from what the app is running with.
    var needsRelaunch: Bool {
        (!schemeUsesSampleData && usesSampleData != launchedBySwitch)
            || ((usesSampleData || schemeUsesSampleData) && sampleScenario != launchedScenario)
    }

    /// The Feature Tester is about to open a screen over the app.
    func beginDevTest() {
        isInDevTest = true
    }

    /// The screen closed on its own (finished, swiped away): no exit button next time.
    func endDevTest() {
        isInDevTest = false
    }

    /// "Exit Dev Test": close the screen and go to Home.
    func exitDevTest() {
        isInDevTest = false
        exitCount += 1
    }

    /// Clears every tester switch.
    func reset() {
        setCFloBoost(0)
        setCFloBase(nil)
        setGoalOverride(.data)
        setShowsSampleNotices(false)
        setUsesSampleData(false)
        setSampleScenario(.regular)
    }
}
#endif
