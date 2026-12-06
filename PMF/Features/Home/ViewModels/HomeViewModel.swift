//
//  HomeViewModel.swift
//  PMF
//

import Foundation

/// The two views of the consistency tracker on Home.
enum ConsistencyTab: String, CaseIterable, Identifiable, Hashable {
    case month
    case allTime

    var id: Self { self }

    var title: String {
        switch self {
        case .month:    "Month"
        case .allTime: "All Time"
        }
    }
}

/// One day in the Month grid.
struct CalendarDayCell: Identifiable, Hashable {
    /// Start of the day.
    let date: Date
    let day: Int
    let swam: Bool
    let isToday: Bool
    /// Time and distance logged that day.
    var minutes = 0
    var metres = 0
    /// The day's first planned swim (merged across back-to-back sessions), if any.
    var plannedSwimID: UUID?
    var plannedStart: Date?
    /// The planned swim is over and wasn't logged (the day isn't a swam day).
    var plannedIsPast = false
    var plannedEnd: Date?
    var plannedPoolName: String?
    /// Swim Buddies are coming to the planned swim.
    var plannedHasBuddies = false
    /// The pool of the day's first logged swim.
    var loggedPoolName: String?

    var id: Date { date }
    var hasPlannedSwim: Bool { plannedSwimID != nil }
}

/// The current month laid out as a calendar grid.
struct CalendarMonth: Hashable {
    let monthStart: Date
    /// Very short weekday names, starting on the calendar's first weekday.
    let weekdaySymbols: [String]
    /// nil cells are the blanks before the 1st.
    let cells: [CalendarDayCell?]
    /// Time and distance swum in the month.
    var minutes = 0
    var metres = 0

    var swimDayCount: Int { cells.compactMap { $0 }.filter(\.swam).count }
}

/// Swims in one calendar month, for the All Time chart.
struct MonthlySwimCount: Identifiable, Hashable {
    let monthStart: Date
    let count: Int
    /// The current month, still in progress.
    let isCurrent: Bool
    /// "2026-11". Also the chart's x value, so months stay unique across years.
    let id: String
}

/// Home dashboard (H1): C.Flo score, its phrase, and the consistency tracker.
@MainActor
@Observable
final class HomeViewModel {
    private(set) var dashboard: HomeDashboard = .empty
    private(set) var hasLoaded = false
    var trackerTab: ConsistencyTab = .month

    private let repository: HomeRepository
    private let noticesRepository: NoticesRepository

    /// The C.Flo rise to play on the card now, or nil. Set once a week (the first time Home loads
    /// with a higher score than before), and cleared by `finishCFloChange()` when it has played.
    private(set) var cfloChange: CFloChange?
    /// Whose "already shown this week" mark to use. Set by the view before loading.
    var userID: UUID?
    private let changeLog: CFloChangeLog

    /// Notices from the backend to show (unread, or a question not answered yet), swim invites
    /// and Swim Buddy requests included.
    private(set) var notices: [AppNotice] = []
    /// Why the last action on a notice, invite or swim failed; nil when it worked.
    var actionError: String?
    #if DEBUG
    /// Sample notices answered or cleared this session (development builds).
    var clearedSamples: Set<UUID> = []
    #endif

    /// Home's leaderboard card, buddies first; empty when the user can see no board.
    private(set) var leaderboardLines: [LeaderboardCardLine] = []
    private let leaderboardRepository: LeaderboardRepository

    init(
        repository: HomeRepository = APIHomeRepository(),
        notices: NoticesRepository = APINoticesRepository(),
        leaderboards: LeaderboardRepository = APILeaderboardRepository(),
        changeLog: CFloChangeLog = CFloChangeLog()
    ) {
        self.changeLog = changeLog
        self.repository = repository
        self.noticesRepository = notices
        self.leaderboardRepository = leaderboards
    }

    /// Loads the card's lines for the boards the user can see (`LeaderboardSettings.visibleBoards`).
    /// A board that fails to load is left out; with none, the card is hidden.
    func loadLeaderboards(_ visible: [LeaderboardBoard]) async {
        var lines: [LeaderboardCardLine] = []
        for board in visible {
            if let leaderboard = try? await leaderboardRepository.fetch(board) {
                lines.append(LeaderboardCardLine(leaderboard))
            }
        }
        leaderboardLines = lines
    }

    func load() async {
        dashboard = (try? await repository.fetchDashboard()) ?? .empty
        updateCFloChange()
        if let fetched = try? await noticesRepository.fetchNotices() {
            // An invite to a swim that is over can't be answered; the backend removes these too.
            notices = fetched.filter { notice in
                guard notice.asksQuestion, let swim = notice.invitedSwim else { return true }
                return swim.endsAt > Date.now
            }
        }
        #if DEBUG
        notices += sampleNotices
        #endif
        hasLoaded = true
    }

    // MARK: Notices, invites and planned swims

    /// Answers a swim invite notice. True when it worked.
    @discardableResult
    func answer(_ notice: AppNotice, with answer: InviteAnswer) async -> Bool {
        guard case .swimInvite(let inviteID) = notice.kind else { return false }
        return await answerQuestion(notice) {
            switch answer {
            case .accept: try await self.noticesRepository.acceptInvite(inviteID)
            case .decline: try await self.noticesRepository.declineInvite(inviteID)
            }
        }
    }

    /// Answers a Swim Buddy request notice. True when it worked.
    @discardableResult
    func answer(_ notice: AppNotice, with answer: BuddyRequestAnswer) async -> Bool {
        guard case .buddyRequest(let buddyID) = notice.kind else { return false }
        return await answerQuestion(notice) {
            try await self.noticesRepository.answerBuddyRequest(buddyID, with: answer)
        }
    }

    /// Marks an information notice as read.
    func dismiss(_ notice: AppNotice) async {
        #if DEBUG
        if clearSample(notice) { return }
        #endif
        await perform { try await self.noticesRepository.markRead([notice.id]) }
    }

    /// Answers a calendar notice. Each answer also marks it read.
    func answer(_ notice: AppNotice, with answer: CalendarNoticeAnswer) async {
        guard let swimID = notice.swimID else { return }
        await perform {
            switch answer {
            case .putBack: try await self.noticesRepository.restoreEvent(swimID: swimID)
            case .keepOff: try await self.noticesRepository.dismissEvent(swimID: swimID)
            case .cancelSwim: try await self.noticesRepository.cancelSwim(swimID, scope: .this)
            }
            try await self.noticesRepository.markRead([notice.id])
        }
    }

    /// One of the user's planned swims by id. A joined swim is found by any of its parts.
    func plannedSwim(_ id: UUID) -> ScheduledSwim? {
        let swims = ScheduledSwim.mergingJoins(dashboard.scheduledSwims)
        if let swim = swims.first(where: { $0.id == id }) { return swim }
        guard let part = dashboard.scheduledSwims.first(where: { $0.id == id }), let joinID = part.joinID else { return nil }
        return swims.first { $0.joinID == joinID }
    }

    /// The swim was already logged (its log links to it). A joined swim counts when any part was.
    func hasLogged(_ swim: ScheduledSwim) -> Bool {
        var ids: Set<UUID> = [swim.id]
        if let joinID = swim.joinID {
            ids.formUnion(dashboard.scheduledSwims.filter { $0.joinID == joinID }.map(\.id))
        }
        return !ids.isDisjoint(with: dashboard.loggedPlannedSwimIDs)
    }

    /// The pool behind a swim, for its address and map. nil when it can't be loaded.
    func pool(for id: UUID) async -> Pool? {
        try? await noticesRepository.fetchPool(id)
    }

    func notice(_ id: UUID) -> AppNotice? {
        notices.first { $0.id == id }
    }

    /// The swim a notice is about, for its card: the invite's swim, or the user's own planned swim
    /// the notice points at. nil when there is none (or it is no longer planned).
    func swimSummary(for notice: AppNotice) -> NoticeSwimSummary? {
        if let invited = notice.invitedSwim { return invited }
        guard let id = notice.swimID, let swim = plannedSwim(id) else { return nil }
        return NoticeSwimSummary(swim)
    }

    func cancel(_ swim: ScheduledSwim, scope: PlannedSwimDeleteScope) async {
        await perform { try await self.noticesRepository.cancelSwim(swim.id, scope: scope) }
    }

    func buddiesToInvite() async -> [SwimBuddy] {
        (try? await noticesRepository.fetchBuddies()) ?? []
    }

    func invite(_ buddyIDs: [UUID], to swim: ScheduledSwim) async -> Bool {
        do {
            try await noticesRepository.invite(buddyIDs, to: swim.id)
            return true
        } catch {
            actionError = Self.message(for: error)
            return false
        }
    }

    /// Runs an answer, then marks the notice read (the backend resolves it). An invite or request
    /// that has gone away is marked read too, so it leaves the card, and says why.
    private func answerQuestion(_ notice: AppNotice, _ work: @escaping () async throws -> Void) async -> Bool {
        #if DEBUG
        if clearSample(notice) { return true }
        #endif
        var worked = false
        var isGone = false
        do {
            try await work()
            worked = true
            actionError = nil
        } catch {
            actionError = Self.message(for: error)
            let code = (error as? APIError)?.code ?? ""
            isGone = ["invite_no_longer_available", "request_no_longer_available"].contains(code)
        }
        if worked || isGone {
            try? await noticesRepository.markRead([notice.id])
        }
        await load()
        return worked
    }

    private func perform(_ work: @escaping () async throws -> Void) async {
        do {
            try await work()
            actionError = nil
        } catch {
            actionError = Self.message(for: error)
        }
        await load()
    }

    static func message(for error: Error) -> String {
        switch (error as? APIError)?.code {
        case "invite_no_longer_available": "This invite is no longer available."
        case "request_no_longer_available": "This request is no longer available."
        case "not_buddies": "You can only invite your Swim Buddies."
        case "calendar_not_connected", "calendar_needs_reconnect": "Reconnect Google Calendar in Profile, then try again."
        default: (error as? APIError)?.message ?? "Something went wrong. Try again in a moment."
        }
    }

    var hasGoal: Bool { dashboard.hasGoal }

    /// Shows `goal` (from the shared `GoalStore`) as the swimmer's goal, in place of the one in
    /// the dashboard data. Called after loading and whenever the goal is saved.
    func applyGoal(_ goal: WeeklyGoal?) {
        dashboard.weeklyGoal = goal
        updateCFloChange()
    }

    /// Queues the C.Flo animation when the score rose and this week's rise hasn't been shown yet.
    /// It's marked shown as it's queued, so later reloads don't play it again. The score is
    /// hidden without a goal, so nothing plays then.
    private func updateCFloChange() {
        guard cfloChange == nil, cflo != nil else { return }
        var base: Int?
        var replay = false
        #if DEBUG
        base = DebugSettings.shared.cfloBase
        replay = DebugSettings.shared.takeCFloReplay()
        #endif
        guard let change = CFloChange.latest(in: dashboard.cfloHistory, base: base) else { return }
        guard replay || !changeLog.hasShown(change, userID: userID) else { return }
        changeLog.markShown(change, userID: userID)
        cfloChange = change
    }

    /// The card finished playing the animation.
    func finishCFloChange() {
        cfloChange = nil
    }

    #if DEBUG
    /// Development builds only: Profile > Feature Tester can force Home's top card into its goal
    /// or no-goal version, whatever the data says (`DebugSettings.goalOverride`). nil uses the data.
    var debugHasGoal: Bool? {
        switch DebugSettings.shared.goalOverride {
        case .data: nil
        case .on: true
        case .off: false
        }
    }
    #endif

    /// Progress toward this week's goal, or nil when there is no goal.
    var weeklyGoal: WeeklyGoalProgress? {
        #if DEBUG
        if let forced = debugHasGoal {
            guard forced else { return nil }
            // Forced on without a goal in the data: show a fictional one (3 of 5 swims).
            return WeeklyGoalProgress(
                goal: dashboard.weeklyGoal ?? WeeklyGoal(kind: .swims, target: 5),
                progress: dashboard.weeklyGoal == nil ? WeekProgress(swims: 3, metres: 7_400, minutes: 150) : dashboard.weekProgress
            )
        }
        #endif
        return dashboard.weeklyGoal.map { WeeklyGoalProgress(goal: $0, progress: dashboard.weekProgress) }
    }

    /// The latest C.Flo, or nil (no goal, or no score yet).
    var cflo: Int? {
        guard weeklyGoal != nil else { return nil }
        return dashboard.cfloHistory.max(by: { $0.weekStart < $1.weekStart })?.rating
    }

    /// "" when there is no C.Flo history; the view then shows nothing at all.
    var phrase: String {
        guard dashboard.hasGoal else { return "" }
        return CFloPhrases.phrase(for: dashboard.cfloHistory)
    }

    /// "Welcome back Test" for someone with logged swims or C.Flo history, "Welcome Test" for
    /// a newcomer. Without a known name: just "Welcome back" / "Welcome".
    var welcomeText: String {
        let isReturning = !dashboard.swims.isEmpty || !dashboard.cfloHistory.isEmpty
        let greeting = isReturning ? "Welcome back" : "Welcome"
        guard let name = dashboard.firstName, !name.isEmpty else { return greeting }
        return "\(greeting) \(name)"
    }

    /// Text for the card beside the C.Flo score: the phrase, or (before there is a score) what
    /// to do to get one. "" shows no card.
    var cfloNote: String {
        let phrase = self.phrase
        if !phrase.isEmpty { return phrase }
        guard cflo == nil else { return "" }
        return hasGoal
            ? "Your C.Flo appears after your first week with a goal."
            : "Set a weekly swim goal to start your C.Flo."
    }

    /// The swim shown on the Next swim card: the soonest planned swim that hasn't ended
    /// (one in progress still counts).
    func nextSwim(at now: Date) -> ScheduledSwim? {
        plannedSwims(at: now).first
    }

    /// Planned swims after the next one, soonest first.
    func upcomingSwims(at now: Date) -> [ScheduledSwim] {
        Array(plannedSwims(at: now).dropFirst())
    }

    private func plannedSwims(at now: Date) -> [ScheduledSwim] {
        dashboard.scheduledSwims
            .filter { $0.status == .planned && $0.endsAt > now }
            .sorted { $0.startsAt < $1.startsAt }
    }

    /// The month containing `now`, with a filled day for each day that has a swim.
    func month(containing now: Date, calendar: Calendar = .current) -> CalendarMonth {
        let monthStart = calendar.dateInterval(of: .month, for: now)?.start ?? calendar.startOfDay(for: now)
        let dayCount = calendar.range(of: .day, in: .month, for: monthStart)?.count ?? 30
        let swimDays = Set(dashboard.swims.map { calendar.startOfDay(for: $0) })
        let today = calendar.startOfDay(for: now)
        var loggedByDay: [Date: (minutes: Int, metres: Int)] = [:]
        var loggedPoolByDay: [Date: (date: Date, name: String)] = [:]
        for amount in dashboard.swimAmounts {
            let day = calendar.startOfDay(for: amount.date)
            loggedByDay[day, default: (0, 0)].minutes += amount.minutes
            loggedByDay[day, default: (0, 0)].metres += amount.metres
            if let name = amount.poolName, loggedPoolByDay[day].map({ amount.date < $0.date }) ?? true {
                loggedPoolByDay[day] = (amount.date, name)
            }
        }
        // The earliest planned swim of each day.
        var plannedByDay: [Date: ScheduledSwim] = [:]
        for swim in ScheduledSwim.mergingJoins(dashboard.scheduledSwims) where swim.status == .planned {
            let day = calendar.startOfDay(for: swim.startsAt)
            if let existing = plannedByDay[day], existing.startsAt <= swim.startsAt { continue }
            plannedByDay[day] = swim
        }

        let leadingBlanks = (calendar.component(.weekday, from: monthStart) - calendar.firstWeekday + 7) % 7
        let days: [CalendarDayCell] = (0..<dayCount).compactMap { offset -> CalendarDayCell? in
            guard let date = calendar.date(byAdding: .day, value: offset, to: monthStart) else { return nil }
            return CalendarDayCell(
                date: date,
                day: offset + 1,
                swam: swimDays.contains(date),
                isToday: date == today,
                minutes: loggedByDay[date]?.minutes ?? 0,
                metres: loggedByDay[date]?.metres ?? 0,
                plannedSwimID: plannedByDay[date]?.id,
                plannedStart: plannedByDay[date]?.startsAt,
                plannedIsPast: plannedByDay[date].map { $0.endsAt <= now } ?? false,
                plannedEnd: plannedByDay[date]?.endsAt,
                plannedPoolName: plannedByDay[date]?.poolName,
                plannedHasBuddies: plannedByDay[date].map { !$0.swimmingWith.isEmpty } ?? false,
                loggedPoolName: loggedPoolByDay[date]?.name
            )
        }

        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let shift = calendar.firstWeekday - 1
        let ordered = Array(symbols[shift...] + symbols[..<shift])

        let inMonth = dashboard.swimAmounts.filter {
            calendar.dateInterval(of: .month, for: $0.date)?.start == monthStart
        }
        return CalendarMonth(
            monthStart: monthStart,
            weekdaySymbols: ordered,
            cells: [CalendarDayCell?](repeating: nil, count: leadingBlanks) + days.map { Optional($0) },
            minutes: inMonth.reduce(0) { $0 + $1.minutes },
            metres: inMonth.reduce(0) { $0 + $1.metres }
        )
    }

    /// Swims per month from the first month with a swim through the current month,
    /// including months with none. Empty when nothing has been logged.
    func monthlyCounts(through now: Date, calendar: Calendar = .current) -> [MonthlySwimCount] {
        guard
            let first = dashboard.swims.min(),
            let firstMonth = calendar.dateInterval(of: .month, for: first)?.start,
            let currentMonth = calendar.dateInterval(of: .month, for: now)?.start
        else { return [] }

        var countsByMonth: [Date: Int] = [:]
        for swim in dashboard.swims {
            if let month = calendar.dateInterval(of: .month, for: swim)?.start {
                countsByMonth[month, default: 0] += 1
            }
        }

        var result: [MonthlySwimCount] = []
        var month = firstMonth
        while month <= currentMonth {
            let parts = calendar.dateComponents([.year, .month], from: month)
            result.append(MonthlySwimCount(
                monthStart: month,
                count: countsByMonth[month] ?? 0,
                isCurrent: month == currentMonth,
                id: String(format: "%04d-%02d", parts.year ?? 0, parts.month ?? 0)
            ))
            guard let next = calendar.date(byAdding: .month, value: 1, to: month) else { break }
            month = next
        }
        return result
    }

    /// Top of the All Time chart's y axis: one more than the best month.
    static func chartYMax(for counts: [MonthlySwimCount]) -> Int {
        (counts.map(\.count).max() ?? 0) + 1
    }
}

#if DEBUG
// MARK: - Sample notices (development builds)

extension HomeViewModel {
    /// Made-up notices Profile > Feature Tester can add to the Notifications card, one of each
    /// kind that isn't about Google Calendar. Answering one only clears it here.
    static let sampleNoticeIDs: [UUID] = (1...5).map { UUID(uuidString: "00000000-0000-4000-8000-0000000d000\($0)")! }

    var sampleNotices: [AppNotice] {
        guard DebugSettings.shared.showsSampleNotices else { return [] }
        let ids = Self.sampleNoticeIDs
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: .now) ?? .now
        let invitedStart = calendar.date(bySettingHour: 17, minute: 0, second: 0, of: tomorrow) ?? tomorrow
        // The user's own next planned swim, for the notices that point at one.
        let ownSwimID = plannedSwims(at: .now).first?.id
        let all = [
            AppNotice(id: ids[0], kind: .swimInvite(inviteID: ids[0]), swimID: nil,
                      message: "Test Ana invited you to swim at Piscine Test Ville-Marie tomorrow at 5:00 pm.",
                      createdAt: .now, isRead: false, isResolved: false, fromUsername: "test_ana",
                      fromDisplayName: "Test Ana",
                      invitedSwim: NoticeSwimSummary(
                          poolName: "Piscine Test Ville-Marie",
                          startsAt: invitedStart, endsAt: invitedStart.addingTimeInterval(5_400))),
            AppNotice(id: ids[1], kind: .buddyRequest(buddyID: ids[1]), swimID: nil,
                      message: "Test Ben wants to be your Swim Buddy.",
                      createdAt: .now, isRead: false, isResolved: false, fromUsername: "test_ben"),
            AppNotice(id: ids[2], kind: .info, swimID: ownSwimID, message: "Test Chloé can't make it anymore.",
                      createdAt: .now, isRead: false, isResolved: true),
            AppNotice(id: ids[3], kind: .info, swimID: ownSwimID,
                      message: "Your swim on Friday is shorter: the 2:10 pm session doesn't run.",
                      createdAt: .now, isRead: false, isResolved: true),
            AppNotice(id: ids[4], kind: .info, swimID: ownSwimID,
                      message: "The City cancelled your swim.",
                      createdAt: .now, isRead: false, isResolved: true),
        ]
        return all.filter { !clearedSamples.contains($0.id) }
    }

    /// Clears a sample notice locally. False for a real one.
    fileprivate func clearSample(_ notice: AppNotice) -> Bool {
        guard Self.sampleNoticeIDs.contains(notice.id) else { return false }
        clearedSamples.insert(notice.id)
        notices.removeAll { $0.id == notice.id }
        actionError = nil
        return true
    }
}
#endif
