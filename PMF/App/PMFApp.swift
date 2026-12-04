
import SwiftUI

@main
struct PMFApp: App {
    @State private var session = AppSession(
        mode: .restoring, profileExists: AppSession.backendProfileCheck
    )
    private let auth: SupabaseAuthService
    /// The backend client; its access tokens come from the Supabase session.
    private let api: APIClient

    init() {
        let auth = SupabaseAuthService()
        self.auth = auth
        // Every repository's client (`APIClient.appData`) sends this account's token.
        AppAccessToken.shared.provider = auth
        AppAccountActions.current = SupabaseAccountActions(auth: auth)
        api = .appData
        PMFSegmentedAppearance.apply()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(session)
                .environment(\.authService, auth)
                .environment(\.apiClient, api)
                .environment(\.healthKitService, AppleHealthService())
                .task { await session.follow(auth) }
                // Google Calendar's consent screen returns to the app with this URL.
                .onOpenURL { url in GoogleSignInAuthorizer.handle(url) }
        }
    }
}
