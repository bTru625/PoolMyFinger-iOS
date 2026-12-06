//
//  NameFilter.swift
//  PMF
//
//  Refuses usernames and display names that contain a word from NameBlocklist, also when it's
//  disguised: upper case, accents, numbers or symbols for letters, separators, repeated
//  letters (claude/pmf-username-filter-plan.md). Pure: no network. AuthValidation uses it, so
//  onboarding and Profile check new names the same way. Names already saved aren't re-checked.
//

import Foundation

nonisolated enum NameFilter {
    /// True when the name contains a word from NameBlocklist.
    static func isBlocked(_ name: String) -> Bool {
        let folded = fold(name)
        for reading in readings(of: folded) {
            let text = removingAllowed(from: reading)
            // Anywhere: the name as one string of letters ("f_u.c k" reads "fuck").
            let letters = runs(of: String(text.filter(\.isLetter)))
            if anywhereRuns.contains(where: { Self.contains(letters, $0) }) { return true }
            // Whole word: the whole name, and each part between separators or digits.
            let candidates = [letters] + parts(of: text).map(runs(of:))
            if candidates.contains(where: { part in wholeWordRuns.contains { Self.isWord(part, $0) } }) {
                return true
            }
        }
        return false
    }

    // MARK: Normalizing

    /// Lowercase, without accents or ligatures: "Crétin" → "cretin", "Œuf" → "oeuf".
    static func fold(_ name: String) -> String {
        var text = name.lowercased()
        for (ligature, letters) in [("œ", "oe"), ("æ", "ae"), ("ß", "ss")] {
            text = text.replacingOccurrences(of: ligature, with: letters)
        }
        return text.folding(
            options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive],
            locale: Locale(identifier: "en_US_POSIX")
        )
    }

    /// Numbers and symbols read as letters. 1 and | can be i or l, so both are tried.
    static let leet: [Character: [Character]] = [
        "0": ["o"], "1": ["i", "l"], "3": ["e"], "4": ["a"], "5": ["s"], "7": ["t"], "8": ["b"],
        "9": ["g"], "@": ["a"], "$": ["s"], "!": ["i"], "|": ["i", "l"], "+": ["t"],
    ]

    /// The text as written, plus every leetspeak reading of it, at most `limit` of them (past
    /// that, characters with two readings keep only the first).
    static func readings(of text: String, limit: Int = 16) -> [String] {
        var results = [""]
        for character in text {
            let options = leet[character] ?? [character]
            if results.count * options.count > limit {
                results = results.map { $0 + String(options[0]) }
            } else {
                results = results.flatMap { result in options.map { result + String($0) } }
            }
        }
        var seen = Set<String>()
        return ([text] + results).filter { seen.insert($0).inserted }
    }

    /// The parts of a name between separators, and between separators or digits:
    /// "con_123" → "con", "123"; "my.ass2" → "my", "ass2", "ass".
    static func parts(of text: String) -> [String] {
        let byPunctuation = text.split { !$0.isLetter && !$0.isNumber }.map(String.init)
        let byDigits = text.split { !$0.isLetter }.map(String.init)
        return Array(Set(byPunctuation + byDigits))
    }

    private static func removingAllowed(from text: String) -> String {
        NameBlocklist.allowed.reduce(text) { $0.replacingOccurrences(of: $1, with: "") }
    }

    // MARK: Matching with repeated letters

    /// A run of one letter: "fuuuck" is f, u×3, c, k.
    struct Run: Equatable {
        let character: Character
        let count: Int
    }

    static func runs(of text: String) -> [Run] {
        var result: [Run] = []
        for character in text {
            if let last = result.last, last.character == character {
                result[result.count - 1] = Run(character: character, count: last.count + 1)
            } else {
                result.append(Run(character: character, count: 1))
            }
        }
        return result
    }

    /// The word's runs appear in order in the text, each at least as long: "fuuuck" contains
    /// "fuck", but "bob" doesn't contain "boob".
    static func contains(_ text: [Run], _ word: [Run]) -> Bool {
        guard !word.isEmpty, text.count >= word.count else { return false }
        for start in 0...(text.count - word.count) where matches(text[start..<(start + word.count)], word) {
            return true
        }
        return false
    }

    /// The whole text is the word, letters possibly repeated.
    static func isWord(_ text: [Run], _ word: [Run]) -> Bool {
        text.count == word.count && matches(text[...], word)
    }

    private static func matches(_ text: ArraySlice<Run>, _ word: [Run]) -> Bool {
        zip(text, word).allSatisfy { $0.character == $1.character && $0.count >= $1.count }
    }

    private static let anywhereRuns = NameBlocklist.anywhere.map { runs(of: $0) }
    private static let wholeWordRuns = NameBlocklist.wholeWord.map { runs(of: $0) }
}
