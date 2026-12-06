//
//  NameFilterTests.swift
//  PMFTests
//
//  The username and display name word filter (claude/pmf-username-filter-plan.md). The
//  disguised spellings are generated from NameBlocklist, so this file doesn't repeat the words.
//

import Foundation
import Testing
@testable import PMF

struct NameFilterTests {
    // MARK: Disguises, made from a listed word

    private static let leet: [Character: Character] = ["a": "4", "e": "3", "i": "1", "o": "0", "s": "5"]
    private static let accents: [Character: Character] = ["a": "à", "e": "é", "i": "î", "o": "ô", "u": "ù", "c": "ç"]

    private func leetspeak(_ word: String) -> String {
        String(word.map { Self.leet[$0] ?? $0 })
    }

    private func accented(_ word: String) -> String {
        String(word.map { Self.accents[$0] ?? $0 })
    }

    /// The last letter written four times.
    private func stretched(_ word: String) -> String {
        guard let last = word.last else { return word }
        return word + String(repeating: last, count: 3)
    }

    // MARK: Refused

    @Test(arguments: NameBlocklist.anywhere)
    func anAnywhereWordIsRefusedHoweverItsWritten(_ word: String) {
        let disguises = [
            word, word.uppercased(), "xx\(word)xx", leetspeak(word), accented(word), stretched(word),
            word.map(String.init).joined(separator: "_"), word.map(String.init).joined(separator: " "),
        ]
        for name in disguises {
            #expect(NameFilter.isBlocked(name), "\(name) should be refused")
        }
    }

    @Test(arguments: NameBlocklist.wholeWord)
    func aWholeWordIsRefusedAloneOrAsAPart(_ word: String) {
        let disguises = [
            word, word.uppercased(), "\(word)_123", "my.\(word)", "My \(word.capitalized)",
            leetspeak(word), accented(word), stretched(word),
        ]
        for name in disguises {
            #expect(NameFilter.isBlocked(name), "\(name) should be refused")
        }
    }

    // MARK: Allowed

    @Test(arguments: [
        "classic_swimmer", "Constance", "contact.ca", "Scunthorpe", "Assane", "Dickens", "cockpit",
        "Bob", "therapist", "shiitake", "grape", "technique", "dispute", "culture", "analyst",
        "Essex", "torpedo", "Hitchcock", "raccoon", "Nazir", "Swanky", "Matsushita", "Penelope",
        "Computer", "salopette", "Couillard", "Ana Lisa", "Spice Girl", "skill.swim", "stable",
        "violet", "statuer", "Montréal swimmer", "Shayan", "test_swimmer", "lap.lover_99",
    ])
    func anOrdinaryNameIsAllowed(_ name: String) {
        #expect(!NameFilter.isBlocked(name), "\(name) should be allowed")
    }

    // MARK: Pieces

    @Test func foldingRemovesCaseAccentsAndLigatures() {
        #expect(NameFilter.fold("Crétin Œuf Straße") == "cretin oeuf strasse")
    }

    @Test func oneReadsAsBothIAndL() {
        let readings = NameFilter.readings(of: "1")
        #expect(readings.contains("i"))
        #expect(readings.contains("l"))
    }

    @Test func aDoubleLetterInAWordMustStayDouble() {
        let word = NameFilter.runs(of: "boob")
        #expect(!NameFilter.isWord(NameFilter.runs(of: "bob"), word))
        #expect(NameFilter.isWord(NameFilter.runs(of: "booooob"), word))
    }

    // MARK: AuthValidation

    @Test func aBlockedUsernameGetsTheGeneralMessage() {
        let word = NameBlocklist.anywhere[0]
        #expect(AuthValidation.usernameProblem("swim_\(word)") == AuthValidation.blockedUsernameMessage)
        #expect(AuthValidation.usernameProblem("swim_\(word)", checkWords: false) == nil)
        #expect(AuthValidation.usernameProblem("lane_swimmer") == nil)
    }

    @Test func aBlockedDisplayNameGetsTheGeneralMessage() {
        let word = NameBlocklist.wholeWord[0]
        #expect(AuthValidation.displayNameProblem("Big \(word)") == AuthValidation.blockedNameMessage)
        #expect(AuthValidation.displayNameProblem("Ada Lovelace") == nil)
    }
}
