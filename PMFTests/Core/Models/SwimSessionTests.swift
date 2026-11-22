//
//  SwimSessionTests.swift
//  PMFTests
//

import Foundation
import Testing
@testable import PMF

@MainActor
struct SwimSessionTests {
    private let start = Date(timeIntervalSince1970: 1_790_000_000)

    private func session(_ items: [WorkoutItem]) -> SwimSession {
        SwimSession(startedAt: start, items: items)
    }

    @Test func singleRepeatCountsRestAfterEachRepeatExceptAtTheEnd() {
        // 4 × 100 m in 2:00 with 0:30 rest after each, and nothing afterwards.
        let swim = session([
            .exercise(SwimExercise(stroke: .frontCrawl, metres: 100, durationSeconds: 120, restSeconds: 30, repeatCount: 4)),
        ])
        #expect(swim.totalMetres == 400)
        #expect(swim.swimmingSeconds == 480)
        #expect(swim.countedRestSeconds == 90)
        #expect(swim.totalSeconds == 570)
    }

    @Test func restAfterLastRepeatCountsWhenSomethingFollows() {
        let swim = session([
            .exercise(SwimExercise(metres: 100, durationSeconds: 120, restSeconds: 30, repeatCount: 2)),
            .exercise(SwimExercise(metres: 200, durationSeconds: 240)),
        ])
        #expect(swim.countedRestSeconds == 60)
        #expect(swim.totalSeconds == 120 * 2 + 60 + 240)
    }

    @Test func setRepeatsItsExercisesAndRestsEachRound() {
        let swim = session([
            .set(SwimSet(rounds: 3, items: [
                .exercise(SwimExercise(stroke: .kick, metres: 50, durationSeconds: 60)),
                .rest(SwimRest(seconds: 15)),
                .exercise(SwimExercise(stroke: .pull, metres: 50, durationSeconds: 50)),
                .rest(SwimRest(seconds: 15)),
            ])),
        ])
        #expect(swim.swumExercises.map(\.stroke) == [.kick, .pull, .kick, .pull, .kick, .pull])
        #expect(swim.totalMetres == 300)
        // Six rests of 15 s, minus the very last one.
        #expect(swim.countedRestSeconds == 75)
    }

    @Test func oneRestAtTheEndOfASetIsTheBlockRest() {
        let swim = session([
            .set(SwimSet(rounds: 2, items: [
                .exercise(SwimExercise(metres: 50, durationSeconds: 60)),
                .exercise(SwimExercise(metres: 50, durationSeconds: 60)),
                .rest(SwimRest(seconds: 60)),
            ])),
            .exercise(SwimExercise(metres: 100, durationSeconds: 120)),
        ])
        // The block rest follows each round; the swim continues after the set.
        #expect(swim.countedRestSeconds == 120)
        #expect(swim.totalSeconds == 60 * 4 + 120 + 120)
    }

    @Test func exerciseRepeatsInsideASet() {
        let swim = session([
            .exercise(SwimExercise(stroke: .frontCrawl, metres: 200)),
            .set(SwimSet(rounds: 2, items: [
                .exercise(SwimExercise(stroke: .kick, metres: 50, repeatCount: 2)),
                .exercise(SwimExercise(stroke: .drill, metres: 50)),
            ])),
        ])
        #expect(swim.swumExercises.map(\.stroke) == [.frontCrawl, .kick, .kick, .drill, .kick, .kick, .drill])
        #expect(swim.totalMetres == 500)
    }

    @Test func noTimeWithoutExerciseTimes() {
        let swim = session([.exercise(SwimExercise(metres: 1500, restSeconds: 60, repeatCount: 2))])
        #expect(!swim.hasExerciseDurations)
        #expect(swim.totalSeconds == 0)
        #expect(swim.totalMinutes == 0)
    }

    @Test func validity() {
        #expect(!session([]).isValid)
        #expect(session([.exercise(SwimExercise(metres: 100))]).isValid)
        #expect(session([.exercise(SwimExercise(durationSeconds: 60))]).isValid)
        #expect(!session([.exercise(SwimExercise(restSeconds: 30))]).isValid)
        // A set needs at least one exercise; rests alone aren't enough.
        #expect(!session([.set(SwimSet(items: [.rest(SwimRest(seconds: 30))]))]).isValid)
        #expect(session([.set(SwimSet(items: [.exercise(SwimExercise(metres: 50))]))]).isValid)
    }

    @Test func otherPoolName() {
        #expect(SwimLocation.other(name: nil).displayName == "Other pool")
        #expect(SwimLocation.other(name: "  ").displayName == "Other pool")
        #expect(SwimLocation.other(name: "YMCA").displayName == "YMCA")
        #expect(SwimLocation.other(name: "YMCA").poolID == nil)
    }
}
