//
//  AuthValidation.swift
//  PMF
//
//  Checks the A2–A5 fields before anything is sent. Supabase and the backend check again;
//  these only catch typos early with a friendly message.
//

import Foundation

nonisolated enum AuthValidation {
    /// Digits in the confirmation and recovery codes. Must equal Supabase's
    /// "Email OTP Length" (Authentication > Sign In / Providers > Email).
    static let codeLength = 8
    /// Must match or exceed the "Minimum password length" set in Supabase Auth.
    static let minimumPasswordLength = 8
    static let usernameLength = 3...20

    static func normalizedEmail(_ email: String) -> String {
        email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// Something@something.something, no spaces. Real checking is the code email.
    static func isValidEmail(_ email: String) -> Bool {
        let value = normalizedEmail(email)
        guard !value.contains(" "), let at = value.firstIndex(of: "@") else { return false }
        let local = value[..<at]
        let domain = value[value.index(after: at)...]
        return !local.isEmpty && domain.contains(".") && !domain.hasPrefix(".")
            && !domain.hasSuffix(".") && !domain.contains("@")
    }

    /// Usernames are stored lowercase, so "Shayan" and "shayan" are the same name.
    static func normalizedUsername(_ username: String) -> String {
        username.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// Why a username can't be used, or nil when it's fine.
    /// Rules: 3 to 20 characters; letters, numbers, "_" and "."; starts with a letter or
    /// number; no ".." (keeps names readable in a buddy request).
    static func usernameProblem(_ username: String) -> String? {
        let value = normalizedUsername(username)
        guard usernameLength.contains(value.count) else {
            return "Use \(usernameLength.lowerBound) to \(usernameLength.upperBound) characters."
        }
        let allowed = Set("abcdefghijklmnopqrstuvwxyz0123456789_.")
        guard value.allSatisfy(allowed.contains) else {
            return "Use only letters, numbers, \"_\" and \".\"."
        }
        guard let first = value.first, first.isLetter || first.isNumber else {
            return "Start with a letter or a number."
        }
        guard !value.contains("..") else {
            return "Don't use two dots in a row."
        }
        return nil
    }

    static func passwordProblem(_ password: String) -> String? {
        password.count >= minimumPasswordLength
            ? nil : "Use at least \(minimumPasswordLength) characters."
    }

    /// Keeps only digits, at most `codeLength` of them (pasted codes often have spaces).
    static func sanitizedCode(_ code: String) -> String {
        String(code.filter(\.isNumber).prefix(codeLength))
    }

    static func isCompleteCode(_ code: String) -> Bool {
        code.count == codeLength && code.allSatisfy(\.isNumber)
    }
}
