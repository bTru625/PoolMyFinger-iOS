//
//  AuthValidationTests.swift
//  PMFTests
//

import Testing
@testable import PMF

struct AuthValidationTests {
    @Test(arguments: ["swimmer@example.com", "  Swimmer@Example.COM ", "a.b+pool@mail.qc.ca"])
    func validEmails(email: String) {
        #expect(AuthValidation.isValidEmail(email))
    }

    @Test(arguments: ["", "swimmer", "swimmer@", "@example.com", "swimmer@example",
                      "swim mer@example.com", "swimmer@.com", "swimmer@example.", "a@b@c.com"])
    func invalidEmails(email: String) {
        #expect(!AuthValidation.isValidEmail(email))
    }

    @Test func emailIsTrimmedAndLowercased() {
        #expect(AuthValidation.normalizedEmail("  Swimmer@Example.COM\n") == "swimmer@example.com")
    }

    @Test(arguments: ["abc", "lane_swimmer", "shayan.d", "pool42", "Shayan", "a2345678901234567890"])
    func goodUsernames(username: String) {
        #expect(AuthValidation.usernameProblem(username) == nil)
    }

    @Test(arguments: [
        ("ab", "Use 3 to 20 characters."),
        ("a23456789012345678901", "Use 3 to 20 characters."),
        ("swim mer", "Use only letters, numbers, \"_\" and \".\"."),
        ("émilie", "Use only letters, numbers, \"_\" and \".\"."),
        ("_swimmer", "Start with a letter or a number."),
        ("swim..mer", "Don't use two dots in a row."),
    ])
    func badUsernames(username: String, problem: String) {
        #expect(AuthValidation.usernameProblem(username) == problem)
    }

    @Test func usernameIsTrimmedAndLowercased() {
        #expect(AuthValidation.normalizedUsername(" Lane_Swimmer ") == "lane_swimmer")
    }

    @Test func passwordNeedsEightCharacters() {
        #expect(AuthValidation.passwordProblem("1234567") != nil)
        #expect(AuthValidation.passwordProblem("12345678") == nil)
    }

    @Test func codeLengthMatchesSupabase() {
        // Supabase "Email OTP Length" is set to 8 for this project.
        #expect(AuthValidation.codeLength == 8)
    }

    @Test func codeKeepsEightDigitsOnly() {
        #expect(AuthValidation.sanitizedCode("1234 5678") == "12345678")
        #expect(AuthValidation.sanitizedCode("12a34") == "1234")
        #expect(AuthValidation.sanitizedCode("1234567890") == "12345678")
    }

    @Test func pastedCodeWithTextAroundItIsCleaned() {
        // e.g. copied from the email with the label and line break.
        #expect(AuthValidation.sanitizedCode("Code: 12345678\n") == "12345678")
    }

    @Test func completeCodeIsEightDigits() {
        #expect(AuthValidation.isCompleteCode("12345678"))
        #expect(!AuthValidation.isCompleteCode("1234567"))
        #expect(!AuthValidation.isCompleteCode("123456"))
    }
}
