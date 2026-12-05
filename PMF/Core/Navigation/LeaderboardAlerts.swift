//
//  LeaderboardAlerts.swift
//  PMF
//
//  The two yes/no leaderboard opt-in alerts (decided 2026-12-05), shared so Connect Apple
//  Health, Home and the Feature Tester ask the same way:
//  - after Apple Health is first connected: the public board;
//  - the first time the user has an accepted Swim Buddy: the Swim Buddies board (Home).
//  Both say where the choice can be changed later.
//

import SwiftUI

extension View {
    /// "Join the public leaderboard?" Join runs `onJoin`.
    func publicLeaderboardAlert(isPresented: Binding<Bool>, onJoin: @escaping @MainActor () async -> Void) -> some View {
        alert("Join the public leaderboard?", isPresented: isPresented) {
            Button("Not now", role: .cancel) {}
            Button("Join") { Task { await onJoin() } }
        } message: {
            Text("Your username will be visible to everyone on the public leaderboard. You can change this later in Profile > Preferences.")
        }
    }

    /// "Join the Swim Buddies leaderboard?" Join runs `onJoin`; either answer runs `onAnswer`.
    func buddiesLeaderboardAlert(
        isPresented: Binding<Bool>,
        onAnswer: @escaping @MainActor () -> Void = {},
        onJoin: @escaping @MainActor () async -> Void
    ) -> some View {
        alert("Join the Swim Buddies leaderboard?", isPresented: isPresented) {
            Button("Not now", role: .cancel) { onAnswer() }
            Button("Join") {
                onAnswer()
                Task { await onJoin() }
            }
        } message: {
            Text("You can change this later in Profile > Preferences.")
        }
    }
}
