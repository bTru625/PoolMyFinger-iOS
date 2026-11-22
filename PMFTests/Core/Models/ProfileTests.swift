//
//  ProfileTests.swift
//  PMFTests
//

import Testing
@testable import PMF

struct ProfileTests {
    @Test func firstNameIsFirstWordOfDisplayName() {
        let profile = Profile(username: "test_swimmer", email: "t@example.com", displayName: "Test Swimmer", timezone: "America/Toronto")
        #expect(profile.firstName == "Test")
    }

    @Test func firstNameFallsBackToUsername() {
        let none = Profile(username: "test_swimmer", email: "t@example.com", timezone: "America/Toronto")
        let blank = Profile(username: "test_swimmer", email: "t@example.com", displayName: "  ", timezone: "America/Toronto")
        #expect(none.firstName == "test_swimmer")
        #expect(blank.firstName == "test_swimmer")
    }
}
