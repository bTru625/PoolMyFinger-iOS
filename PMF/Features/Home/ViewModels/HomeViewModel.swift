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

    var id: Date { date }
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

/// Time and distance swum in one calendar month, for the All Time charts.
struct MonthlyTotal: Identifiable, Hashable {
    let monthStart: Date
    let minutes: Int
    let metres: Int
    /// The current month, still in progress.
    let isCurrent: Bool
    /// "2026-11", the same ids as `MonthlySwimCount`.
    let id: String

    var hours: Double { Double(minutes) / 60 }
    var kilometers: Double { Double(metres) / 1000 }
}

/// The three All Time charts, in the order they're stacked.
enum AllTimeChart: String, CaseIterable, Identifiable, Hashable {
    case frequency, time, distance

    var id: Self { self }

    var title: String {
        switch self {
        case .frequency: "Swims"
        case .time: "Time"
        case .distance: "Distance"
        }
    }

    /// The chart that matches the user's goal; frequency when there's no goal.
    static func defaultChart(for goal: WeeklyGoal.Kind?) -> AllTimeChart {
        switch goal {
        case .none, .swims: .frequency
        case .duration: .time
        case .distance: .distance
        }
    }
}

/// Home dashboard (H1): C.Flo score, its phrase, and the consistency tracker.
@MainActor
@Observable
final class HomeViewModel {
    private(set) var dashboard: HomeDashboard = .empty
    private(set) var hasLoaded = false
    var trackerTab: ConsistencyTab = .month
    /// Which All Time chart is showing. Set from the user's goal when the data loads.
    var allTimeChart: AllTimeChart = .frequency

    private let repository: HomeRepository

    init(repository: HomeRepository = SampleHomeRepository()) {
        self.repository = repository
    }

    func load() async {
        dashboard = (try? await repository.fetchDashboard()) ?? .empty
        allTimeChart = AllTimeChart.defaultChart(for: dashboard.weeklyGoal?.kind)
        hasLoaded = true
    }

    var hasGoal: Bool { dashboard.hasGoal }

    /// Shows `goal` (from the shared `GoalStore`) as the swimmer's goal, in place of the one in
    /// the dashboard data. Called after loading and whenever the goal is saved.
    func applyGoal(_ goal: WeeklyGoal?) {
        let kindChanged = dashboard.weeklyGoal?.kind != goal?.kind
        dashboard.weeklyGoal = goal
        if kindChanged {
            allTimeChart = AllTimeChart.defaultChart(for: goal?.kind)
        }
        #if DEBUG
        // A real goal change wins over the debug switch.
        debugHasGoal = nil
        #endif
    }

    #if DEBUG
    /// Debug builds only: nil uses the data; true or false forces Home's top card into its
    /// goal or no-goal version, whatever the data says.
    var debugHasGoal: Bool?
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
        guard dashboard.hasGoal else { return nil }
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

        let leadingBlanks = (calendar.component(.weekday, from: monthStart) - calendar.firstWeekday + 7) % 7
        let days: [CalendarDayCell] = (0..<dayCount).compactMap { offset -> CalendarDayCell? in
            guard let date = calendar.date(byAdding: .day, value: offset, to: monthStart) else { return nil }
            return CalendarDayCell(
                date: date,
                day: offset + 1,
                swam: swimDays.contains(date),
                isToday: date == today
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

    /// Time and distance per month, over the same months as `monthlyCounts`.
    func monthlyTotals(through now: Date, calendar: Calendar = .current) -> [MonthlyTotal] {
        var minutes: [Date: Int] = [:]
        var metres: [Date: Int] = [:]
        for amount in dashboard.swimAmounts {
            if let month = calendar.dateInterval(of: .month, for: amount.date)?.start {
                minutes[month, default: 0] += amount.minutes
                metres[month, default: 0] += amount.metres
            }
        }
        return monthlyCounts(through: now, calendar: calendar).map { month in
            MonthlyTotal(
                monthStart: month.monthStart,
                minutes: minutes[month.monthStart] ?? 0,
                metres: metres[month.monthStart] ?? 0,
                isCurrent: month.isCurrent,
                id: month.id
            )
        }
    }

    /// Top of a time or distance chart's y axis: the best month plus 15%, rounded up.
    static func amountYMax(for values: [Double]) -> Double {
        max(1, ((values.max() ?? 0) * 1.15).rounded(.up))
    }

    /// Top of the All Time chart's y axis: one more than the best month.
    static func chartYMax(for counts: [MonthlySwimCount]) -> Int {
        (counts.map(\.count).max() ?? 0) + 1
    }
}
