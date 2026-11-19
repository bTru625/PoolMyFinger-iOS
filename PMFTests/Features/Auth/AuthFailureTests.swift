//
//  AuthFailureTests.swift
//  PMFTests
//

import Testing
@testable import PMF

struct AuthFailureTests {
    @Test(arguments: [
        ("invalid_credentials", AuthFailure.invalidCredentials),
        ("email_not_confirmed", .emailNotConfirmed),
        ("otp_expired", .invalidOrExpiredCode),
        ("weak_password", .weakPassword),
        ("user_already_exists", .emailAlreadyRegistered),
        ("email_exists", .emailAlreadyRegistered),
        ("same_password", .samePassword),
        ("over_request_rate_limit", .tooManyAttempts),
        ("over_email_send_rate_limit", .tooManyAttempts),
    ])
    func knownSupabaseCodes(code: String, expected: AuthFailure) {
        #expect(AuthFailure(supabaseCode: code) == expected)
    }

    @Test func unknownCodeIsKept() {
        #expect(AuthFailure(supabaseCode: "something_new") == .unknown(code: "something_new"))
    }

    @Test func missingCodeIsUnknown() {
        #expect(AuthFailure(supabaseCode: nil) == .unknown(code: nil))
    }
}
