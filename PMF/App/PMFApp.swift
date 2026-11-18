
import SwiftUI

@main
struct PMFApp: App {
    @State private var session = AppSession(mode: .restoring)
    private let auth: any AuthService = SupabaseAuthService()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(session)
                .task { await session.follow(auth) }
        }
    }
}
