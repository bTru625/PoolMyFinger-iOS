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
}
