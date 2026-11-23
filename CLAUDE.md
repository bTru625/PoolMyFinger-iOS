# CLAUDE.md: Pool My Finger (PMF)

Shared context for everyone working on this repo and for their AI coding tools. Claude Code loads this file automatically. Read all of it before changing code.

- **Owner of this file:** Brett (frontend / iOS lead). Last updated 2026-11-22.
- **Decisions here are agreed.** Do not change a decision in code without agreeing it with the team. Items marked **TBD** are not decided: do not build on a guess. Ask, or build the part that does not depend on the answer.
- **If you change this file**, add a line to the Changelog at the bottom (date, who, what changed), so the team can see what moved.

---

## 1. The product

Pool My Finger (PMF) is an iOS app that puts the schedules of Montréal's free public pools in one searchable place. It helps swimmers find a free swim, plan swims, log them and track progress. Later phases add Apple Health data and Swim Buddy leaderboards.

- **Problem:** schedules live on separate montreal.ca pool pages, in different formats, mostly in French, and they change by season and without notice.
- **Audience:** recreational and lap swimmers in Montréal who use municipal pools.
- **Only free pools are shown.** There is no free or paid filter.
- **Not in scope:** Android or web apps, booking or paying for entry (Loisirs Montréal handles registration), real-time occupancy, medical advice, pool photos (City photos cannot be reused).

**Phases**

- **Phase 1 (now):** accounts, Swim Times (schedule browser with filters), pool detail, plan a swim (with weekly repeats, reminders, calendar and one Swim Buddy), Home dashboard, manual swim logging, progress and goals, Profile.
- **Phase 2:** Apple Health import, Swim Buddy leaderboards.
- **Phase 3 (undecided):** public leaderboard, endurance and speed goals, voice commands, group swims. AI swim plans ("Finn") were dropped on 2026-11-19.

## 2. Repo and project setup

- Xcode project `PMF.xcodeproj`, app sources in `PMF/`. Branch from `main` for each feature and merge back into `main`.
- **SwiftUI only**, App lifecycle (`PMF/App/PMFApp.swift` is the single `@main`). No storyboards, no `AppDelegate` or `SceneDelegate`. Xcode generates the Info.plist from build settings, merged with a small `PMF/Info.plist` that only holds custom keys (the Supabase URL and key, see below), because generated Info.plists can't hold custom keys.
- **iOS 26.0 minimum** (app target and project). The UI uses iOS 26 APIs: Liquid Glass (`glassEffect`), `Tab`, `tabViewBottomAccessory`, `tabBarMinimizeBehavior`.
- Swift language mode 5. One Swift package: **supabase-swift** (Supabase Swift SDK), used for **Auth only** (see section 8). A second package, **GoogleSignIn-iOS** (product `GoogleSignIn`, 9.x), is used only to connect Google Calendar (section 7.6, P6); its client ID and reversed client ID go in `Config/Secrets.xcconfig` as `GOOGLE_CLIENT_ID` and `GOOGLE_REVERSED_CLIENT_ID`.
- **Config:** `Config/App.xcconfig` is the app target's base configuration and includes `Config/Secrets.xcconfig`, which is **gitignored** and holds `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY`. `App.xcconfig` also sets `API_BASE_URL` (the FastAPI backend, default `http://localhost:8000` for the Simulator; override it in `Secrets.xcconfig` to test on a phone against your Mac's Wi-Fi address). Plain http is allowed only to local addresses (`NSAllowsLocalNetworking`). New machine: copy `Config/Secrets.example.xcconfig` to `Config/Secrets.xcconfig` and fill it in. `Core/Config/AppConfig.swift` reads and checks the values; the app stops at launch with a clear message if they're missing.
- **Apple Health (Phase 2, started 2026-11-21):** the HealthKit capability is on (`PMF/PMF.entitlements`, read only, no clinical records or background delivery), and `Config/App.xcconfig` sets `INFOPLIST_KEY_NSHealthShareUsageDescription`. There is no write (update) usage key because the app never writes to Health.
- **Tests:** the `PMFTests` target (Swift Testing, hosted in the app) lives in `PMFTests/`, whose folders mirror `PMF/` (e.g. `PMFTests/Features/Auth/AuthViewModelTests.swift` tests `PMF/Features/Auth/ViewModels/AuthViewModel.swift`). Run with ⌘U.
- Xcode **synchronized folders**: files created on disk under `PMF/` and `PMFTests/` appear in Xcode automatically. Do not hand-edit `project.pbxproj` to add files.
- UI strings are in **English for now**. Whether launch is French, English or both is TBD, so don't hard-code assumptions that block localization later.

## 3. What is built today (2026-11-20)

**Working (on JSON fixtures served like the backend's API, see `docs/api-fixtures.md`):**

- `App/RootView.swift`: tab bar. Signed in: Home, Swim Times, My Swims, Profile. Guest: Swim Times and Profile only. Signed-in users open on Home, guests on Swim Times. The tab bar's bottom accessory holds the Swim Times search bar on the Swim Times list and "Log a swim" (`LogSwimAccessory`) on the My Swims root; the system slides it beside the tab bar when that minimizes on scroll, and it is hidden on anything pushed on either tab.
- `App/AppSession.swift`: `@Observable` with `mode` = `.restoring` (launch), `.guest` or `.signedIn`, plus the signed-in `user`. It follows Supabase Auth from launch (`follow(_:)`). Any feature opens the sign-in flow with `showAuth(.logIn / .signUp)` and signs out with `signOut()`, without importing the Auth feature.
- Auth (section 6): screens A1–A5 in `Features/Auth/Views` (`AuthFlowView` holds them in one stack, shown full screen by `RootView`), `AuthViewModel`, `AuthValidation` (now in `Core/Models` because Profile's Update info uses it too; email, username, password and code rules), `AuthService` with `SupabaseAuthService` (and `PreviewAuthService` for previews). A1 shows once on first launch. Guests get Log in at the top of Swim Times and Log in / Sign up in Profile; signed-in users get Sign out in Profile. Not built yet: A6 goal setup, the username availability check, log in with a username, P7 delete account.
- Backend calls (`Core/Networking`): `APIClient` sends an `Endpoint<Response>` (method, path, query, JSON body, response type) to the FastAPI backend, adds `Authorization: Bearer <token>` from the Supabase session (`AccessTokenProvider`), refreshes the token and retries once on a 401, and turns failures into `APIError` (not signed in, unauthorized, offline, HTTP status with FastAPI's `detail`, decoding). `JSONCoding` converts snake_case keys and ISO 8601 timestamps. Features add their endpoints with `extension Endpoint where Response == ...` next to their repository and get the client from `@Environment(\.apiClient)`. First endpoint: `GET /me` (`Endpoint+Me.swift`), checked from a debug-only card in Profile.
- Swim Times: `ScheduleListView`, `PoolCardView`, `ScheduleSearchAccessory` (search + filter button with count badge), `ScheduleFilterSheet` / `ScheduleFilterView`, `ScheduleFilter` (filter state and matching), `ScheduleViewModel` (search, filters, default sort).
- Pool detail (S4): tapping a pool card pushes `PoolDetailView` (`PoolDetailViewModel` builds the seven days from today, with slot states Now / Ended / Cancelled, whole-day closures, partial closures and changed hours, plus "Coming up" changes after the week). Header with map preview (MapKit, static, only when the pool has coordinates), Directions (Apple Maps, by coordinates or address), last-confirmed note and stale warning, City page link, Report a problem (placeholder page, form TBD), data credit. Signed in: plannable slots push `PlanSwimRequest`; guests see plain times. The search accessory hides while anything is pushed on Swim Times (`ScheduleViewModel.navigationPath`).
- Home (H1, part): `Features/Home/Views/HomeView` with `HomeViewModel` and `HomeRepository` (`APIHomeRepository`: builds the dashboard from the profile, goal, swims, planned swims and C.Flo routes; preview scenarios regular / distance goal / duration goal / new user / no goal via `APIClient.fixtures(...)`). `CFloCard` shows the C.Flo score; tapping it opens `CFloInfoSheet` (bottom sheet). `WeeklyGoalCard` is the goal ring (`WeeklyGoalProgress` turns a `WeeklyGoal` plus this week's totals into the fraction and the words). `HomeDashboard.weeklyGoal` is nil when the user has no goal. **The app does not calculate C.Flo**: the score comes from the data (where it's calculated is not decided). The phrase from `CFloPhrases` by trend (placeholder phrases, `TODO`; max 60 characters) shows under the score in `CFloPhraseCard`. `NextSwimCard` (primary teal fill, horizontal row): day ("Now", "Today", "Tomorrow" or the date), time, pool and "With [buddy]" when paired, or "Nothing planned yet" (the H6 "Find a swim" button is a `TODO`); no countdown or Directions yet. `UpcomingSwimsCard`: expandable (closed by default), the swims after the next one in a lazy list that shows three rows and scrolls for the rest; hidden when there are none. Planned swims use the new shared `Core/Models/ScheduledSwim` (pool, start, end, planned or cancelled, `swimmingWith` buddy). `ConsistencyTrackerCard`: Month tab (default) is a calendar grid with a circle per day, filled when the user swam, faded day numbers, today ringed; the All Time tab (`AllTimeChartsView`) shows one Swift Chart: swims per month as a smooth line (last segment fades into the current month, y axis to best month + 1; the current month's axis label is in the accent colour; scrolls sideways past 6 months; tap shows a month's figure). The Time and Distance per month charts moved to My Swims on 2026-11-22 (so `AllTimeChart`, `MonthlyTotal` and `HomeViewModel.monthlyTotals` are gone). `HomeDashboard.swimAmounts` (minutes and metres per swim) now only feeds the Month tab's totals. The card has no title and the chart has no footnote. The Month / All Time selector is the system segmented picker, coloured app-wide by `DesignSystem/Theme/PMFSegmentedAppearance` (tint track, primary teal selected segment, `onPrimary` / `text` labels). The Month tab ends with the month's total time and distance (`CalendarMonth.minutes` / `metres`). The x and y axes shared by Home's chart and My Swims' graphs are `DesignSystem/Components/PMFPeriodAxes`.
- My Swims (F1, reworked 2026-11-22): `Features/MySwims/Views/MySwimsView` with `MySwimsViewModel` (navigation path, sessions, graph pickers, the selected swim) and `MySwimsRepository` (`APIMySwimsRepository`). No page title. From the top: `SwimAccomplishmentsCard` (all-time swims, distance and time, then personal bests: farthest swim, longest swim, best week; a best with no data is left out), `SwimProgressView` (the graphs card, hidden until a swim is logged), then "Past swims" as `SwimSessionCard`s, newest first. The pure numbers are in `Models/SwimStats` (`accomplishments`, `weeklyTotals`, `monthlyTotals`, `PeriodTotal`). **Graphs card:** a Weeks / Months segmented picker on top, the bar graph, and a Time / Distance segmented picker under it (switching slides the graph sideways toward the side of the picker the new option is on). Weeks are the last 6 calendar weeks (this one included), labelled by the day they start; Months run from the first swim's month to this one and scroll sideways past 6. The current period is dimmer with an accent-coloured axis label; tapping a bar shows that period's figure above the graph. Time is in hours, distance in km. **Past swims:** each card shows the date and start time, the pool and, when a swim has them, its total time and distance. Tapping one opens `SwimDetailSheet`. The old This week / This month `SwimSummaryCard`s are no longer shown (the file is kept, unused). "Log a swim" is `LogSwimAccessory` in the tab bar's bottom accessory (installed by `RootView`, like the search bar; the label centred in the system's full-width glass container with no icon, the whole bar tappable; the container's outer glass can't be hidden, so a small capsule inside it isn't an option), so it slides down beside the tab bar when that minimizes; hidden while Log a swim is pushed. It pushes `LogSwimView` (F5). The older bottom-right `LogSwimButton` is kept unused: as a bottom safe-area inset it never dropped, because minimizing the tab bar doesn't change the safe area.
- My Swims history, details and editing (F2 / F7, 2026-11-22, on sample data): `SwimDetailSheet` is a bottom sheet (medium and large) with the swim's date, time, pool, an "Apple Health" tag when it came from there, totals, the workout with repeats expanded step by step (`ExpandedWorkout`) and notes; all read only. A ⋯ menu in the top corner has **Edit** and **Delete**. Delete asks "Delete this swim?" first, then reloads the list and closes the sheet. Edit turns the same sheet into `LogSwimView` in edit mode (title "Edit swim", Cancel, "Save changes"), with every field filled from the saved swim; saving or cancelling brings the details back. `LogSwimViewModel(editing:)` keeps the swim's id (saving replaces it) and its planned swim link (that planned swim stays in the pull-down, even when older than three weeks). `MySwimsRepository` gains `deleteSession(id:)`. **Apple Health swims** (`SwimSession.source == .appleHealth`; Phase 2 will set it, the sample data has one fictional swim) can only have their strokes, pool and notes changed (pool and notes decided editable 2026-11-22): the form shows the date and start time greyed out and the distances, times, rests and repeats as plain text, with a stroke pull-down on each exercise (`StrokeOnlyWorkout`), the pool picker and notes live, no Pre-Planned Swim card and no Quick Log / Manually Log. `LogSwimViewModel.draft` enforces this (it is the saved swim with only the strokes (`SwimSession.replacingStrokes`), pool and notes replaced), so a UI mistake can't change anything else. **This only protects the app: the backend must refuse changes to anything but the stroke, pool and notes on an Apple Health swim** (section 8, item 4).
- Log a swim (F5 / F6, 2026-11-21, on sample data): `LogSwimView` with `LogSwimViewModel`, `QuickLogSheet`, `PoolPickerSheet`, and Manually Log's `LogWorkoutView` (pushed; `LogWorkoutViewModel`) with `ExerciseSheet`, `SetSheet` and `RestSheet` (`ExerciseDraft` holds the typed numbers). Shared rows are in `Views/WorkoutComponents.swift` (`ExerciseSummary`, `RestSummary`, `SetSummary`, `DraggableItemRow` with the 6-dot grip and ⋯ menu, `deleteConfirmation`). The shared model is `Core/Models/SwimSession`: `items` is an ordered list of `WorkoutItem` (`.exercise(SwimExercise)` or `.set(SwimSet)`), and a `SwimSet` has `rounds` and ordered `SwimSetItem`s (`.exercise` or `.rest(SwimRest)`); `Stroke` and `SwimLocation` are there too. Repeats, rest and totals are worked out on the model (`segments`, `swumExercises`, `totalMetres`, `totalSeconds`). Screen rules that don't need the UI are in `Features/MySwims/Models/LogSwimRules.swift` (`LogSwimRules.loggablePlannedSwims`, `PoolPickerList`, `SwimTimeText`). `MySwimsRepository` fetches, saves and deletes `SwimSession`s and also supplies planned swims and pools (`APIMySwimsRepository`; with the fixtures, new logs last until relaunch). `Core/Services/PostalCodeLocator` (`MapKitPostalCodeLocator`, MapKit's `MKGeocodingRequest`) turns the saved postal code into a location for the pool picker's "Near you"; Swim Times can reuse it for distance sorting. Not built yet: Home's "Log it" prompt.
- Weekly goal setting (F4, 2026-11-21): `Core/Services/GoalStore` (`@Observable`, owned by `RootView` and put in the environment; read it as an optional, `@Environment(GoalStore.self) private var goals: GoalStore?`, so previews without one still work) loads and saves through `GoalRepository` (`APIGoalRepository`; the fixtures start at 5 swims a week and keep changes until relaunch). The bottom sheet is `Features/MySwims/Views/GoalSheet` with `GoalSheetViewModel`; Home and Profile open it through `@Environment(\.goalSheetDestination)` (`Core/Navigation/GoalSheetDestination`), so they don't import My Swims. The goal rules (wheel ranges, defaults, raise steps, wording) are on `WeeklyGoal.Kind` / `WeeklyGoal` in `Core/Models/WeeklyGoal.swift`. Home shows the store's goal in place of the sample dashboard's (`HomeViewModel.applyGoal`).
- Plan a swim (S5) is a **placeholder** (`Features/Planner/Views/PlanSwimView`) showing the pool and slot. Features open it with a `PlanSwimRequest` navigation value (`Core/Models`); `RootView` supplies the screen through `@Environment(\.planSwimDestination)` (`Core/Navigation`), so Schedule (and later Home) don't import Planner.
- `Features/Schedule/Repository/ScheduleRepository.swift`: protocol `ScheduleRepository` with `APIScheduleRepository` (GET /pools, the backend's catalog contract, mapped by `Core/Networking/CatalogMapping`).
- **Data layer (2026-11-22):** every repository calls the backend's routes through `APIClient.appData`. Until the routes exist, `FixtureServer` answers them from `PMF/Resources/Fixtures/*.json` (fictional: "Piscine Test ...", `test_` users), shifting the dates to today. Catalog JSON follows the backend's contract exactly; user-data routes are the frontend's proposal. Differences, proposals and how to switch to the real API: `docs/api-fixtures.md`. Previews and tests use `APIClient.fixtures(<scenario>)` or `PMFFixtures.pools()`. `SeedData.swift` and the `Sample...` repositories are gone.
- Models with real code: `ScheduledSwim`, `Pool` (with `status(at:)`, the 5-day `isStale(at:)` rule, optional latitude/longitude, `sourceURL` and `exceptions`), `ScheduleException` (closed or modified, all day or a time range), `PlanSwimRequest`, `FreeSwimSlot`, `Region`, `PoolType` (indoor, outdoor), `SwimmerType`. Fixture pools have rough borough-centre coordinates, a montreal.ca link, a cancelled session, closed days and one pool-wide closure.
- Profile (P1, P2, P3, P4, P5, P8): `ProfileView` with a name and username header (no card, inline title) and three cards (Swim Buddies with a "New Request(s)" badge; Preferences, Notifications and About and legal; Sign out and Delete account), Swim Buddies screens, Preferences, `AboutLegalView` with `CFloAboutView` ("What is C.Flo?"; its "Use C.Flo in your own project" link has a `TODO` until the GitHub repo exists), and placeholder pages for the privacy policy, terms and report a problem. Light / Dark / System appearance picker. Not built: the Calendar row (P6).
- Design system (section 5).

- Apple Health (Phase 2, scaffold only, 2026-11-21): `Features/HealthKit/` with `HealthKitService` (protocol and `@Entry healthKitService`), `AppleHealthService` (on `HKHealthStore`; availability works, the permission request and the workout query are `TODO`s), `PreviewHealthKitService` (fictional swims), the `AppleHealthSwim` model (raw workout, stays on the phone), `HealthImportViewModel` and `ConnectAppleHealthView` (L1, not linked from Profile or My Swims yet).

**Empty placeholders** (file exists, no code): `ScheduleCache`, `Features/Calendar`, `Features/Planner`, the models `Schedule`, `CalendarConnection`, `FreeWindow`, `BusyInterval`, plus `DurationFormatter` and `DistanceFormatter`. Home's log prompt is not built yet. The pool card list doesn't use closures yet ("Closed today" status is not built).

`ScheduleMapView` exists but a map view is **not in Phase 1**.

## 4. Code structure and rules

Feature-first folders, MVVM inside each feature (View, ViewModel, Repository or Service).

```
PMF/
├── App/            PMFApp, RootView, AppSession
├── Features/
│   ├── Auth/       Views, ViewModels, Models, Services (AuthService, SupabaseAuthService, SupabaseClient+Shared)
│   ├── Home/       Views, ViewModels, Models (HomeDashboard, CFloPhrases), Repository
│   ├── Schedule/   Swim Times + pool detail: Views, ViewModels, Models (ScheduleFilter), Repository
│   ├── Planner/    Plan a swim, buddy requests: Views, ViewModels, Repository
│   ├── MySwims/    My Swims tab: logging, history, progress, goals (Views, ViewModels, Models)
│   ├── Calendar/   CalendarService protocol + provider implementations
│   └── Profile/    Views, ViewModels, Repository (account, Preferences, Swim Buddies, About)
├── Core/
│   ├── Models/     models shared by more than one feature
│   ├── Networking/ backend client: APIClient, Endpoint (+ one file per shared endpoint), APIError, JSONCoding, WireFormat, DTO mapping (CatalogMapping, UserDataMapping), Fixtures/ (FixtureServer, FixtureShift, APIClient.appData, PMFFixtures)
│   ├── Services/   AccountActions (sign out and delete account; implemented by Auth)
│   ├── Navigation/ PlanSwimDestination (opens Plan a swim without importing Planner), PoolDetailDestination (opens pool detail by id without importing Schedule)
│   └── Persistence/ScheduleCache (offline schedules)
├── DesignSystem/   Theme, Components, Formatters (UI only)
└── Resources/      Fixtures/ (JSON the FixtureServer serves); localization later
```

- Each feature holds its own views, view model and repository or services. Types and rules only that feature uses (filter state, field validation) go in the feature's `Models/`; types several features use go in `Core/Models/`.
- `Core/Networking` is only the client for the FastAPI backend. The Supabase SDK client (`SupabaseClient+Shared.swift`, Auth only) lives in `Features/Auth/Services/`.
- **Features do not import each other.** Shared types go in `Core/`.
- `DesignSystem/` is for UI only, no business logic.
- View models are `@MainActor @Observable final class`. Models are value types (`struct`, `Hashable`, `Sendable`).
- Data access goes through a repository protocol (follow `ScheduleRepository`). Repositories send `Endpoint`s with an `APIClient` (default `.appData`) and map DTOs to app models at that boundary; they never read fixture files themselves. New data: add the JSON to `Resources/Fixtures`, the route to `FixtureServer`, and the shape to `docs/api-fixtures.md`.
- All calendar access goes through one `CalendarService` protocol in `Features/Calendar/`.
- Each tab's root view owns its own `NavigationStack`. Don't nest another one inside a pushed screen.
- The progress screen is `SwimProgressView`, not `ProgressView` (a built-in SwiftUI type).
- Phase 2 adds `Features/HealthKit/` and `Features/Leaderboards/` without reshaping Phase 1 folders.
- Keep `#Preview` blocks working for every view, including a guest variant where the screen differs.

## 5. Design system

Use these instead of raw values. Files are in `DesignSystem/`.

- **Colours (`PMFColor`, "Pool & Coral", light and dark built in):** `background`, `surface` (cards), `tint` (quiet fills), `primary` (teal: buttons, active tab, toggles, links), `accent` and `accent2` (coral, reserved for moments that matter: goal progress, reminders; the Next swim card uses `primary`), `text`, `textSecondary`, `onPrimary`, `separator`.
- **Spacing `PMFSpacing`:** xs 4, s 8, m 12, l 16, xl 24, xxl 32. **Radius `PMFRadius`:** chip 12, button 18, card 24.
- **Type `PMFFont`:** system fonts with Dynamic Type (`screenTitle`, `headline`, `body`, `secondary`, `chip`, `eyebrow`, `metric`). `.pmfEyebrow()` for small uppercase labels.
- **Components:** `.pmfCard()`, `PMFChip`, `PMFFilterChip`, `PMFPoolIcon` (indoor and outdoor variants), `PMFButtonStyle`, `.pmfGlass()` and `PMFGlassIconButton`, `.pmfScreenBackground()`, `.pmfToast($message)` with a `PMFToastMessage` (`.success` or `.error`; a short message on glass at the top that clears itself after a few seconds and doesn't move anything on the screen; `RootView` shows confirmations that outlive a screen, e.g. after the sign-in flow closes).
- **Liquid Glass** only on floating controls and custom bars, never on content cards. Tint glass only for a primary action.
- Status is shown with **text plus colour, never colour alone**. Support Dynamic Type and VoiceOver labels on icon-only buttons.
- Appearance override is stored under `AppAppearance.storageKey` and applied in `RootView`.
- Time format follows the phone's 12/24-hour setting (no in-app toggle).

## 6. Authentication (being built now)

**Decided:** accounts use **email, a unique username and a password, managed in Supabase Auth**. There is **no Sign in with Apple** and no Google sign-in. (Older project docs that mention Sign in with Apple are out of date.)

**Screens and flow**

- **A1 First launch:** a short features explainer and **Log in / Sign up**, with "Skip for now, continue as guest" underneath.
- **A2 Sign up:** email, username, password. Usernames are unique and chosen here.
- **A3 Confirm email (required before the account works):** the user types an **8-digit code** from the email into the app (8 boxes; typing moves to the next box, pasting fills them all). Includes Resend, "Wrong email?" (go back and change it) and a way out to guest mode.
- **A4 Log in:** email or username, and password. **Decided:** a username also works, since usernames are unique and can't contain "@" (so the app can tell the two apart). Not built yet: it needs a backend route that finds the account for a username.
- **A5 Forgot password:** **email only** (decided 2026-11-23: a username lookup here would let anyone check which usernames exist). Three screens: 1. the email; 2. the 8-digit code (continues on its own once complete), with Resend (60-second wait) and "Use a different email"; 3. the new password, typed twice ("New password" and "Confirm new password"; Save is enabled once they match). Once the code is accepted on screen 2 it can't be used again, so screen 3 has no Back; if the new password is rejected (too weak, same as before), the reason shows as a toast and the user tries another one there. Screen 3's Save button never moves: errors are toasts and the length hint keeps its line. A successful reset signs out the account's other devices, closes the flow and shows a toast ("Password changed. Other devices were logged out."). Closing the flow on screen 3 before a password was saved signs out, so nobody stays signed in without having set a password.
- **A6 Goal setup** after the first sign-up only: one skippable question, "How often do you want to swim each week?" (1, 2, 3, 4 or more, or No goal right now).
- Returning signed-in users open on **Home**. Sign out is in Profile.
- **P7 Delete account** is in the **Profile tab**: a warning, password re-entry, then **immediate and permanent** deletion of the account and the user's data.

**Guest mode:** no account. Guests get Swim Times and Profile only. Plan and save actions are **hidden, not greyed out**, and nothing looks locked. A Log in button sits at the top of Swim Times; Profile shows Log in / Sign up above Preferences and About.

**Implementation notes**

- `Features/Auth/Services/AuthService` wraps Supabase Auth behind a protocol (so previews and tests can use a fake). `AuthViewModel` drives the screens and sets `AppSession.mode`. Restore the saved session on launch.
- Supabase's confirmation and recovery emails send a link by default. For the code flow the email templates must include the code (`{{ .Token }}`), and the app verifies it with the OTP verify call (signup type for A3, recovery type for A5). The code length is Supabase's "Email OTP Length" (8) and must match `AuthValidation.codeLength`. Emails go through custom SMTP (Resend), since Supabase's built-in sender can't use custom templates.
- A `Profile` row (username, displayName, timezone) is created for each auth user. Username uniqueness should be enforced in the database (case-insensitive unique index), with an availability check in A2 for a friendly error.
- **Account deletion cannot be done with the app's publishable key.** It is a FastAPI endpoint (using the backend's secret key) that verifies the user and deletes the auth user and their rows.
- The app ships only the Supabase URL and **publishable** key (`sb_publishable_...`, the replacement for the legacy anon key, which Supabase retires at the end of 2026). Never put a secret key (`sb_secret_...`), the service role key, the Gemini key or any other secret in the app or in git. `AppConfig` refuses a secret key.
- The app never reads or writes database tables itself (section 8). The backend enables RLS on every table with no policies, so the tables can't be reached with the publishable key; FastAPI enforces "users only see and change their own data" in code. Catalog endpoints are public (no sign-in needed), so guests can browse.
- Username uniqueness and the A2 availability check go through the FastAPI backend.
- Rate-limit Swim Buddy requests per user per day (see section 7.7).

## 7. Screens and user flow

Screen IDs (A1, S4, H3 ...) match the team's wireframes and the Notion screens list.

**Navigation:** four bottom tabs when signed in (Home, Swim Times, My Swims, Profile); two for guests (Swim Times, Profile). The My Swims tab was called Fitness until 2026-11-20; screen IDs keep the F prefix.

### 7.1 Swim Times (tab; open to guests)

- **S1 Pool list:** cards with pool icon (indoor or outdoor), borough tag, name, address, status text and an expandable section with today's free-swim times (or the times for the days picked in the filter).
  - Status text: "Free swim now", "Next: 5:00 pm", "No free swim today", "Closed today".
  - Default order: "Free swim now" first, then alphabetical. Distance sorting only when a postal code or location is given.
  - Data credit under the header (Ville de Montréal open data, CC-BY 4.0) with an "About this data" sheet (S6).
  - Stale-data disclaimer when the pool was last **successfully checked** more than 5 days ago. Offline, saved schedules stay visible with a "Last verified" line.
- **Search bar** in the tab bar accessory while the large "Swim Times" title is showing; once the title collapses on scroll, the search field and filter button move into the nav bar, in line with the small title, and the accessory goes away (`ScheduleViewModel.isNavBarCollapsed`): searches pool names, addresses and boroughs. Filter button inside it with a count badge. A mic button (dictation into the search box) and a "Swim now" quick chip above the bar are designed but not built (the chip may be dropped if it clutters).
- **S2 Filter drawer:** removable chips for active filters, "Clear all", "Show N results". Filters:
  - Swimmer Type: All-Ages, Adults-Only, Family, Seniors (multi-select). A slot with no audience counts as all ages. "Seniors" depends on the data.
  - Pool Type, Indoor / Outdoor: shown only while at least one outdoor pool has free-swim slots (an outdoor pool with none is closed for the season). If the data later carries season dates, use them instead.
  - Day of week, multi-select, with Today and Tomorrow shortcuts.
  - Time range: shows every slot that overlaps the range, with a toggle for "only slots fully inside my range". With no day chosen, searches the next 7 days, soonest first.
  - Neighbourhood (boroughs), multi-select.
  - Near a postal code (above Neighbourhood): a field pre-filled from the saved Preferences postal code plus a toggle (off until the user turns it on, or starts typing when nothing was pre-filled); lists pools nearest first. Distance, by postal code (saved on the phone) or "Use my location" (only while the app is open, never stored).
  - Swim now: slots open now with at least 30 minutes left, plus slots starting within the next hour. Turning it on clears day and time; choosing a day or time turns it off.
- **S3 Results:** for time, day and Swim now searches, one card per slot, e.g. "Monday: 5:00pm – 6:25pm", "Now – ends 6:25 pm", "Starts in 40 min".

### 7.2 Pool detail (S4)

Header with icon, borough and indoor or outdoor tags (the name is the nav bar title), address, small map preview and Directions. Full week of free-swim times starting today (swimmer-type label on slots when known). Closure and changed-day notices. Last verified date, stale disclaimer and data credit. Link to the pool's City page. Report a problem (form TBD). **Signed in:** tapping a slot opens Plan a swim. **Guests** see plain times. Pool length is not shown.

### 7.3 Plan a swim (S5, full page)

- Prefilled pool and slot. Date defaults to the next occurrence and is limited to dates the schedule covers.
- "Repeat weekly": repeats until the pool's schedule ends.
- Start and end time default to the whole slot.
- Optional Swim Buddy request (one buddy per swim).
- Calendar: "Add to my calendar" toggle if Google Calendar is connected, otherwise "Connect Google Calendar". The provider is **Google Calendar** (decided 2026-11-18).
- Reminder: None (default), 15 minutes, 1 hour, 2 hours before.
- **S7** after the first saved swim: the app's own explanation first, then the iOS notification permission prompt only if the user taps Yes. "Not now" asks again at the next planned swim.
- Saved swims live in the **in-app calendar, which is the source of truth**.

### 7.4 Home (tab, signed in)

- **H1:** a welcome line at the top (no page title); then one container card in one of two versions. **No weekly goal:** the C.Flo score and, beside it, the C.Flo phrase text (or, without a score, what to do to get one, e.g. "Set a weekly swim goal to start your C.Flo."), then a "Set myself a goal" button that opens the goal sheet (section 7.5, F3 / F4). **With a weekly goal:** the C.Flo block (score, with the phrase under it) and a goal ring side by side (the ring fills the whole square and is centred in it, filling with the share of the goal done, no title, the figures in the middle: "Completed 3/5 swims", "Swam 3 / 11 km so far" or "Swam 1.5 / 6 hrs so far"). **Both versions then share** the Next swim card as a full-width horizontal row, right above the expandable Upcoming swims. The expandable Upcoming swims list closes the card (collapsed by default, only when there are swims after the next one). The C.Flo score is always at the top left: no background, not square, as wide as the card beside it and only as tall as its content (the word "C.Flo" left-aligned on top, the number centred below it; tapping anywhere on it opens a short explanation in a bottom sheet, no hint button). The Next swim card is filled with the **primary** colour (teal, not the coral accent): date and time, the pool name as a link to that pool's page, buddy. Under the score, in the space left beside the square, is the C.Flo phrase (small centred italic text, no background, about three lines; **phrases must be at most 60 characters**, `CFloPhrases.maxLength`; nothing shows when there is no phrase, which is the case without a goal or C.Flo history); a consistency tracker with a Month / All Time segmented picker, and Month (calendar grid, filled circle on swim days, then the month's total time and total distance written out) and All Time tabs (no "Consistency" title on the card, no footnotes under the charts). All Time shows one chart, swims per month as a smooth line (last segment fading into the current month, y axis to best month + 1; the current month's axis label is in the accent colour; scrolls sideways past 6 months; tapping shows a month's figure). Time and Distance per month are in My Swims (2026-11-22); "Next swim" card (pool, time, countdown, Directions, "with [buddy]" when paired); weekly goal ring plus "Goal met 9 of the last 12 weeks" (no streak resets, no red); upcoming swims; after a planned swim ends, "Did you swim at Pool X today? Log it" with details prefilled.
- **H2:** in-app calendar of saved swims, opened from an icon at the top of Home.
- **H3 Swim detail:** edit, directions, cancel, send swim request. Shows the swim's status when something on the City's page affects it (see "Swim status and notices" below).
- **H4:** send a swim request to one Swim Buddy for one date.
- **H5:** cancelling a repeating swim offers "Delete this swim" or "Delete this and all future swims at this pool, same day and time".
- **H6** empty state: "Nothing planned yet" with a Find a swim button.

**Swim status and notices** (decided 2026-11-21)

- Each planned swim has a status that the **backend computes** from the current catalog (never stored on the swim): on as planned; **cancelled** (the City marked that session cancelled; one date only); **no longer on the schedule** (the City dropped the slot; every later date); **pool closed**; **partial closure** (the pool-detail warning, at either level).
- Every status badge says when the City's page was last checked, e.g. "The City marked this session cancelled · checked 2 h ago".
- **Notices only for swims in the next 48 hours.** Later swims just show the badge. Notices (schedule changes, buddy requests, paired-swim changes) come from the backend and show as an in-app list when the app opens.
- **No push notifications for now:** free Apple developer accounts can't use push, and the team has no paid Apple Developer Program account yet. Push stays the goal. Until then, when the app opens (or refreshes in the background), it also cancels or rewrites the reminder of an affected swim and updates its Google Calendar event, so no reminder fires for a cancelled swim.
- If the City republishes the same slot (same weekday, time and audience) in a new schedule period, the swim moves to it silently, with no notice.

### 7.5 My Swims (tab, signed in)

- **F1 (decided 2026-11-22):** no page title. From the top: an **accomplishments** card (all-time swims, distance and time, then personal bests: farthest swim, longest swim, best week); a **graphs** card (time and distance by week, the last 6 calendar weeks, and by month; hidden when nothing is logged; the Time and Distance month charts moved here from Home); then the **past swims** as horizontal cards (date and start time, pool, total time and distance when available). The old This week / This month square cards were replaced by these. "Log a swim" sits in the tab bar's bottom accessory, its label centred, and when the tab bar minimizes on scroll it slides down to sit in line with it (the same container as the Swim Times search bar, so the glass spans the slot's width). (Whether the Goals area also lives on this page is TBD; goals are set from Home and Profile.)
- **Progress (not built yet):** pace per 100 m (only exercises with both distance and time) and a stroke breakdown. Metrics will be reviewed after testing.
- **F2 / F7 History (decided 2026-11-22):** tapping a past swim opens a bottom sheet with its details, **read only**, and a ⋯ menu in the top corner to **Edit** or **Delete** (delete asks for confirmation). Editing turns the same sheet into the Log a swim layout, with the saved values filled in. **Apple Health swims (Phase 2) can only have their strokes, pool and notes edited (pool and notes decided editable 2026-11-22):** not the date, start time, distance, times, rests or repeats (and nothing added, moved or deleted in the workout), so leaderboards stay fair (they rank by distance only, regardless of stroke, so the stroke edit itself is harmless; the date and distance are what must stay fixed). Pool, notes and the planned swim link are locked too for now (**TBD:** whether pool and notes should stay editable).
- **F3 / F4 Goals (decided 2026-11-21):** **one goal at a time**; saving a new one replaces the current one, whatever its type. Types: Frequency (swims per week), Time (duration per week) and Distance (metres per week). The goal **carries over** week to week until edited (no "same as last week"), on the app's usual week. Goal pause is TBD.
  - **Set / edit:** a bottom sheet (`GoalSheet`, as tall as its content, drag indicator). Title "Set a weekly goal" or "Edit my goal"; a Frequency / Time / Distance segmented picker; scroll wheels with "per week" under them; Save ("Set goal" / "Save goal"). Closes on save.
  - **Wheels:** Frequency one wheel, 1–10 swims (raised from 7 on 2026-11-21). Time two wheels, hours 0–20 and minutes in 15-minute steps (no 0 minutes when hours is 0). Distance two wheels, km 0–50 and hundreds of metres (100 m steps; no 0 m when km is 0). Ranges are proposals Brett hasn't confirmed; they live on `WeeklyGoal.Kind.targetRange`.
  - **Quick raise (edit only, on the current goal's own type):** Frequency +1; Time +30 min, +1 hr; Distance +500 m, +1 km. Raises are from the current goal; a button that would go past the wheel's top is hidden. Tapping one disables Save (and the picker, wheels and other buttons), moves the wheels to the new value, waits 0.75 s, then saves and closes.
  - **Time goals count** each swim's total time: exercise times plus counted rest (decided 2026-11-21). A swim with no exercise times adds no time.
  - **TBD:** whether swimmers can choose to leave rest out of their time goal (a setting); whether the A6 sign-up question switches to this sheet.
- **F5 Log a swim (decided 2026-11-21):** from the top:
  - **Planned swim** pull-down, blank ("None") by default. It lists planned swims that are not cancelled, have started, aren't logged yet and are no more than 3 weeks old (from the start of that day), most recent first. Picking one fills in its date, start time and pool, and the saved swim is linked to it, so it drops off the list.
  - **Date, start time and pool share one card**, with the date and the start time on their own lines. The date and time default to the planned swim's when one is picked, otherwise now, and can't be in the future.
  - **Pool (optional):** a picker with a search field at the top. Under two letters typed: the swimmer's pools (any pool in their logged or planned swims), then the 5 closest to the postal code saved in Preferences (only when one is saved and found), then all pools, each alphabetical. From two letters: only pools whose name matches, alphabetical (case and accents ignored). "Other pool" is for a pool not in the list, with an optional free-text name.
  - No pool-length chip on screen (removed 2026-11-21; the log still stores 25 m).
  - **Log Workout** card: the workout so far (tapping it opens Log Workout), then **Quick Log** (left, only before anything is logged; a bottom sheet with one exercise for the whole swim, stroke "Mixed", no rest or repeats) and **Manually Log** (pushes the Log Workout view).
- **Log Workout view (Manually Log, decided 2026-11-21):** its own pushed page titled "Log Workout", with **Add Exercise** and **Add Set** at the top and **Save Log** in the toolbar (enabled once there's at least one exercise or set). Save Log sends the workout back to Log a swim; going back without saving keeps the earlier workout. Exercises and sets show as horizontal cards with a 6-dot grip on the left (press and drag to reorder) and a ⋯ menu on the right (Edit / Delete). A set shows as a container of its exercise and rest cards.
  - **Add Exercise** (bottom sheet, Cancel / Add): Stroke as a pull-down, then a Distance and time card (no hint text), then a **Rest** card with a toggle (off by default) that shows the rest time when on, then the Repeats card.
  - **Add Set** (bottom sheet, Cancel / **Log Set**): **Add Exercise** and **Add Rest** buttons with the set's repeat count under them in the same card, then the set's exercise and rest cards (drag to reorder, ⋯ to edit or delete). A new set repeats once until changed. Add Exercise in a set is the same sheet without the Rest card; Add Rest is a timed rest. A set needs at least one exercise.
  - **Every delete asks for confirmation** ("Delete this exercise?" / set / rest).
  - **Totals** card, read only: distance and time. Time is the sum of exercise times plus counted rest; there is no typed total time, so a swim with no exercise times adds no time.
  - Optional notes, then Save (no hint text above it).
- **F6 Exercise:** stroke (default Mixed), distance, duration, rest after (outside a set only). Distance **or** duration is required. **Distances are metres only** (lengths were dropped on 2026-11-21); durations are minutes and seconds.
- **Rest counts toward time** (decided 2026-11-21): an exercise's rest is repeated with it, after each repeat. A set plays its exercises and rests in order every round, so rests between exercises repeat each round and a rest at the end of the set is the rest for the block. Rest after the last repetition counts unless nothing comes after it in the swim.
- **Repeats:** an exercise can repeat itself N times (Repeats card), and a set repeats its exercises and rests N rounds in order (exercises inside a set can also have their own repeats). Shown condensed while logging, expanded (a, b, c, b, c) in the detail view. Repeats and rounds go up to 50.
- **Strokes (decided 2026-11-21):** front crawl, backstroke, breaststroke, butterfly, kick, pull, drill, mixed.

### 7.6 Profile (tab; reduced for guests)

- **P1 Signed in:** the page title is inline and centred (like Preferences), then the name (display name, or username if none) and "@username" as plain text on the background (no card, no avatar). Then four cards: Swim Buddies alone (shows a "1 New Request" / "n New Requests" badge only when there are incoming requests); **Edit My Goal** alone (reads **Add Goal** when there's no goal; shows the goal, e.g. "5 swims a week"; opens the goal sheet); Username and Password (change username and password), Preferences, Calendar, Notifications (opens this app's page in iOS Settings) and About and legal together; Sign out and Delete account. Appearance picker is already built.
- **P2 Guest:** Log in / Sign up, then Preferences and About.
- **Username and Password** (was "Update info"; `UpdateInfoView`): first row of the settings card. Two cards with their own Save buttons: a new username (same rules as sign-up; unique, checked by the backend) and a password change (current password, new password, confirm). Account actions go through `AccountActions` (placeholder until the backend and auth wiring exist).
- **P3 Preferences:** appearance and a default postal code (on the phone only). No distance unit setting: distances are metres only (2026-11-21).
- **P6:** connect or disconnect **Google Calendar** (Google Sign-In SDK with the `calendar.events.owned` and `calendar.freebusy` scopes). Shows the connected Google account's email.
- **P8 About and legal:** data credit, a C.Flo section linking to **What is C.Flo?** (`CFloAboutView`: a longer plain-language explanation than the Home hint sheet, plus a "Use C.Flo in your own project" row for a GitHub repo that doesn't exist yet, `TODO` in the code; keep it consistent with `CFloInfoSheet`), privacy policy, terms, report a problem, app version. Privacy policy, terms and report a problem are **placeholder pages** for now (title plus an "under development" message, with a `TODO:` in the code) until the website and the report form exist.

### 7.7 Swim Buddies (Phase 1)

- A Swim Buddy is a **connection between two users**, not just a per-swim invite. **Naming (decided 2026-11-18):** in the app, `SwimBuddy` (`Core/Models/SwimBuddy.swift`) is this connection. The per-swim pairing is a separate "swimming with" field on `ScheduledSwim`. This differs from the backend UML, where `SwimBuddy` means a per-swim invite; the backend team should rename to match (see section 8). Added by **exact username only** (no browsable directory); the other person must accept. Limits on requests per day.
- **P4:** buddy list with Remove; pending requests with Accept, Decline, Block. **P5:** "Add a Swim Buddy".
- One buddy per swim. A request covers one date (repeating series with a buddy is TBD).
- **Paired swims:** on accept, the buddy gets their own copy of the swim with a hidden "swimming with" field. If either person cancels or changes date, time or pool, the pairing ends, the label goes, and the other person is notified; their swim stays.
- Removing a buddy keeps shared swims and drops the "swimming with" label.

### 7.8 Phase 2 (for awareness; don't build yet)

- **Apple Health (L1, L4, L5):** connect from Profile or My Swims; reads swimming workouts only (pool and unknown location; no heart rate or calories); import last 90 days or only new swims. Imported swims are read-only, tagged "Apple Health" and complete a matching planned swim. Overlap with a hand-logged swim asks "Same swim?" and keeps the wearable version. Raw workout data stays on the phone; only summaries sync.
- **Leaderboards (L2, L3):** single opt-in switch in Profile (appear and see). Swim Buddies board only at launch. Only Apple Health swims count. **Ranking is by distance only, regardless of stroke** (decided 2026-11-22). Stroke and time don't affect the board.

## 8. Backend: what the frontend expects

The backend team's UML (domain model) is the source for entity names. Table names and column types are the backend's call.

**Architecture:** a Python scraper runs a queue of ScrapeTasks (one fetch per pool page). If the page content hash changed, it queues an LlmJob; Gemini Flash turns the free-text French timetable into a Schedule with FreeSwimSlots. FastAPI validates and writes to Supabase (Postgres, Auth, RLS). Gemini only ever sees public pages, never user data.

**The app talks to the FastAPI backend only** (agreed 2026-11-17). All catalog and user data goes through the backend's JSON API; the app never queries Supabase tables. The Supabase SDK is used **only for Supabase Auth** (sign up, codes, log in, sessions). Every request for user data sends `Authorization: Bearer <access token>` from the Supabase session; the backend verifies it against the project's public keys (JWKS) and uses the token's user ID. The backend's own docs (`ARCHITECTURE.md`, `CLAUDE.md` in the backend repo) describe the API side.

**Catalog (public read):** `GET /pools` and `GET /pools/{id}`, as in the backend's draft contract (backend `docs/api-catalog-contract.md`): pool with region, pool type, closure, `last_verified_at`, opening hours, swim periods with their slots (stable ids, `cancelled_on`), and notes. The app's `Pool` / `FreeSwimSlot` / `ScheduleException` are built from it in `CatalogMapping`; where the app reads it differently or needs more, see `docs/api-fixtures.md` part 2.

**User data (RLS):** Profile, UserSchedule (one per profile, the in-app calendar), ScheduledSwim (the slot it was planned from, linked by id; startsAt, endsAt; planned or cancelled by the user; calendar event id; its schedule status is computed, see 7.4), Notification (in-app notices), SwimBuddy, CalendarConnection. FreeWindow and BusyInterval are computed, never stored.

**Frontend mapping notes**

- `Pool.lastVerified` in the app maps to `last_verified_at`, which **must be the last successful check**, not the last change (drives the 5-day stale rule).
- `FreeSwimSlot` in the app uses `dayOfWeek` 1 = Sunday ... 7 = Saturday (Apple `Calendar` numbering) and minutes since midnight. The backend sends weekday names and "17:00:00" strings; `WireFormat` converts them at the repository boundary.
- User data (profile, swims, planned swims, goal, C.Flo, buddies) uses routes **proposed by the frontend** (`docs/api-fixtures.md` part 3) until the backend agrees or changes them.
- `SwimSession` is the app's **manual** swim log model. The UML's `SwimmingSession` is HealthKit-only (Phase 2). Reconcile when the backend adds the manual entity.

**Needed from the backend for Phase 1 (not yet in the UML)**

1. Auth as in section 6: Profile with unique username, email OTP confirmation and recovery, server-side account deletion.
2. **Swim Buddy connection** entity (two profiles, status pending/accepted/declined/blocked, request limits), plus per-swim pairing with each user's own copy and a "swimming with" link. **Naming:** the app uses `SwimBuddy` for the connection (not a per-swim invite as in the UML); the per-swim pairing is a "swimming with" link on `ScheduledSwim`. Please rename the UML's per-swim `SwimBuddy` so the names match.
3. **Weekly repeating swims:** repeat until the schedule ends, "delete this" vs "this and all future", and each date's schedule status (section 7.4), closures on a repeat date included.
4. **Manual swim entity:** session (start date and time, optional pool **or** a free-text "other pool" name, optional notes, pool length 25 m default, optional link to the planned swim it completes) with an ordered workout of exercises and sets. Exercise: stroke (default Mixed), distance in metres, duration in seconds, rest after in seconds (not inside a set), repeat count. Set: rounds and an ordered list of exercises and rests (rest = seconds). The app's model is `SwimSession` and the contract is `MySwimsRepository`. A planned swim with a linked log counts as logged. Home and goals need each swim's total time (exercise times plus counted rest) and metres. The app also **edits and deletes** a log: `saveSession` with an existing id replaces it, and `deleteSession(id:)` removes it (a planned swim it completed counts as not logged again). Each log has a **source** (`manual` or `appleHealth`). **The backend must enforce the Apple Health lock:** for an Apple Health swim it accepts a change to an exercise's stroke, the pool and the notes only and refuses a change to the start time, distances, durations, rests, repeats or structure (the app only hides those fields; it is not a security check). Deleting an Apple Health swim must not let a later import bring it back as a duplicate (keep its HealthKit UUID as a deleted marker).
5. **Goals:** **one per user** (decided 2026-11-21; replaces "several"), carrying over week to week until changed; type swims per week, metres per week or minutes per week; weekly target. The app's contract is `GoalRepository` (fetch the goal or none; save one, replacing the current goal). Home also needs this week's totals (swims, metres, minutes) to draw the goal ring.
6. **Slot audience** (All-Ages, Adults-Only, Family, Seniors) and activity type (lap swim vs free swim) on slots, if the source data supports it.
7. **Calendar:** the provider is Google Calendar (decided 2026-11-18), so the UML's `googleEventId` on ScheduledSwim and `CalendarConnection` (accountEmail, calendarId, connectedAt) stand as modelled. The app connects with the Google Sign-In SDK on the device.
8. **Notifications:** an in-app list of notices (schedule changes for swims in the next 48 hours, buddy requests, paired-swim changes) with unread and mark-read. Push later, once there is a paid Apple Developer account (device tokens are not in the model yet).

## 9. Open decisions (TBD)

Do not build past these without checking with Brett and the team.

- Push notifications: wanted, on hold until the team has a paid Apple Developer account (free accounts can't use push). In-app notices until then (section 7.4).
- Report a problem form design.
- Whether swimmers get a setting to leave rest out of their time goal (rest counts toward time by default).
- Goal pause; My Swims secondary navigation (switcher vs tabs); Progress metrics review.
- Apple Health swim edits (Phase 2): the app locks everything but the stroke, pool and notes (decided 2026-11-22). Open: what happens to a deleted Apple Health swim when Health syncs again? Proposed: the import skips any workout whose HealthKit UUID the backend already has (unique per user), and a delete keeps a hidden marker so the swim isn't re-imported (section 8, item 4). (Resolved 2026-11-22: leaderboards rank by distance only, so a stroke edit can't affect them.)
- What the accomplishments card shows (all-time totals and three personal bests are a first proposal) and whether the This week / This month totals come back somewhere.
- **TODO (Brett):** make sure the borough (neighbourhood) names the app shows are short. The pool detail header puts the borough tag beside the Indoor / Outdoor tag; keep names to about 20 characters so both fit on one line (about 15 beside "Indoor & outdoor"), or the tags wrap. Long official names (e.g. "Côte-des-Neiges–Notre-Dame-de-Grâce") need a short display name. Done in the app's `Region` mapping (decided 2026-11-22: the backend sends the official name and never shortens it; `CatalogMapping` has the `TODO`). Not built yet.
- Whether the "Swim now" chip and Home calendar icon stay (clutter check).
- Repeating swims with a buddy beyond one date; larger group swims (Phase 3).
- "Seniors" swimmer type depends on the data.
- Launch language (French, English or both); Canadian data residency (Quebec Law 25).
- FastAPI and scraper hosting; whether scraping montreal.ca is permitted or a City feed exists.
- Where HealthKitWorkout lives (Phase 2): must stay on device if it holds raw health data.
- Colour customization: do users get several colours to pick from? (Brett to decide.)
- A small website for the privacy policy (required by the App Store).

## 10. Working agreements for AI tools

- Read this file and the existing code in the feature you are touching before writing new code. Match existing patterns (`ScheduleRepository`, `ScheduleViewModel`, `PMFColor`, `PMFSpacing`).
- Stay inside the feature you were asked to work on. Don't refactor other features or the design system without asking.
- Don't re-introduce Sign in with Apple, storyboards, UIKit app lifecycle, or a map view in Phase 1.
- Guest mode must never show locked or disabled controls; hide signed-in-only actions instead.
- Never commit secrets, API keys or `.xcuserdata`. Never send user data to Gemini or any free AI tier.
- Test data must be fictional and clearly labelled.
- Build (⌘B) and check `#Preview`s before committing. Small commits with clear messages; branch from `main`.
- If code you are writing contradicts this file, stop and flag it rather than silently picking one.
- **Don't add on-screen text explaining how a feature works** (helper captions, hints, "tap to…" lines) unless the design or Brett explicitly asks for it. Labels, values and error messages are fine.

## Changelog

- 2026-11-23 (Shayan, via Claude): A5 Forgot password is three screens: email, code (`ResetPasswordView`, with Resend and "Use a different email") and new password (new `NewPasswordView`, with a confirm field). The code is checked once and a rejected new password can be retried without a new code (`AuthService` splits the reset into `verifyRecoveryCode` and `setNewPassword`); other devices are signed out after a reset (`signOutOtherDevices`); Close after an accepted code signs out (`AuthViewModel.close()`); success shows a toast, and a rejected new password shows as an error toast so the Save button doesn't move (`AuthField` gets `reservesHintSpace`). New design-system component `PMFToast` / `.pmfToast` with `PMFToastMessage` (success or error); `RootView` shows the success one (`AuthFlowView` gets `onNotice`). Log in with a username is recorded as decided (from the backlog), not built; A5 stays email only. The TBD is removed from section 9 (sections 3, 5, 6, 9).

- 2026-11-22 (Brett, via Claude): seed data replaced by JSON fixtures served like the backend's API (sections 3, 4, 8). Catalog JSON follows the backend's draft contract; user-data routes (`/me/profile`, `/me/swims`, `/me/planned-swims`, `/me/goal`, `/me/cflo`, `/me/buddies`) are the frontend's proposal. New: `FixtureServer` (answers `APIClient` requests from `Resources/Fixtures`, shifts dates to today, keeps writes in memory), `APIClient.appData`, DTOs and endpoints, `CatalogMapping`, `UserDataMapping`, `WireFormat`, and `API...Repository` for Schedule, My Swims, Home, Goals, Profile and Swim Buddies. Removed: `SeedData.swift`, the `Sample...` repositories and `Pool.with(id:)`. Discrepancies and proposals: `docs/api-fixtures.md`.
- 2026-11-22 (Brett, via Claude): My Swims' "Log a swim" moves back into the tab bar's bottom accessory (`LogSwimAccessory`, label centred, no + icon) so it slides down beside the minimized tab bar like the Swim Times search bar; the bottom-right `LogSwimButton` didn't move and is kept unused (sections 3, 7.5).
- 2026-11-22 (Brett, via Claude): Apple Health swims keep the pool and notes editable (only the date, start time, distances, times, rests, repeats and structure are locked); the import should skip workouts already imported (sections 3, 7.5, 8, 9).
- 2026-11-22 (Brett, via Claude): leaderboard simplified: it ranks by distance only, regardless of stroke (section 7.8). The ranking-metric TBD is closed (section 9).
- 2026-11-22 (Brett, via Claude): My Swims view built on sample data (sections 3, 4, 7.4, 7.5, 8, 9). New top card of accomplishments (replaces the This week / This month squares), a graphs card (time and distance by the last 6 weeks and by month; hidden until a swim is logged), and the past swims as cards. Tapping one opens a read-only bottom sheet with a ⋯ menu (Edit, Delete with confirmation); Edit turns the sheet into the Log a swim form with the saved values. Apple Health swims (new `SwimSession.source`) can only have their strokes edited. Home keeps the Month calendar and the swims-per-month line; its Time and Distance month charts moved to My Swims. `MySwimsRepository` gains `deleteSession`. New: `SwimStats`, `SwimAccomplishmentsCard`, `SwimSessionCard`, `SwimProgressView`, `SwimDetailSheet`, `PMFPeriodAxes`. Removed: `AllTimeChart`, `MonthlyTotal`. Log a swim button slides down in line with the collapsed tab bar.

- 2026-11-21 (Brett, via Claude): Apple Health scaffold on the `healthkit` branch: HealthKit capability (read only) and the Health read usage text in `App.xcconfig`; `Features/HealthKit/` with the service protocol, a skeleton `AppleHealthService`, a preview service, `AppleHealthSwim`, `HealthImportViewModel` and `ConnectAppleHealthView`, plus `HealthImportViewModelTests` (sections 2, 3).

- 2026-11-21 (Shayan, via Claude): what happens when the City cancels or changes a swim (sections 7.2, 7.4, 8, 9): statuses computed by the backend, "checked X ago" on every badge, notices only for swims in the next 48 hours, two levels of partial-closure warning, slot ids stay stable so a planned swim links to its slot, and in-app notices instead of push until there's a paid Apple Developer account. Also carried over the 2026-11-19 change below, which was missing from this copy.
- 2026-11-21 (Brett, via Claude): "Based on your filters" is a normal card with a primary-colour border (not filled); the pool detail address sits above the icon and tags; added a TODO for short borough names (sections 7.2 and 9).

- 2026-11-21 (Brett, via Claude): pool detail (section 7.2): "Based on your filters" card (normal surface, primary-colour border) under Directions, listing the week's upcoming slots that match the day / time / swimmer type / Swim now filters (hidden when none apply or none match; only when opened from Swim Times); days with no free swim get no card; swimmer type is a badge beside the time; the pool name is no longer repeated under the nav bar title; the icon lines up with the tags.

- 2026-11-21 (Brett, via Claude): when the filter has days picked, a pool card's expandable section lists the free-swim times for those days (grouped by day) instead of today's (section 7.1).

- 2026-11-21 (Brett, via Claude): the Pool Type filter is hidden unless some outdoor pool has free-swim slots (`ScheduleViewModel.showsPoolTypeFilter`); a selected Outdoor choice is cleared when it goes. The out-of-season TODO is removed (section 7.1, section 9).

- 2026-11-21 (Brett, via Claude): filter sheet tidy-up (section 7.1): postal code toggle reads "Near a Postal Code" with no helper text and is never saved from the filter; Time is its own untitled card; "Indoor or outdoor" is now "Pool Type" without the seasonal note; added a TODO to hide Pool Type out of season (section 9).

- 2026-11-21 (Brett, via Claude): the filter sheet closes all the way when swiped down from full size (only the full stop is offered there) (section 7.1).

- 2026-11-21 (Brett, via Claude): Swim Times filter sheet (section 7.1): more top spacing, opens at half height with a "More filters" button to expand, Neighbourhood is a multi-select pull-down menu, new "Near a postal code" group above it (field pre-filled from Preferences, toggle, nearest-first sort via `PostalCodeLocator`; a sort, not a hide).

- 2026-11-21 (Brett, via Claude): removed the Done button beside the search field above the keyboard; it is full width (section 7.1).

- 2026-11-21 (Brett, via Claude): Swim Times search accessory says just "Search"; tapping it hands over to a field above the keyboard (`ScheduleViewModel.isSearchActive`), with return / scroll handing back (section 7.1).

- 2026-11-21 (Brett, via Claude): Swim Times search stays in the bottom accessory and slides beside the minimized tab bar (shorter placeholder when inline); the move-to-nav-bar code is commented out (sections 3 and 7.1).

- 2026-11-21 (Brett, via Claude): the tab bar minimizes on scroll on Swim Times again (the fixed-tab-bar line in `RootView` is commented out, not deleted) (section 3).

- 2026-11-21 (Brett, via Claude): Swim Times has a collapsing large title again; when it collapses the search bar moves from the bottom accessory into the nav bar (sections 3 and 7.1).

- 2026-11-21 (Brett, via Claude): Home, no-goal version: the C.Flo score and the phrase sit side by side at the top, then the "Set myself a goal" button, then the Next swim card, which is now always the horizontal row and shared by both versions (the square Next swim layout is removed) (sections 3, 7.4).
- 2026-11-21 (Brett, via Claude): Manually Log redesigned: the Log a swim card is "Log Workout", and Manually Log pushes a Log Workout view (Add Exercise / Add Set, Save Log; draggable exercise and set cards with ⋯ Edit / Delete; deletes confirm). Add Exercise sheet: stroke pull-down, Distance and time, Rest toggle, Repeats. Add Set sheet: Add Exercise / Add Rest, set repeat count, Log Set. The model changes from flat exercises with repeat groups to `WorkoutItem` (exercise or set) and `SwimSet` items (exercise or rest); "Select / Repeat together" is gone. `ExerciseEditorSheet` is replaced by `ExerciseSheet`, `SetSheet`, `RestSheet` and `QuickLogSheet` (sections 3, 7.5, 8).

- 2026-11-21 (Brett, via Claude): new working agreement: no on-screen explanations of how features work unless asked (section 10). Log a swim drops the Pre-Planned Swim caption and the Repeat together hint; the pool picker's "Other pool" row drops its subtitle.

- 2026-11-21 (Brett, via Claude): Log a swim layout: date, start time (each on its own line) and pool in one card; the "When" and "Pool" titles, the pool-length chip and the planned-swim card's old title are gone ("Pre-Planned Swim", " - " when none); "Exercises" is "Log Exercises" with no explanation text and buttons Quick Log (left) and Manually Log; Totals is read only (distance and time); the typed total time and the hint above Save are removed. Manually Log sheet redesign is a TODO (sections 3, 7.5, 8).

- 2026-11-21 (Brett, via Claude): Log a swim (F5 / F6) built on sample data: planned swim pull-down (3 weeks, unlogged, most recent first), date and start time, pool picker (your pools, 5 nearest to the saved postal code, all; search from two letters; "Other pool" with an optional name), exercises with Quick log, repeats and repeat groups, rest counted toward time, optional typed total time when no exercise has a time, notes. Metres only: lengths dropped, `DistanceUnit` deleted and the Preferences setting removed. Strokes decided. New `SwimSession` model (replaces the temporary `LoggedSwim`), `LogSwimRules`, `PostalCodeLocator`; `MySwimsRepository` saves swims and supplies planned swims and pools. New TBD: a setting to leave rest out of time goals (sections 3, 7.5, 7.6, 8, 9).

- 2026-11-21 (Brett, via Claude): Profile's "Update info" row and screen are renamed "Username and Password" (the view is still `UpdateInfoView`) (section 7.6).
- 2026-11-21 (Brett, via Claude): Profile's Edit My Goal / Add Goal row moves to its own card, between the Swim Buddies card and the settings card (section 7.6).
- 2026-11-21 (Brett, via Claude): the Frequency goal wheel goes up to 10 swims a week (was 7) (section 7.5).
- 2026-11-21 (Brett, via Claude): weekly goal setting built (F3 / F4): one goal at a time that carries over, set and edited in a bottom sheet with scroll wheels and quick raise buttons (+1 swim; +30 min / +1 hr; +500 m / +1 km) that save after a 0.75 s pause. Profile gets an "Edit My Goal" / "Add Goal" row under Swim Buddies; Home's no-goal button reads "Set myself a goal" and opens the sheet. New `GoalStore`, `GoalRepository` (sample, in memory), `GoalSheetDestination`, `GoalSheet` / `GoalSheetViewModel`; goal rules on `WeeklyGoal` (sections 3, 7.4, 7.5, 7.6, 8).
- 2026-11-21 (Brett, via Claude): Home's All Time charts slide sideways when switched, in the direction of the picked option's place in the selector (section 7.4).
- 2026-11-21 (Brett, via Claude): Home: the C.Flo score is no longer square. It's the top-left block of the top card, as wide as the card beside it and as tall as its content, with the title back above the score, and the C.Flo phrase comes back as small transparent text under it (new `CFloPhraseCard`; phrases are limited to 60 characters, `CFloPhrases.maxLength`). Both layouts (with and without a goal) share this block (sections 3, 7.4).
- 2026-11-21 (Brett, via Claude): Home's All Time tab has three charts (swims line, time bars, distance bars), one shown at a time with a segmented picker under the graph (no vertical paging), starting on the one that matches the weekly goal (swims if no goal). `HomeDashboard` gains `swimAmounts`; the backend will need to supply minutes and metres per swim. The consistency card drops its "Consistency" title and the chart footnotes; the system segmented pickers are recoloured to the app palette (new `PMFSegmentedAppearance`, called from `PMFApp`); the Month tab shows the month's total time and distance (sections 3, 5, 7.4, 7.5).
- 2026-11-21 (Brett, via Claude): debug builds only: a "DEBUG: weekly goal" switch above Home's top card flips it between the goal and no-goal versions (`HomeViewModel.debugHasGoal`, inside `#if DEBUG`; section 3).
- 2026-11-21 (Brett, via Claude): Home top card has two versions. Without a weekly goal: C.Flo and Next swim squares plus a "Set a goal for this week" button. With one: C.Flo and a goal ring (swims, distance or duration; "Weekly Goal"), then Next swim as a horizontal row. The Next swim card is now primary teal instead of coral. New goal type: duration per week, so the goal types are swims, distance and duration (sections 3, 5, 7.4, 7.5, 8). New `Core/Models/WeeklyGoal`; `HomeDashboard.hasGoal` became `weeklyGoal`.
- 2026-11-20 (Brett, via Claude): Home: the C.Flo phrase is hidden for now, and the Upcoming swims list moves into the same container card as C.Flo and Next swim, without its own card (section 7.4).
- 2026-11-20 (Brett, via Claude): Home top area is one container card: C.Flo (transparent, tap for the explanation, hint button removed), Next swim (centred date and time, pool name links to pool detail through the new `Core/Navigation/PoolDetailDestination`), and the centred phrase. Seed pools now have stable ids (sections 3, 4, 7.4).
- 2026-11-20 (Brett, via Claude): the consistency tracker's Lifetime tab is now All Time, drawn as a smooth line (the segment into the current month fades; its axis label is accent coloured) instead of bars (sections 3, 7.4).
- 2026-11-20 (Brett, via Claude): Profile gets an Update info row (first in the settings card) and `UpdateInfoView` for changing the username and password; `AccountActions` gains `changeUsername` and `changePassword` (placeholder implementations, TODOs for the real ones). `AuthValidation` moved from `Features/Auth/Models` to `Core/Models` so Profile can use it without importing Auth (sections 3, 4, 7.6).
- 2026-11-20 (Brett, via Claude): Home: Next swim is now the square beside the C.Flo score, the phrase is plain text below them, Upcoming swims starts collapsed, more space above the welcome line. Profile: inline centred title, full name instead of a greeting. New TBD: colour customization (sections 7.4, 7.6, 9).
- 2026-11-20 (Brett, via Claude): Home gets a welcome line ("Welcome back [first name]", or "Welcome [first name]" without swim or C.Flo history) and the C.Flo card becomes two equal squares, score (hint top right, "C.Flo" bottom left) beside the phrase; card contents are vertically centred on Home and My Swims (sections 3, 7.4).
- 2026-11-20 (Brett, via Claude): My Swims summary cards are square with shorter text ("3 sessions", "135 mins", "4500 m"); the Log a swim button's font matches the sessions line; Home and My Swims have no page title (nav bar hidden on their roots); the C.Flo card on Home has no background (sections 3, 7.4, 7.5).
- 2026-11-20 (Brett, via Claude): My Swims: "Log a swim" is now a small bottom-right button inside the tab (no longer in the tab bar accessory; `LogSwimAccessory` renamed `LogSwimButton`), and the top of the page has This week / This month summary cards on sample data (sections 3, 7.5).
- 2026-11-20 (Brett, via Claude): Profile layout reworked: greeting header without a card, Swim Buddies in its own card with a "New Request(s)" badge, Preferences / Notifications / About in one card (section 7.6). New "What is C.Flo?" page under About and legal, with a placeholder "Use C.Flo in your own project" link. `Profile.firstName` added.
- 2026-11-20 (Brett, via Claude): Home gains the Next swim card and the expandable Upcoming swims list, on sample data, with a shared `ScheduledSwim` model (sections 3, 4).

- 2026-11-20 (Brett, via Claude): Home H1 started: C.Flo card with hint sheet, C.Flo phrase (placeholders), consistency tracker (Month grid, Lifetime chart) on sample data. No C.Flo calculation in the app (sections 3, 4, 7.4).

- 2026-11-20 (Brett, via Claude): the Fitness tab is renamed **My Swims** (tab, docs, `Features/SwimLog` → `Features/MySwims`, `SwimLogListView` → `MySwimsView`). "Log a swim" moved from the top of F1 to the tab bar's bottom accessory, pushing a blank `LogSwimView` (sections 3, 4, 7, 9).
- 2026-11-20 (Brett, via Claude): pool detail S4 built on seed data, with a Plan a swim placeholder (section 3). New `ScheduleException` and `PlanSwimRequest` models, `Pool` gains coordinates, `sourceURL` and exceptions, and `Core/Navigation/PlanSwimDestination` (section 4). `AboutDataSheet` moved to its own file.
- 2026-11-19 (Shayan, via Claude): dropped AI swim plans ("Finn") from Phase 3 (section 1).
- 2026-11-18 (Shayan, via Claude): folder tidy-up, no code changes (sections 2, 3, 4): `SeedData` to `Core/SampleData/`, the Supabase client to `Features/Auth/Services/SupabaseClient+Shared.swift`, `AuthValidation` and `ScheduleFilter` to their feature's `Models/`, and `PMFTests/` folders now mirror `PMF/`.
- 2026-11-18 (Shayan, via Claude): backend API client in `Core/Networking` with `API_BASE_URL` config (sections 2, 3 and 4).
- 2026-11-18 (Shayan, via Claude): email codes are 8 digits (Supabase's Email OTP Length), entered in 8 boxes; auth emails go through custom SMTP (Resend) (section 6). Section 3 updated for the auth screens and `AppSession`.
- 2026-11-18 (Brett, via Claude): calendar provider decided: Google Calendar (sections 2, 7.3, 7.6, 8, 9). `SwimBuddy` in the app is the two-user connection, not the UML's per-swim invite; backend asked to rename (sections 7.7, 8). Privacy policy, terms and report a problem are placeholder pages for now (section 7.6). Added `Core/Services/AccountActions` so Profile can sign out and delete accounts without importing the Auth feature (section 4).
- 2026-11-17 (Shayan, via Claude): the app talks to the FastAPI backend only; Supabase SDK for Auth only (sections 6 and 8). Publishable key instead of anon key. Documented the supabase-swift package, `Config/` xcconfig files, the small `PMF/Info.plist` and the `PMFTests` target (section 2).
- 2026-11-17 (Brett, via Claude): first version. Covers product, current code, structure, design system, email/username/password auth in Supabase, the Phase 1 and 2 screen flow, backend expectations and open decisions.
