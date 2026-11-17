//
//  AppConfigTests.swift
//  PMFTests
//

import Foundation
import Testing
@testable import PMF

struct AppConfigTests {
    private let validInfo: [String: Any] = [
        AppConfig.Key.supabaseURL: "https://abcdefghij.supabase.co",
        AppConfig.Key.supabasePublishableKey: "sb_publishable_test-key",
    ]

    private func info(_ changes: [String: Any?]) -> [String: Any] {
        var info = validInfo
        for (key, value) in changes {
            info[key] = value
        }
        return info
    }

    @Test func loadsValidValues() throws {
        let config = try AppConfig.load(from: validInfo)

        #expect(config.supabaseURL == URL(string: "https://abcdefghij.supabase.co"))
        #expect(config.supabasePublishableKey == "sb_publishable_test-key")
    }

    @Test func trimsWhitespace() throws {
        let config = try AppConfig.load(from: info([
            AppConfig.Key.supabasePublishableKey: "  sb_publishable_test-key \n",
        ]))

        #expect(config.supabasePublishableKey == "sb_publishable_test-key")
    }

    @Test(arguments: [AppConfig.Key.supabaseURL, AppConfig.Key.supabasePublishableKey])
    func missingValueIsReported(key: String) {
        #expect(throws: AppConfig.LoadError.missing(key: key)) {
            try AppConfig.load(from: info([key: nil]))
        }
    }

    @Test(arguments: ["", "   "])
    func emptyValueCountsAsMissing(value: String) {
        // What the plist holds when Secrets.xcconfig doesn't define the setting.
        #expect(throws: AppConfig.LoadError.missing(key: AppConfig.Key.supabaseURL)) {
            try AppConfig.load(from: info([AppConfig.Key.supabaseURL: value]))
        }
    }

    @Test func unexpandedBuildSettingCountsAsMissing() {
        #expect(throws: AppConfig.LoadError.missing(key: AppConfig.Key.supabasePublishableKey)) {
            try AppConfig.load(from: info([
                AppConfig.Key.supabasePublishableKey: "$(SUPABASE_PUBLISHABLE_KEY)",
            ]))
        }
    }

    @Test(arguments: ["https:", "http://abcdefghij.supabase.co", "abcdefghij.supabase.co"])
    func urlMustBeHttpsWithAHost(url: String) {
        // "https:" is what's left when the xcconfig line is written https://... (comment).
        #expect(throws: AppConfig.LoadError.invalidURL(url)) {
            try AppConfig.load(from: info([AppConfig.Key.supabaseURL: url]))
        }
    }

    @Test func secretKeyIsRefused() {
        #expect(throws: AppConfig.LoadError.secretKeyInApp) {
            try AppConfig.load(from: info([
                AppConfig.Key.supabasePublishableKey: "sb_secret_do-not-ship",
            ]))
        }
    }

    @Test func appBundleHasAValidConfig() throws {
        // Fails when Config/Secrets.xcconfig is missing or wrong on this machine.
        _ = try AppConfig.load(from: Bundle.main.infoDictionary ?? [:])
    }
}
