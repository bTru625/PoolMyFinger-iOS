//
//  HomeNotificationsTests.swift
//  PMFTests
//
//  Home's Notifications card: swim invites and Swim Buddy requests arrive as notices
//  (`swim_invite`, `buddy_request`, 2026-12-05). Fictional names only.
//

import Foundation
import Testing
@testable import PMF

private struct EmptyHomeRepository: HomeRepository {
    func fetchDashboard() async throws -> HomeDashboard { .empty }
}

/// Answers from a fixed list and records what was marked read.
private final class RecordingNotices: NoticesRepository, @unchecked Sendable {
    var notices: [AppNotice]
    var failure: APIError?
    private(set) var markedRead: [UUID] = []
    private(set) var buddyAnswers: [BuddyRequestAnswer] = []

    init(_ notices: [AppNotice], failure: APIError? = nil) {
        self.notices = notices
        self.failure = failure
    }

    func fetchNotices() async throws -> [AppNotice] { notices.filter { !markedRead.contains($0.id) } }
    func acceptInvite(_ id: UUID) async throws { if let failure { throw failure } }
    func declineInvite(_ id: UUID) async throws { if let failure { throw failure } }
    func answerBuddyRequest(_ id: UUID, with answer: BuddyRequestAnswer) async throws {
        if let failure { throw failure }
        buddyAnswers.append(answer)
    }
    func markRead(_ ids: [UUID]) async throws { markedRead += ids }
    func restoreEvent(swimID: UUID) async throws {}
    func dismissEvent(swimID: UUID) async throws {}
    func cancelSwim(_ id: UUID, scope: PlannedSwimDeleteScope) async throws {}
    func fetchBuddies() async throws -> [SwimBuddy] { [] }
    func invite(_ buddyIDs: [UUID], to swimID: UUID) async throws {}
}

private struct FixedDashboardRepository: HomeRepository {
    let dashboard: HomeDashboard
    func fetchDashboard() async throws -> HomeDashboard { dashboard }
}

@MainActor
struct HomeNotificationsTests {
    private func dto(kind: String, data: NotificationDataDTO?, resolved: Bool = false) -> NotificationDTO {
        NotificationDTO(
            id: UUID(), kind: kind, swimId: nil, onDate: nil, message: "Test notice", cityText: nil,
            checkedAt: nil, data: data, createdAt: .now, readAt: nil, resolvedAt: resolved ? .now : nil
        )
    }

    private func request() -> AppNotice {
        AppNotice(id: UUID(), kind: .buddyRequest(buddyID: UUID()), swimID: nil,
                  message: "Test Ana wants to be your Swim Buddy.", createdAt: .now,
                  isRead: false, isResolved: false, fromUsername: "test_ana")
    }

    // MARK: Mapping

    @Test func anInviteNoticeAsksAboutItsInvite() {
        let inviteID = UUID()
        let notice = APINoticesRepository.notice(from: dto(
            kind: "swim_invite", data: NotificationDataDTO(inviteId: inviteID, username: "test_ana")
        ))
        #expect(notice.kind == .swimInvite(inviteID: inviteID))
        #expect(notice.asksQuestion)
        #expect(notice.fromUsername == "test_ana")
    }

    @Test func aBuddyRequestNoticeAsksUntilResolved() {
        let buddyID = UUID()
        let open = APINoticesRepository.notice(from: dto(kind: "buddy_request", data: NotificationDataDTO(buddyId: buddyID)))
        let answered = APINoticesRepository.notice(from: dto(
            kind: "buddy_request", data: NotificationDataDTO(buddyId: buddyID), resolved: true
        ))
        #expect(open.kind == .buddyRequest(buddyID: buddyID))
        #expect(open.asksQuestion)
        #expect(!answered.asksQuestion)
    }

    @Test func aQuestionWithoutItsIdIsInformation() {
        let notice = APINoticesRepository.notice(from: dto(kind: "swim_invite", data: nil))
        #expect(notice.kind == .info)
        #expect(!notice.asksQuestion)
    }

    // MARK: Home

    @Test func incomingBuddyRequestsShowOnHomeAndGoOnceAnswered() async {
        let client = APIClient.fixtures(.regular)
        let model = HomeViewModel(repository: EmptyHomeRepository(), notices: APINoticesRepository(client: client))
        await model.load()
        let requests = model.notices.filter { if case .buddyRequest = $0.kind { true } else { false } }
        #expect(!requests.isEmpty)

        let worked = await model.answer(requests[0], with: BuddyRequestAnswer.accept)

        #expect(worked)
        #expect(!model.notices.contains { $0.id == requests[0].id })
    }

    @Test func answeringMarksTheNoticeRead() async {
        let notice = request()
        let notices = RecordingNotices([notice])
        let model = HomeViewModel(repository: EmptyHomeRepository(), notices: notices)
        await model.load()

        await model.answer(notice, with: BuddyRequestAnswer.decline)

        #expect(notices.buddyAnswers == [.decline])
        #expect(notices.markedRead == [notice.id])
        #expect(model.notices.isEmpty)
        #expect(model.actionError == nil)
    }

    @Test func aRequestThatIsGoneLeavesTheCardAndSaysWhy() async {
        let notice = request()
        let notices = RecordingNotices([notice], failure: .http(status: 404, code: "request_no_longer_available", detail: nil))
        let model = HomeViewModel(repository: EmptyHomeRepository(), notices: notices)
        await model.load()

        let worked = await model.answer(notice, with: BuddyRequestAnswer.accept)

        #expect(!worked)
        #expect(notices.markedRead == [notice.id])
        #expect(model.notices.isEmpty)
        #expect(model.actionError == "This request is no longer available.")
    }

    @Test func anInviteAnswerIgnoresOtherKinds() async {
        let notices = RecordingNotices([])
        let model = HomeViewModel(repository: EmptyHomeRepository(), notices: notices)
        let worked = await model.answer(request(), with: InviteAnswer.accept)
        #expect(!worked)
        #expect(notices.markedRead.isEmpty)
    }

    // MARK: The swim a notice is about

    @Test func anInviteNoticeCarriesItsSwimAndSender() {
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let notice = APINoticesRepository.notice(from: dto(
            kind: "swim_invite",
            data: NotificationDataDTO(
                inviteId: UUID(), username: "test_ana", displayName: "Test Ana",
                poolName: "Piscine Test A", startsAt: start, endsAt: start.addingTimeInterval(3_600)
            )
        ))
        #expect(notice.invitedSwim?.poolName == "Piscine Test A")
        #expect(notice.invitedSwim?.startsAt == start)
        #expect(notice.fromText == "Test Ana (@test_ana)")
    }

    @Test func aSenderWithoutADisplayNameShowsTheUsername() {
        let notice = request()
        #expect(notice.fromText == "@test_ana")
    }

    @Test func anInviteWithoutSwimDetailsHasNoSwimCard() {
        let notice = APINoticesRepository.notice(from: dto(
            kind: "swim_invite", data: NotificationDataDTO(inviteId: UUID(), username: "test_ana")
        ))
        #expect(notice.invitedSwim == nil)
    }

    @Test func aNoticeAboutAPlannedSwimShowsThatSwim() async {
        let start = Date.now.addingTimeInterval(86_400)
        let swim = ScheduledSwim(poolID: UUID(), poolName: "Piscine Test B", startsAt: start, endsAt: start.addingTimeInterval(3_600))
        var dashboard = HomeDashboard.empty
        dashboard.scheduledSwims = [swim]
        let model = HomeViewModel(repository: FixedDashboardRepository(dashboard: dashboard), notices: RecordingNotices([]))
        await model.load()

        let about = AppNotice(id: UUID(), kind: .info, swimID: swim.id, message: "Test Ana can't make it anymore.",
                              createdAt: .now, isRead: false, isResolved: true)
        let elsewhere = AppNotice(id: UUID(), kind: .info, swimID: UUID(), message: "Test",
                                  createdAt: .now, isRead: false, isResolved: true)

        #expect(model.swimSummary(for: about)?.poolName == "Piscine Test B")
        #expect(model.swimSummary(for: about)?.poolID == swim.poolID)
        #expect(model.swimSummary(for: elsewhere) == nil)
        #expect(model.plannedSwim(swim.id)?.id == swim.id)
    }

    @Test func aJoinedSwimIsFoundByAnyOfItsParts() async {
        let start = Date.now.addingTimeInterval(86_400)
        let join = UUID()
        let first = ScheduledSwim(poolID: UUID(), poolName: "Piscine Test C", startsAt: start,
                                  endsAt: start.addingTimeInterval(3_600), joinID: join)
        let second = ScheduledSwim(poolID: first.poolID, poolName: "Piscine Test C", startsAt: start.addingTimeInterval(4_200),
                                   endsAt: start.addingTimeInterval(7_200), joinID: join)
        var dashboard = HomeDashboard.empty
        dashboard.scheduledSwims = [first, second]
        let model = HomeViewModel(repository: FixedDashboardRepository(dashboard: dashboard), notices: RecordingNotices([]))
        await model.load()

        let found = model.plannedSwim(second.id)
        #expect(found?.startsAt == first.startsAt)
        #expect(found?.endsAt == second.endsAt)
    }
}

@MainActor
struct SwimPageTests {
    @Test func loggedPlannedSwimIsFoundThroughItsJoin() async {
        let join = UUID()
        let a = ScheduledSwim(poolID: UUID(), poolName: "Piscine Test", startsAt: .now, endsAt: .now + 1800, joinID: join)
        let b = ScheduledSwim(poolID: a.poolID, poolName: "Piscine Test", startsAt: .now + 1800, endsAt: .now + 3600, joinID: join)
        var dashboard = HomeDashboard.empty
        dashboard.scheduledSwims = [a, b]
        dashboard.loggedPlannedSwimIDs = [b.id]
        let model = HomeViewModel(repository: FixedDashboardRepository(dashboard: dashboard), notices: RecordingNotices([]))
        await model.load()
        #expect(model.hasLogged(a))
    }

    @Test func directionsUseCoordinatesWhenKnown() {
        let pool = Pool(name: "Piscine Test", address: "1 Rue Test", region: Region(name: "Test"),
                        types: [.indoor], slots: [], lastVerified: .now, latitude: 45.5, longitude: -73.5)
        #expect(pool.directionsURL?.absoluteString.contains("45.5") == true)
    }
}
