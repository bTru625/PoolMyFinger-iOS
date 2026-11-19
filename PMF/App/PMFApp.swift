
import SwiftUI

@main
struct PMFApp: App {
    @State private var session = AppSession(mode: .restoring)
    private let auth: SupabaseAuthService
    /// The backend client; its access tokens come from the Supabase session.
    private let api: APIClient

    init() {
        let auth = SupabaseAuthService()
        self.auth = auth
        api = APIClient(baseURL: AppConfig.current.apiBaseURL, tokens: auth)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(session)
                .environment(\.authService, auth)
                .environment(\.apiClient, api)
                .task { await session.follow(auth) }
        }
    }
}
