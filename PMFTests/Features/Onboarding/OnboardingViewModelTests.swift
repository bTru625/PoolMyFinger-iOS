//
//  OnboardingViewModelTests.swift
//  PMFTests
//

import Foundation
import Testing
@testable import PMF

/// Records every save and fails the ones the test asks it to.
private final class FakeOnboardingRepository: OnboardingRepository, @unchecked Sendable {
    struct Save: Equatable {
        var username: String
        var displayName: String?
        var timezone: String
    }

    var existing: Profile?
    var saveError: Error?
    var saves: [Save] = []

    func fetchProfile() async throws -> Profile? { existing }

    func saveProfile(username: String, displayName: String?, timezone: String) async throws -> Profile {
        saves.append(Save(username: username, displayName: displayName, timezone: timezone))
        if let saveError { throw saveError }
        return Profile(username: username, email: "swimmer@example.com", displayName: displayName, timezone: timezone)
    }
}

@MainActor
struct OnboardingViewModelTests {
    private let repository = FakeOnboardingRepository()

    private func makeModel(onFinish: @escaping () -> Void = {}) -> OnboardingViewModel {
        OnboardingViewModel(repository: repository, timeZone: { "America/Toronto" }, onFinish: onFinish)
    }

    // MARK: Page 1: name and username

    @Test func startsOnTheProfilePage() {
        let model = makeModel()

        #expect(model.step == .profile)
        #expect(model.step.number == 1)
        #expect(OnboardingStep.count == 3)
        #expect(!model.canGoBack)
    }

    @Test func usernameIsRequiredButNameIsNot() {
        let model = makeModel()
        #expect(!model.canContinueFromProfile)

        model.username = "lane_ana"
        #expect(model.canContinueFromProfile)

        model.username = "x"
        #expect(!model.canContinueFromProfile)
        #expect(model.usernameHint != nil)
    }

    @Test func usernameHintWaitsUntilSomethingIsTyped() {
        let model = makeModel()

        #expect(model.usernameProblem != nil)
        #expect(model.usernameHint == nil)
    }

    @Test func longNameIsRefused() {
        let model = makeModel()
        model.username = "lane_ana"
        model.name = String(repeating: "a", count: OnboardingViewModel.nameLimit + 1)

        #expect(model.nameProblem != nil)
        #expect(!model.canContinueFromProfile)
    }

    @Test func savingSendsCleanValuesAndMovesOn() async {
        let model = makeModel()
        model.name = "  Ana  "
        model.username = " Lane_Ana "

        await model.continueFromProfile()

        #expect(repository.saves == [
            .init(username: "lane_ana", displayName: "Ana", timezone: "America/Toronto"),
        ])
        #expect(model.step == .goal)
        #expect(model.errorMessage == nil)
        #expect(!model.isWorking)
    }

    @Test func blankNameIsSentAsNoName() async {
        let model = makeModel()
        model.name = "   "
        model.username = "lane_ana"

        await model.continueFromProfile()

        #expect(repository.saves.first?.displayName == nil)
    }

    @Test func invalidUsernameIsNotSent() async {
        let model = makeModel()
        model.username = "no spaces allowed"

        await model.continueFromProfile()

        #expect(repository.saves.isEmpty)
        #expect(model.step == .profile)
    }

    @Test func takenUsernameStaysWithAMessage() async {
        repository.saveError = APIError.http(status: 409, code: "username_taken", detail: nil)
        let model = makeModel()
        model.username = "test_ana"

        await model.continueFromProfile()

        #expect(model.step == .profile)
        #expect(model.errorMessage == "That username is taken. Try another.")
        #expect(!model.isWorking)
    }

    @Test func offlineShowsTheOfflineMessage() async {
        repository.saveError = APIError.offline
        let model = makeModel()
        model.username = "lane_ana"

        await model.continueFromProfile()

        #expect(model.step == .profile)
        #expect(model.errorMessage == APIError.offline.message)
    }

    @Test func existingProfileFillsTheFields() async {
        repository.existing = Profile(username: "lane_ana", email: "a@example.com", displayName: "Ana", timezone: "America/Toronto")
        let model = makeModel()

        await model.loadExistingProfile()

        #expect(model.username == "lane_ana")
        #expect(model.name == "Ana")
    }

    @Test func existingProfileNeverReplacesWhatWasTyped() async {
        repository.existing = Profile(username: "lane_ana", email: "a@example.com", displayName: "Ana", timezone: "America/Toronto")
        let model = makeModel()
        model.username = "typed_first"

        await model.loadExistingProfile()

        #expect(model.username == "typed_first")
        #expect(model.name.isEmpty)
    }

    @Test func unchangedProfileIsNotSavedAgain() async {
        let model = makeModel()
        model.username = "lane_ana"
        await model.continueFromProfile()
        model.goBack()

        await model.continueFromProfile()

        #expect(repository.saves.count == 1)
        #expect(model.step == .goal)
    }

    @Test func changedProfileIsSavedAgain() async {
        let model = makeModel()
        model.username = "lane_ana"
        await model.continueFromProfile()
        model.goBack()
        model.username = "lane_ben"

        await model.continueFromProfile()

        #expect(repository.saves.map(\.username) == ["lane_ana", "lane_ben"])
    }

    @Test func profileLoadedFromTheServerIsNotSavedAgainUnchanged() async {
        repository.existing = Profile(username: "lane_ana", email: "a@example.com", displayName: "Ana", timezone: "America/Toronto")
        let model = makeModel()
        await model.loadExistingProfile()

        await model.continueFromProfile()

        #expect(repository.saves.isEmpty)
        #expect(model.step == .goal)
    }

    // MARK: Moving between pages

    @Test func goalPageCanContinueOrBeSkippedWithoutSaving() async {
        let model = makeModel()
        model.username = "lane_ana"
        await model.continueFromProfile()

        model.nextStep()

        #expect(model.step == .health)
        #expect(model.step.number == 3)
        #expect(repository.saves.count == 1)
    }

    @Test func backGoesOnePageAtATimeAndStopsAtTheFirst() async {
        let model = makeModel()
        model.username = "lane_ana"
        await model.continueFromProfile()
        model.nextStep()
        #expect(model.step == .health)
        #expect(model.canGoBack)

        model.goBack()
        #expect(model.step == .goal)
        model.goBack()
        #expect(model.step == .profile)
        model.goBack()
        #expect(model.step == .profile)
    }

    @Test func skippingAppleHealthFinishes() async {
        var finished = 0
        let model = makeModel { finished += 1 }
        model.username = "lane_ana"
        await model.continueFromProfile()
        model.nextStep()

        model.finish()

        #expect(finished == 1)
    }

    @Test func connectingAppleHealthFinishesForNow() async {
        var finished = 0
        let model = makeModel { finished += 1 }
        model.username = "lane_ana"
        await model.continueFromProfile()
        model.nextStep()

        model.connectAppleHealth()

        #expect(finished == 1)
    }

    @Test func nothingFinishesBeforeTheLastPage() async {
        var finished = 0
        let model = makeModel { finished += 1 }
        model.username = "lane_ana"

        await model.continueFromProfile()

        #expect(finished == 0)
    }
}
