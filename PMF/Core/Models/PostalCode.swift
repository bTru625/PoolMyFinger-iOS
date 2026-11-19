//
//  PostalCode.swift
//  PMF
//

import Foundation

/// A Canadian postal code such as "H2X 1Y4", used to sort pools by distance.
/// Saved on the phone only (Profile > Preferences, P3); never sent to the backend.
nonisolated struct PostalCode: Hashable, Sendable {
    /// AppStorage key, shared by Preferences (sets it) and Swim Times (reads it for distance).
    static let storageKey = "defaultPostalCode"

    /// Letters Canada Post never uses in postal codes.
    private static let unusedLetters: Set<Character> = ["D", "F", "I", "O", "Q", "U"]

    /// Formatted as "A1A 1A1".
    let value: String

    /// Accepts any case, with or without a space or hyphen in the middle.
    /// Returns nil when the text isn't a valid Canadian postal code.
    init?(_ text: String) {
        let compact = Array(text.uppercased().filter { !$0.isWhitespace && $0 != "-" })
        guard compact.count == 6 else { return nil }

        for (index, character) in compact.enumerated() {
            guard character.isASCII else { return nil }
            if index.isMultiple(of: 2) {
                guard character.isLetter, !Self.unusedLetters.contains(character) else { return nil }
            } else {
                guard character.isNumber else { return nil }
            }
        }
        // W and Z are never the first letter.
        guard compact[0] != "W", compact[0] != "Z" else { return nil }

        value = String(compact[0..<3]) + " " + String(compact[3..<6])
    }
}
