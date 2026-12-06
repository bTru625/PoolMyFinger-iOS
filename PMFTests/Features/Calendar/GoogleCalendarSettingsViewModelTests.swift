//
//  GoogleCalendarSettingsViewModelTests.swift
//  PMFTests
//
//  Profile > Google Calendar (P6): which authorizer the app uses, when Google sign-in counts
//  as set up, and what the page shows when connecting fails or is cancelled.
//  Uses a fake CalendarService and fictional accounts; nothing reaches Google.
//

import Foundation
import Testing
@testable import PMF

@MainActor
struct GoogleCalendarSettingsViewModelTests {
    private struct FakeCalendarService: CalendarService {
        var codes = CodeBox()

        func connection() async throws -> CalendarConnection? { nil }
        func connect(serverAuthCode: String) async throws -> CalendarConnection {
            codes.received.append(serverAuthCode)
            return CalendarConnection(accountEmail: "test_swimmer@example.com", status: .active)
        }
        func disconnect(removeCalendar: Bool) async throws {}
        func busy(from: Date, to: Date) async throws -> [DateInterval] { [] }
    }

    private final class CodeBox: @unchecked Sendable {
        var received: [String] = []
    }

    private struct FailingAuthorizer: GoogleCalendarAuthorizer {
        let error: GoogleCalendarAuthorizerError
        @MainActor func serverAuthCode() async throws -> String { throw error }
    }

    @Test func testsAndPreviewsUseTheFictionalAuthorizer() {
        #expect(GoogleCalendarAuthorization.appData is FixtureGoogleCalendarAuthorizer)
    }

    @Test func googleSignInNeedsBothClientIDs() {
        let ids = ["GIDClientID": "ios.apps.googleusercontent.com", "GIDServerClientID": "web.apps.googleusercontent.com"]
        #expect(GoogleSignInConfig.isConfigured(ids))
        #expect(!GoogleSignInConfig.isConfigured(["GIDClientID": "ios.apps.googleusercontent.com"]))
        #expect(!GoogleSignInConfig.isConfigured(["GIDClientID": "", "GIDServerClientID": "web"]))
        #expect(!GoogleSignInConfig.isConfigured(["GIDClientID": "$(GOOGLE_CLIENT_ID)", "GIDServerClientID": "web"]))
    }

    @Test func connectingHandsGooglesCodeToTheBackend() async {
        let service = FakeCalendarService()
        let model = GoogleCalendarSettingsViewModel(service: service, authorizer: FixtureGoogleCalendarAuthorizer())

        await model.connect()

        #expect(service.codes.received == ["fixture-server-auth-code"])
        #expect(model.connection?.accountEmail == "test_swimmer@example.com")
        #expect(model.errorMessage == nil)
    }

    @Test func withoutGoogleSignInSetUpThePageSaysSo() async {
        let model = GoogleCalendarSettingsViewModel(
            service: FakeCalendarService(), authorizer: FailingAuthorizer(error: .notSetUp)
        )

        await model.connect()

        #expect(model.connection == nil)
        #expect(model.errorMessage == GoogleCalendarAuthorizerError.notSetUp.message)
    }

    @Test func cancellingGooglesScreenShowsNoError() async {
        let model = GoogleCalendarSettingsViewModel(
            service: FakeCalendarService(), authorizer: FailingAuthorizer(error: .cancelled)
        )

        await model.connect()

        #expect(model.connection == nil)
        #expect(model.errorMessage == nil)
    }
}
