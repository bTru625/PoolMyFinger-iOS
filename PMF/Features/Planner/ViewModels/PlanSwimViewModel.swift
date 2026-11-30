//
//  PlanSwimViewModel.swift
//  PMF
//

import Foundation

/// The Plan a swim sheet (S5): a new swim (from a pressed slot, or with nothing chosen yet), or
/// an existing planned swim to edit. Pool, then date, then one of that day's free-swim times,
/// then the start and end time. The end can run on into the sessions that join on after the
/// chosen one (15 minutes apart or less), which saves one planned swim per session.
@MainActor
@Observable
final class PlanSwimViewModel {
    /// Pages pushed inside the sheet.
    enum Route: Hashable {
        case pickPool
        case calendarSettings
    }

    let presentation: PlanSwimPresentation
    private let repository: PlannerRepository
    private let calendar: Calendar
    private let clock: @MainActor () -> Date

    var path: [Route] = []

    // Loaded
    private(set) var pools: [Pool] = []
    private(set) var visits: [PoolVisit] = []
    private(set) var plannedSwims: [ScheduledSwim] = []
    private(set) var connection: CalendarConnection?
    private(set) var hasLoaded = false
    private(set) var loadError: String?

    // Choices
    private(set) var pool: Pool?
    private(set) var date: Date?
    private(set) var slot: FreeSwimSlot?
    private(set) var startMinutes = 0
    private(set) var endMinutes = 0
    var repeatsWeekly = false
    var isShowingCalendar = false
    var poolSearch = ""

    // The chosen pool's plannable dates, by slot id.
    private(set) var datesBySlot: [Int: Set<Date>] = [:]
    private(set) var isLoadingDates = false

    /// Planned dates that overlap something in the user's Google Calendar.
    private(set) var conflicts: [DateInterval] = []

    private(set) var isSaving = false
    var errorMessage: String?

    init(
        presentation: PlanSwimPresentation,
        repository: PlannerRepository = APIPlannerRepository(),
        calendar: Calendar = .current,
        clock: @escaping @MainActor () -> Date = { .now }
    ) {
        self.presentation = presentation
        self.repository = repository
        self.calendar = calendar
        self.clock = clock
        if let request = presentation.request {
            pool = request.pool
            date = calendar.startOfDay(for: request.date)
            slot = request.slot
            startMinutes = request.slot.startMinutes
            endMinutes = request.slot.endMinutes
        }
    }

    var editing: ScheduledSwim? { presentation.editing }
    var isEditing: Bool { editing != nil }

    // MARK: Loading

    func load() async {
        do {
            async let poolsTask = repository.fetchPools()
            async let visitsTask = repository.fetchPoolVisits()
            async let plannedTask = repository.fetchPlannedSwims()
            pools = try await poolsTask
            // Recent pools and "Planned" badges help, but the sheet works without them.
            visits = (try? await visitsTask) ?? []
            plannedSwims = (try? await plannedTask) ?? []
        } catch {
            loadError = (error as? APIError)?.message ?? "Couldn't load the pools. Try again."
            hasLoaded = true
            return
        }
        connection = try? await repository.fetchCalendarConnection()
        applyEditingOrRequest()
        hasLoaded = true
        await loadDates()
    }

    /// The calendar row may change after its settings page, pushed inside the sheet.
    func refreshConnection() async {
        connection = try? await repository.fetchCalendarConnection()
    }

    /// Edit: start on the swim's pool, date, slot and times. New from a slot: use the freshly
    /// loaded copy of the pool (it has the slots' backend ids).
    private func applyEditingOrRequest() {
        if let swim = editing {
            guard let swimPool = pools.first(where: { $0.id == swim.poolID }) else { return }
            pool = swimPool
            date = calendar.startOfDay(for: swim.startsAt)
            let start = PlanSwimRules.minutes(of: swim.startsAt, calendar: calendar)
            let end = PlanSwimRules.minutes(of: swim.endsAt, calendar: calendar)
            slot = swimPool.slots.first { $0.backendID != nil && $0.backendID == swim.slotID }
                ?? swimPool.slots.first {
                    $0.dayOfWeek == calendar.component(.weekday, from: swim.startsAt)
                        && $0.startMinutes <= start && end <= $0.endMinutes
                }
            startMinutes = start
            endMinutes = end
        } else if let current = pool, let fresh = pools.first(where: { $0.id == current.id }) {
            pool = fresh
            if let chosen = slot {
                slot = fresh.slots.first {
                    $0.dayOfWeek == chosen.dayOfWeek && $0.startMinutes == chosen.startMinutes
                        && $0.endMinutes == chosen.endMinutes
                } ?? chosen
            }
        }
    }

    /// Asks the backend for each of the pool's slots' plannable dates, up to the horizon.
    private func loadDates() async {
        guard let pool else { return }
        isLoadingDates = true
        defer { isLoadingDates = false }
        let today = calendar.startOfDay(for: clock())
        let last = calendar.date(byAdding: .day, value: PlanSwimRules.horizonDays, to: today) ?? today
        let repository = repository
        let poolID = pool.id
        let slotIDs = Set(pool.slots.compactMap(\.backendID))
        var result: [Int: Set<Date>] = [:]
        await withTaskGroup(of: (Int, [Date]?).self) { group in
            for slotID in slotIDs {
                group.addTask {
                    (slotID, try? await repository.fetchPlannableDates(poolID: poolID, slotID: slotID, from: today, to: last))
                }
            }
            for await (slotID, dates) in group {
                if let dates { result[slotID] = Set(dates) }
            }
        }
        // The pool may have changed while the dates were loading.
        guard self.pool?.id == poolID else { return }
        datesBySlot = result
    }

    // MARK: Lists the sheet shows

    var recentPools: [Pool] {
        PlanSwimRules.recentPools(pools, visits: visits, now: clock(), calendar: calendar)
    }

    var otherPools: [Pool] { PlanSwimRules.otherPools(pools, excluding: recentPools) }

    var searchResults: [Pool] { PlanSwimRules.search(pools, text: poolSearch) }

    var isSearching: Bool { !poolSearch.trimmingCharacters(in: .whitespaces).isEmpty }

    var availableDays: Set<Date> { PlanSwimRules.availableDays(datesBySlot) }

    var slotChoices: [PlanSlotChoice] {
        guard let pool, let date else { return [] }
        return PlanSwimRules.slots(
            on: date, pool: pool, datesBySlot: datesBySlot, planned: plannedSwims,
            editing: editing, now: clock(), calendar: calendar
        )
    }

    var startOptions: [Int] {
        guard let slot, let date else { return [] }
        let notBefore = PlanSwimRules.earliestStart(on: date, now: clock(), calendar: calendar)
        var options = PlanSwimRules.startOptions(for: slot, notBefore: notBefore)
        // Editing a swim that started off the 5-minute grid keeps its own time on the list.
        if !options.contains(startMinutes), startMinutes >= slot.startMinutes, startMinutes < slot.endMinutes {
            options = (options + [startMinutes]).sorted()
        }
        return options
    }

    /// The chosen slot and the sessions that join on after it (15 minutes apart or less).
    var run: [FreeSwimSlot] {
        guard let slot else { return [] }
        return PlanSwimRules.joinedRun(from: slot, in: slotChoices)
    }

    var endOptions: [Int] {
        let run = run
        guard let last = run.last else { return [] }
        var options = PlanSwimRules.endOptions(for: run, start: startMinutes)
        // Editing a swim that ended off the 5-minute grid keeps its own time on the list.
        if !options.contains(endMinutes), endMinutes > startMinutes, endMinutes <= last.endMinutes,
           run.contains(where: { $0.startMinutes < endMinutes && endMinutes <= $0.endMinutes }) {
            options = (options + [endMinutes]).sorted()
        }
        return options
    }

    /// "2:30 PM", with the session's swimmer type when the end falls in a later session
    /// ("2:30 PM · All-Ages").
    func endLabel(_ minutes: Int) -> String {
        let time = PMFTime.string(fromMinutes: minutes)
        guard let session = run.dropFirst().first(where: { $0.startMinutes < minutes && minutes <= $0.endMinutes }) else {
            return time
        }
        return session.audience.map { "\(time) · \($0.title)" } ?? "\(time) · next session"
    }

    /// The swim split per session it covers: one part, or more for a joined swim.
    var parts: [PlanPart] {
        PlanSwimRules.parts(of: run, start: startMinutes, end: endMinutes)
    }

    /// Minutes of gap between the sessions a joined swim covers.
    var breakMinutes: Int { PlanSwimRules.breakMinutes(parts) }

    /// The dates a weekly repeat would plan, the chosen date first.
    var seriesDates: [Date] {
        guard let date, !parts.isEmpty else { return [] }
        return PlanSwimRules.seriesDates(
            slotIDs: parts.map(\.slotID), from: date, datesBySlot: datesBySlot, calendar: calendar
        )
    }

    /// Repeat dates where one of a joined swim's sessions doesn't run: those weeks keep the
    /// parts that do (decided 2026-11-29).
    var shortenedDates: [Date] {
        guard parts.count > 1 else { return [] }
        return PlanSwimRules.shortenedDates(seriesDates, slotIDs: parts.map(\.slotID), datesBySlot: datesBySlot)
    }

    /// "Dec 15: only one session runs", or "3 weeks: only one session runs".
    var shortenedSummary: String? {
        let dates = shortenedDates
        guard !dates.isEmpty else { return nil }
        if dates.count <= 2 {
            let list = dates.map { $0.formatted(.dateTime.month(.abbreviated).day()) }.joined(separator: ", ")
            return "\(list): only part of the swim runs"
        }
        return "\(dates.count) weeks: only part of the swim runs"
    }

    /// "Every Monday until Dec 22 · 4 swims".
    var repeatSummary: String? {
        guard let date, let last = seriesDates.last, seriesDates.count > 1 else { return nil }
        let weekday = date.formatted(.dateTime.weekday(.wide))
        let until = last.formatted(.dateTime.month(.abbreviated).day())
        return "Every \(weekday) until \(until) · \(seriesDates.count) swims"
    }

    var canRepeat: Bool { !isEditing && seriesDates.count > 1 }

    /// The swims this plan would make, as time ranges.
    var plannedIntervals: [DateInterval] {
        guard slot != nil, let date, endMinutes > startMinutes else { return [] }
        let parts = parts
        let days = repeatsWeekly && canRepeat ? seriesDates : [date]
        return days.flatMap { day in
            parts
                // A repeated week keeps only the parts whose session runs that day.
                .filter { day == date || datesBySlot[$0.slotID]?.contains(day) == true }
                .map {
                    DateInterval(
                        start: PlanSwimRules.time($0.startMinutes, on: day, calendar: calendar),
                        end: PlanSwimRules.time($0.endMinutes, on: day, calendar: calendar)
                    )
                }
        }
    }

    var canSave: Bool {
        guard hasLoaded, !isSaving, pool != nil, date != nil, let slot, slot.backendID != nil,
              endMinutes > startMinutes
        else { return false }
        guard endOptions.contains(endMinutes), !parts.isEmpty,
              run.allSatisfy({ $0.backendID != nil })
        else { return false }
        let choice = slotChoices.first { $0.slot == slot }
        return choice?.isSelectable ?? isEditing
    }

    var saveTitle: String {
        if isEditing { return "Save changes" }
        if repeatsWeekly && canRepeat { return "Plan \(seriesDates.count) swims" }
        return "Plan swim"
    }

    /// Changes whenever the conflict check needs to run again.
    var conflictKey: String {
        let days = plannedIntervals.map { "\($0.start.timeIntervalSince1970)" }.joined(separator: ",")
        return "\(connection?.status == .active)|\(days)|\(endMinutes)"
    }

    // MARK: Choosing

    func choosePool(_ chosen: Pool) async {
        path.removeAll()
        guard chosen.id != pool?.id else { return }
        pool = chosen
        slot = nil
        datesBySlot = [:]
        repeatsWeekly = false
        poolSearch = ""
        await loadDates()
        // Keep the date when the new pool has free swim that day.
        if let date, !availableDays.contains(date) {
            self.date = nil
            isShowingCalendar = true
        } else if date == nil {
            isShowingCalendar = true
        }
    }

    func chooseDate(_ chosen: Date) {
        let day = calendar.startOfDay(for: chosen)
        date = day
        isShowingCalendar = false
        // Keep the slot when it runs on the new date too.
        if let current = slot, !slotChoices.contains(where: { $0.slot == current && $0.isSelectable }) {
            slot = nil
        }
        if let current = slot {
            choose(current, keepingTimes: true)
        }
    }

    /// Picks a free-swim time; the swim covers the whole slot until the times are changed.
    func choose(_ chosen: FreeSwimSlot, keepingTimes: Bool = false) {
        slot = chosen
        errorMessage = nil
        let options = startOptions
        if !keepingTimes || !options.contains(startMinutes) {
            startMinutes = options.first ?? chosen.startMinutes
        }
        if !keepingTimes || !endOptions.contains(endMinutes) {
            // The whole chosen session; the end can then run on into joined ones.
            endMinutes = chosen.endMinutes
        }
        if !canRepeat { repeatsWeekly = false }
    }

    func setStart(_ minutes: Int) {
        startMinutes = minutes
        if endMinutes <= startMinutes { endMinutes = endOptions.first ?? startMinutes }
    }

    func setEnd(_ minutes: Int) {
        endMinutes = minutes
    }

    // MARK: Calendar conflicts

    /// With Google Calendar connected, asks the backend for busy times around the planned
    /// dates. If Google doesn't answer, the swim is planned without a warning.
    func refreshConflicts() async {
        let swims = plannedIntervals
        guard connection?.status == .active, let first = swims.first, let last = swims.last else {
            conflicts = []
            return
        }
        let busy = (try? await repository.fetchBusy(from: first.start, to: last.end)) ?? []
        conflicts = PlanSwimRules.conflicts(swims: swims, busy: busy)
    }

    // MARK: Saving

    /// Saves the plan. Returns the confirmation to show, or nil (with `errorMessage` set).
    func save() async -> String? {
        guard canSave, let slot, let slotID = slot.backendID, let date else { return nil }
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }
        let parts = parts
        do {
            if let swim = editing {
                if swim.joinID == nil, parts.count == 1, parts[0].slotID == swim.slotID {
                    // Same single session: only the times change.
                    _ = try await repository.updateSwim(
                        id: swim.id,
                        startsAt: PlanSwimRules.time(startMinutes, on: date, calendar: calendar),
                        endsAt: PlanSwimRules.time(endMinutes, on: date, calendar: calendar)
                    )
                } else {
                    // Another session, or a joined swim: the new plan replaces the old one in
                    // one step, so the sessions they share are free and nothing is lost if the
                    // new plan is refused.
                    try await plan(parts, slotID: slotID, on: date, replacing: swim.id)
                }
                return "Swim updated"
            }
            if repeatsWeekly && canRepeat {
                let swims = try await repository.planSeries(id: UUID(), firstDate: date, parts: parts)
                // A joined repeat makes one planned swim per session; count swims, not parts.
                let count = Set(swims.map { calendar.startOfDay(for: $0.startsAt) }).count
                return count == 1 ? "Swim planned" : "\(count) swims planned"
            }
            try await plan(parts, slotID: slotID, on: date, replacing: nil)
            return "Swim planned"
        } catch {
            errorMessage = (error as? PlanSwimError)?.message
                ?? (error as? APIError)?.message
                ?? "Couldn't save the swim. Try again."
            return nil
        }
    }

    /// One planned swim, or a joined swim with one part per session.
    private func plan(_ parts: [PlanPart], slotID: Int, on date: Date, replacing: UUID?) async throws {
        if parts.count > 1 {
            _ = try await repository.planJoined(id: UUID(), date: date, parts: parts, replacing: replacing)
        } else {
            _ = try await repository.planSwim(
                id: UUID(), slotID: slotID,
                startsAt: PlanSwimRules.time(startMinutes, on: date, calendar: calendar),
                endsAt: PlanSwimRules.time(endMinutes, on: date, calendar: calendar),
                replacing: replacing
            )
        }
    }
}
