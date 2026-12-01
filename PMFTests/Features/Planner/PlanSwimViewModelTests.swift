//
//  PlanSwimViewModelTests.swift
//  PMFTests
//
//  A fake repository with one fictional pool. "Now" is Friday 2026-11-20, 9:00 am, Montréal time.
//

import Foundation
import Testing
@testable import PMF

/// Records what the view model sends, and answers from fixed data.
private final class FakePlannerRepository: PlannerRepository, @unchecked Sendable {
    var pools: [Pool] = []
    var datesBySlot: [Int: [Date]] = [:]
    var planned: [ScheduledSwim] = []
    var connection: CalendarConnection?
    var busy: [DateInterval] = []
    var planSwimError: Error?

    private(set) var calls: [String] = []

    func fetchPools() async throws -> [Pool] { pools }
    func fetchPoolVisits() async throws -> [PoolVisit] { [] }
    func fetchPlannedSwims() async throws -> [ScheduledSwim] { planned }
    func fetchPlannableDates(poolID: UUID, slotID: Int, from: Date, to: Date) async throws -> [Date] {
        datesBySlot[slotID] ?? []
    }
    func fetchCalendarConnection() async throws -> CalendarConnection? { connection }
    func fetchBusy(from: Date, to: Date) async throws -> [DateInterval] { busy }

    func planSwim(id: UUID, slotID: Int, startsAt: Date, endsAt: Date, replacing: UUID?) async throws -> ScheduledSwim {
        calls.append("planSwim \(slotID)" + (replacing == nil ? "" : " replacing"))
        if let planSwimError { throw planSwimError }
        return ScheduledSwim(id: id, poolID: UUID(), poolName: "", startsAt: startsAt, endsAt: endsAt, slotID: slotID)
    }
    func planJoined(id: UUID, date: Date, parts: [PlanPart], replacing: UUID?) async throws -> [ScheduledSwim] {
        let text = parts.map { "\($0.slotID):\($0.startMinutes)-\($0.endMinutes)" }.joined(separator: " ")
        calls.append("planJoined \(text)" + (replacing == nil ? "" : " replacing"))
        return parts.map { ScheduledSwim(poolID: UUID(), poolName: "", startsAt: date, endsAt: date, slotID: $0.slotID, joinID: id) }
    }
    func planSeries(id: UUID, firstDate: Date, parts: [PlanPart]) async throws -> [ScheduledSwim] {
        calls.append("planSeries " + parts.map { "\($0.slotID):\($0.startMinutes)-\($0.endMinutes)" }.joined(separator: " "))
        return parts.flatMap { part in
            (datesBySlot[part.slotID] ?? []).map {
                ScheduledSwim(poolID: UUID(), poolName: "", startsAt: $0, endsAt: $0, slotID: part.slotID)
            }
        }
    }
    func updateSwim(id: UUID, startsAt: Date, endsAt: Date) async throws -> ScheduledSwim {
        calls.append("updateSwim")
        return ScheduledSwim(id: id, poolID: UUID(), poolName: "", startsAt: startsAt, endsAt: endsAt)
    }
    func deleteSwim(id: UUID) async throws { calls.append("deleteSwim") }
}

@MainActor
struct PlanSwimViewModelTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        return calendar
    }()

    private var now: Date { calendar.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: 9))! }

    private func day(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now))!
    }

    private func time(_ minutes: Int, _ offset: Int) -> Date {
        calendar.date(byAdding: .minute, value: minutes, to: day(offset))!
    }

    /// Fridays: 12:00–1:30 pm (adults, slot 1) and 5:00–6:00 pm (slot 2).
    private let noon = FreeSwimSlot(dayOfWeek: 6, startMinutes: 720, endMinutes: 810, audience: .adultsOnly, backendID: 1)
    private let evening = FreeSwimSlot(dayOfWeek: 6, startMinutes: 1020, endMinutes: 1080, audience: nil, backendID: 2)

    private func setUp(_ configure: (FakePlannerRepository) -> Void = { _ in }) -> (FakePlannerRepository, Pool) {
        let repository = FakePlannerRepository()
        let pool = Pool(id: CatalogMapping.appPoolID(7), name: "Piscine Test Vendredi", address: "1 Rue du Test",
                        region: Region(name: "Verdun"), types: [.indoor], slots: [noon, evening], lastVerified: now)
        repository.pools = [pool]
        repository.datesBySlot = [1: [day(0), day(7)], 2: [day(0), day(7), day(14)]]
        configure(repository)
        return (repository, pool)
    }

    private func model(_ presentation: PlanSwimPresentation, _ repository: FakePlannerRepository) -> PlanSwimViewModel {
        let current = now
        return PlanSwimViewModel(presentation: presentation, repository: repository, calendar: calendar, clock: { current })
    }

    @Test func aPressedSlotIsPresetForTheWholeSlot() async {
        let (repository, pool) = setUp()
        let viewModel = model(.new(PlanSwimRequest(pool: pool, slot: evening, date: day(0))), repository)
        await viewModel.load()

        #expect(viewModel.pool?.id == pool.id)
        #expect(viewModel.date == day(0))
        #expect(viewModel.slot == evening)
        #expect(viewModel.startMinutes == 1020 && viewModel.endMinutes == 1080)
        #expect(viewModel.canSave)
        #expect(viewModel.saveTitle == "Plan swim")
    }

    @Test func nothingChosenCantBeSaved() async {
        let (repository, _) = setUp()
        let viewModel = model(.new(), repository)
        await viewModel.load()
        #expect(viewModel.pool == nil)
        #expect(!viewModel.canSave)
    }

    @Test func choosingAPoolThenADateListsThatDaysTimes() async {
        let (repository, pool) = setUp()
        let viewModel = model(.new(), repository)
        await viewModel.load()
        await viewModel.choosePool(pool)

        #expect(viewModel.availableDays == [day(0), day(7), day(14)])
        viewModel.chooseDate(day(14))
        #expect(viewModel.slotChoices.map(\.slot) == [evening])
    }

    @Test func savingOneSwimSendsTheChosenTimes() async {
        let (repository, pool) = setUp()
        let viewModel = model(.new(PlanSwimRequest(pool: pool, slot: evening, date: day(0))), repository)
        await viewModel.load()
        viewModel.setStart(1030)
        viewModel.setEnd(1065)

        #expect(await viewModel.save() == "Swim planned")
        #expect(repository.calls == ["planSwim 2"])
    }

    @Test func repeatWeeklySavesASeries() async {
        let (repository, pool) = setUp()
        let viewModel = model(.new(PlanSwimRequest(pool: pool, slot: evening, date: day(0))), repository)
        await viewModel.load()
        viewModel.repeatsWeekly = true

        #expect(viewModel.saveTitle == "Plan 3 swims")
        #expect(await viewModel.save() == "3 swims planned")
        #expect(repository.calls == ["planSeries 2:1020-1080"])
    }

    @Test func movingTheStartPastTheEndPushesTheEnd() async {
        let (repository, pool) = setUp()
        let viewModel = model(.new(PlanSwimRequest(pool: pool, slot: evening, date: day(7))), repository)
        await viewModel.load()
        viewModel.setEnd(1040)
        viewModel.setStart(1050)
        #expect(viewModel.endMinutes == 1055)
    }

    @Test func editingTheSameSessionOnlyChangesTheTimes() async {
        let swim = ScheduledSwim(poolID: CatalogMapping.appPoolID(7), poolName: "Piscine Test Vendredi",
                                 startsAt: time(1020, 7), endsAt: time(1080, 7), slotID: 2)
        let (repository, _) = setUp { $0.planned = [swim] }
        let viewModel = model(.edit(swim), repository)
        await viewModel.load()

        #expect(viewModel.slot == evening)
        #expect(viewModel.canSave)
        #expect(!viewModel.canRepeat)
        viewModel.setEnd(1050)
        #expect(await viewModel.save() == "Swim updated")
        #expect(repository.calls == ["updateSwim"])
    }

    @Test func editingIntoAnotherSessionReplacesTheOldInOneStep() async {
        let swim = ScheduledSwim(poolID: CatalogMapping.appPoolID(7), poolName: "Piscine Test Vendredi",
                                 startsAt: time(1020, 7), endsAt: time(1080, 7), slotID: 2)
        let (repository, _) = setUp { $0.planned = [swim] }
        let viewModel = model(.edit(swim), repository)
        await viewModel.load()
        viewModel.choose(noon)

        #expect(await viewModel.save() == "Swim updated")
        #expect(repository.calls == ["planSwim 1 replacing"])
    }

    @Test func aRefusedPlanShowsWhyAndKeepsTheSheet() async {
        let (repository, pool) = setUp {
            $0.planSwimError = APIError.http(status: 409, code: "already_planned", detail: nil)
        }
        let viewModel = model(.new(PlanSwimRequest(pool: pool, slot: evening, date: day(0))), repository)
        await viewModel.load()

        #expect(await viewModel.save() == nil)
        #expect(viewModel.errorMessage != nil)
    }

    @Test func overlapsWithGoogleCalendarAreFound() async {
        let (repository, pool) = setUp {
            $0.connection = CalendarConnection(accountEmail: "test_swimmer@example.com", status: .active)
            $0.busy = [DateInterval(start: self.time(1050, 7), end: self.time(1110, 7))]
        }
        let viewModel = model(.new(PlanSwimRequest(pool: pool, slot: evening, date: day(0))), repository)
        await viewModel.load()
        viewModel.repeatsWeekly = true
        await viewModel.refreshConflicts()

        #expect(viewModel.conflicts.map(\.start) == [time(1020, 7)])
    }

    @Test func noCalendarMeansNoConflictCheck() async {
        let (repository, pool) = setUp { $0.busy = [DateInterval(start: self.time(1000, 0), end: self.time(1100, 0))] }
        let viewModel = model(.new(PlanSwimRequest(pool: pool, slot: evening, date: day(0))), repository)
        await viewModel.load()
        await viewModel.refreshConflicts()
        #expect(viewModel.conflicts.isEmpty)
    }

    @Test func refusalCodesBecomeMessages() {
        #expect(PlanSwimError(APIError.http(status: 409, code: "already_planned", detail: nil)) == .alreadyPlanned)
        #expect(PlanSwimError(APIError.http(status: 422, code: "session_cancelled", detail: nil)) == .sessionCancelled)
        #expect(PlanSwimError(APIError.offline) == nil)
    }

    // MARK: Joined sessions

    /// Fridays: 1:00–1:55 pm adults (slot 3), 2:10–3:00 pm all ages (slot 4): a 15-minute gap.
    private let early = FreeSwimSlot(dayOfWeek: 6, startMinutes: 780, endMinutes: 835, audience: .adultsOnly, backendID: 3)
    private let late = FreeSwimSlot(dayOfWeek: 6, startMinutes: 850, endMinutes: 900, audience: .allAges, backendID: 4)

    private func joinedSetUp(_ configure: (FakePlannerRepository) -> Void = { _ in }) -> (FakePlannerRepository, Pool) {
        let repository = FakePlannerRepository()
        let pool = Pool(id: CatalogMapping.appPoolID(8), name: "Piscine Test Enchaînée", address: "2 Rue du Test",
                        region: Region(name: "Verdun"), types: [.indoor], slots: [early, late], lastVerified: now)
        repository.pools = [pool]
        repository.datesBySlot = [3: [day(0), day(7), day(14)], 4: [day(0), day(14)]]
        configure(repository)
        return (repository, pool)
    }

    @Test func theEndRunsOnIntoAJoinedSession() async {
        let (repository, pool) = joinedSetUp()
        let viewModel = model(.new(PlanSwimRequest(pool: pool, slot: early, date: day(0))), repository)
        await viewModel.load()

        #expect(viewModel.run == [early, late])
        // Ends in the first session, then in the second; none inside the 1:55–2:10 gap.
        #expect(viewModel.endOptions.contains(835) && viewModel.endOptions.contains(855))
        #expect(!viewModel.endOptions.contains(840))
        #expect(viewModel.endLabel(870).hasSuffix("All-Ages"))
    }

    @Test func aJoinedSwimSavesOnePartPerSessionWithItsBreak() async {
        let (repository, pool) = joinedSetUp()
        let viewModel = model(.new(PlanSwimRequest(pool: pool, slot: early, date: day(0))), repository)
        await viewModel.load()
        viewModel.setStart(810)  // 1:30
        viewModel.setEnd(870)    // 2:30

        #expect(viewModel.parts == [PlanPart(slotID: 3, startMinutes: 810, endMinutes: 835),
                                    PlanPart(slotID: 4, startMinutes: 850, endMinutes: 870)])
        #expect(viewModel.breakMinutes == 15)
        #expect(await viewModel.save() == "Swim planned")
        #expect(repository.calls == ["planJoined 3:810-835 4:850-870"])
    }

    @Test func aJoinedRepeatKeepsWeeksWhereOnlyOnePartRuns() async {
        let (repository, pool) = joinedSetUp()
        let viewModel = model(.new(PlanSwimRequest(pool: pool, slot: early, date: day(0))), repository)
        await viewModel.load()
        viewModel.setEnd(870)
        viewModel.repeatsWeekly = true

        // The 2:10 session doesn't run on day 7, so that week is shortened, not skipped.
        #expect(viewModel.seriesDates == [day(0), day(7), day(14)])
        #expect(viewModel.shortenedDates == [day(7)])
        #expect(await viewModel.save() == "3 swims planned")
        #expect(repository.calls == ["planSeries 3:780-835 4:850-870"])
    }

    @Test func editingAJoinedSwimReplacesAllOfIt() async {
        // One planned swim over both sessions (the backend's parts), 1:30–2:30.
        let joined = ScheduledSwim(poolID: CatalogMapping.appPoolID(8), poolName: "Piscine Test Enchaînée",
                                   startsAt: time(810, 0), endsAt: time(870, 0), slotID: 3, slotIDs: [3, 4])
        let (repository, _) = joinedSetUp { $0.planned = [joined] }
        let viewModel = model(.edit(joined), repository)
        await viewModel.load()

        // Its own sessions aren't "Planned" while it's being edited.
        #expect(viewModel.slotChoices.allSatisfy(\.isSelectable))
        #expect(viewModel.endMinutes == 870 && viewModel.canSave)
        viewModel.setEnd(835)
        #expect(await viewModel.save() == "Swim updated")
        #expect(repository.calls == ["planSwim 3 replacing"])
    }

    @Test func editingTheTimesOfAJoinedSwimPatchesIt() async {
        let joined = ScheduledSwim(poolID: CatalogMapping.appPoolID(8), poolName: "Piscine Test Enchaînée",
                                   startsAt: time(810, 0), endsAt: time(870, 0), slotID: 3, slotIDs: [3, 4])
        let (repository, _) = joinedSetUp { $0.planned = [joined] }
        let viewModel = model(.edit(joined), repository)
        await viewModel.load()
        viewModel.setEnd(880)
        #expect(await viewModel.save() == "Swim updated")
        #expect(repository.calls == ["updateSwim"])
    }
}
