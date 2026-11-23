# API fixtures and contract discrepancies (iOS)

Written 2026-11-22 by Brett (via Claude), branch `repos`. Status: fixtures in use, no backend route is live yet.

**Why this exists.** The app now reads all of its data through repositories that call the FastAPI routes with `APIClient`. Until the backend builds those routes, a `FixtureServer` answers the same requests from JSON files in the app bundle. When a route is built, the app switches its client and the repositories stay as they are.

This file has three parts:

1. How the fixtures work (for the iOS team).
2. Where the app reads the backend's catalog contract differently from what it says, or needs something it doesn't say (for the backend team).
3. The user-data routes the frontend is proposing, because the backend has no contract for them yet (for the backend team).

Rule used throughout: **where the backend has a contract, the JSON matches it exactly**, and anything the app needs differently is handled in the app's mapping code and listed in part 2. **Where there is no contract, the frontend proposes one** (part 3). Either can change later.

---

## 1. How the fixtures work

| Piece | Where |
|---|---|
| JSON files | `PMF/Resources/Fixtures/*.json` (bundled with the app) |
| Fake backend | `PMF/Core/Networking/Fixtures/FixtureServer.swift` |
| Date shift | `PMF/Core/Networking/Fixtures/FixtureShift.swift` |
| The client every repository uses | `APIClient.appData` in `PMF/Core/Networking/Fixtures/APIClient+Fixtures.swift` |
| Pools for previews and tests | `PMFFixtures.pools()` |
| DTOs and endpoints | `Core/Networking/Endpoint+Pools.swift`, `Endpoint+UserData.swift`, `Features/Home/Repository/Endpoint+CFlo.swift`, `Features/Profile/Repository/Endpoint+SwimBuddies.swift` |
| Mapping to app models | `Core/Networking/CatalogMapping.swift`, `Core/Networking/UserDataMapping.swift`, plus small mappers in `APIHomeRepository` and `APISwimBuddyRepository` |

**Repositories.** `APIScheduleRepository`, `APIMySwimsRepository`, `APIHomeRepository`, `APIGoalRepository`, `APIProfileRepository` and `APISwimBuddyRepository` replace the `Sample...` repositories. `Core/SampleData/SeedData.swift` is deleted.

**The request path is the real one.** A repository builds an `Endpoint`. `APIClient` sends it with its usual headers and token handling, and `JSONCoding` decodes the answer. Only the transport differs: the fixture server answers instead of `URLSession`. So the fixture JSON is checked by the same decoder the real API will use.

**Dates stay current.** The files are written for the reference day **2026-11-22** (a Sunday). When a file loads, the server moves the dates by however many days have passed since then:
- Every date (`"2026-11-25"`) and timestamp (`"2026-11-21T12:00:00-05:00"`) moves by the same number of whole days, keeping its Montréal wall-clock time.
- Every `"weekday"` value moves the same number of days, so a cancelled Wednesday slot whose `cancelled_on` falls on a Wednesday still lines up after the move.
- `"week_start"` values move by whole weeks only.

The fictional timetable rotates with the date. That's expected.

**Writes last until relaunch.** Logging, editing or deleting a swim, setting a goal and buddy actions change an in-memory copy kept by the shared server. Home and My Swims share that server, so a swim logged in My Swims shows on Home.

**Scenarios for previews.** `APIClient.fixtures(.newUser)` and similar build a fresh server with no delay. The scenarios are `regular`, `distanceGoal`, `durationGoal`, `newUser`, `noGoal` and `empty`. Each one swaps in a few small files (`goal_none.json`, `empty_list.json` ...).

**Editing the data.** Edit the JSON directly. Keep dates relative to 2026-11-22, and keep everything fictional ("Piscine Test ...", `test_` usernames).

**Switching to the real backend.** Set `APIClient.appData` to the real client: the one `PMFApp` builds with `AppConfig.current.apiBaseURL` and the Supabase token provider. If only some routes are live, `FixtureServer` can send those routes on to the network. That pass-through isn't built yet.

**What the old seed data did that the fixtures can't:**
- No pool is "Free swim now" at every hour any more. The old seed added a slot around the current time; fixed JSON can't. Villeray has long midday and evening sessions, so something is usually on.
- The Côte-des-Neiges pool is indoor only now, because the contract allows one pool type per pool.
- No "changed hours" notice appears, because the contract has no dated change of hours (see 2.7).
- Every catalog pool has coordinates and a City link. The "Stale, no map" preview removes them by hand to show the fallbacks.

---

## 2. Catalog: where the app and the contract differ

The contract is the backend's `docs/api-catalog-contract.md` (DRAFT, 2026-11-22). `pools.json` follows its section 3 field for field: 14 fictional pools, 119 slots. The table lists every place where the app reads it in a non-obvious way, or needs more than it says. **Request** marks something we're asking the backend for. **App** marks a change we'll make on our side.

| # | Topic | Contract | What the app does now | Ask / plan |
|---|---|---|---|---|
| 2.1 | Pool ids | `id` is an integer | `Pool.id` is a UUID, so the app builds one from the integer (`12` → `00000000-0000-0000-0000-000000000012`) and can turn it back. | App: may switch `Pool.id` to `Int` later. Nothing needed from the backend. |
| 2.2 | Pool type | One `pool_type` per pool | `Pool.types` is a list, filled with one value: PISI → indoor, PIEX → outdoor, anything else → none. | Question: can a site have both an indoor and an outdoor pool? If so, does it come as two pools or one? |
| 2.3 | Address | `street_address` and `postal_code` are separate | The app shows `street_address` only. | None. |
| 2.4 | Swim periods | Slots sit inside dated periods, and future periods are included | The app's slots have no dates. It keeps only periods that have started and haven't ended **today**. A future period's slots don't appear until it starts. A period ending mid-week keeps showing in the 7-day view after its end. | App: give `FreeSwimSlot` its period's dates when pool detail needs that. Nothing needed from the backend. |
| 2.5 | Slot ids | `slot.id` is stable, and planned swims will point at it | `FreeSwimSlot` doesn't keep it yet. | App: add `slotID` when Plan a swim (S5) is built. |
| 2.6 | Audiences | `children`, `lane_swimming` and `other` exist | They map to "no swimmer type". **The app's filter counts "no type" as All-Ages**, so a children's or lane slot shows under All-Ages. | Decision needed (contract question on audiences): add swimmer types, hide those slots, or keep them under All-Ages. |
| 2.7 | Changed hours | No dated "changed hours" (the app's `ScheduleException.modified`) | Never produced. Pool detail's changed-hours notices won't appear from real data. | Request: should a changed session be a note with a date, or something on the slot? Or does the app drop this notice? |
| 2.8 | Cancelled sessions | `is_cancelled` plus the computed `cancelled_on` | `cancelled_on` becomes a closed time range on that date, reason "The City marked this session cancelled". Pool detail shows it as Cancelled. A slot flagged with no date is ignored. | None. This agrees with contract 4.3. |
| 2.9 | Closed days | Opening hours rows with `is_closed` and dates | Each dated closed range becomes whole closed days (60 days at most). Weekly closed rows are ignored, since the slots already leave those days empty. Hours rows have no reason, so a closed day shows without one. | Optional request: a `reason` (or a note id) on closed rows. |
| 2.10 | Pool closure | `closure` is a notice with no dates | Shown as closed for the next 14 days, with the notice as the reason. | Request: an optional `until` date on `closure`. |
| 2.11 | Notes and slot notices | `notes[]` (including `partial_closure`) and `slot.notice` | Not shown yet. The app's partial-closure warning is built on time-range exceptions, which the contract doesn't send. | App: show notes and notices in pool detail and the swim status (CLAUDE.md 7.4). Nothing needed from the backend. |
| 2.12 | Free pools | `access` is free, paid or unknown (question 1) | Only `free` is shown, because unknown isn't free. One constant, `CatalogMapping.shownAccess`, controls this. | Answer to question 1: return all three and let the app filter. If many pools are "unknown", the team should decide whether to show them. |
| 2.13 | Borough names | Official name, never shortened (resolved) | Official name shown as is. | App: short display names, still a TODO (CLAUDE.md 9). |
| 2.14 | `image_url`, past periods (question 4) | Omitted | Not needed. | Answer to question 4: the app needs neither. |
| 2.15 | `open_now` (question 6) | App computes it | The app computes status from the slots and exceptions. | Answer to question 6: keep it in the app, because it works offline. |
| 2.16 | Unused fields | `source_id`, `phone`, `fees_note`, `external_schedule_url`, `audience_label`, `min_age`, `max_age`, `lane_count`, `source`, `region.id`, `region.code`, `pool_type.name` | Decoded but not shown. | None. Keep sending them. |
| 2.17 | Fixed-value fields | `access`, `audience`, `kind` ... are fixed sets | The app decodes them as strings and ignores values it doesn't know, so a new value never breaks the whole catalog. | None. |

Fixture coverage worth knowing: a cancelled slot (Ville-Marie, Wednesday noon), dated closed days (Ville-Marie, the day after the reference day and 10 days after), a pool-wide closure (Ahuntsic), a future holiday period (Ville-Marie), a stale pool (Rosemont, 7 days; Ahuntsic, 9), a paid pool and an access-unknown pool (both hidden), and `children`, `lane_swimming` and `other` slots.

---

## 3. Proposed user-data routes (no backend contract yet)

These follow the catalog's conventions:
- snake_case keys
- ISO 8601 timestamps with an offset
- plain `"YYYY-MM-DD"` dates
- **UUID ids for user rows** and integer ids for catalog rows
- FastAPI errors as `{"detail": "..."}`

Every route needs `Authorization: Bearer <token>`, and each user sees only their own rows.

| Route | Returns | Used by | Fixture |
|---|---|---|---|
| `GET /me/profile` | `ProfileDTO` | Profile, Home's welcome line | `profile.json` |
| `GET /me/swims` | `[SwimSessionDTO]` | My Swims, Log a swim, Home | `swims.json` (125 swims over about 14 months) |
| `PUT /me/swims/{id}` | the stored `SwimSessionDTO` | Log a swim / Edit swim (creates or replaces) | in memory |
| `DELETE /me/swims/{id}` | 204 | Swim detail | in memory |
| `GET /me/planned-swims` | `[ScheduledSwimDTO]` | Home, Log a swim's planned-swim picker | `planned_swims.json` (16, two paired, one cancelled) |
| `GET /me/goal` | `{"goal": WeeklyGoalDTO \| null}` | Goal sheet, Home, Profile | `goal.json` |
| `PUT /me/goal` | `{"goal": WeeklyGoalDTO}` | Goal sheet (replaces any goal) | in memory |
| `GET /me/cflo` | `[{"week_start", "rating"}]` | Home | `cflo.json` (30 weeks) |
| `GET /me/buddies` | `[SwimBuddyDTO]` | Swim Buddies | `buddies.json` |
| `POST /me/buddies` `{"username"}` | 201 `SwimBuddyDTO` (pending_outgoing) | Add a Swim Buddy | in memory |
| `POST /me/buddies/{id}/accept` | `SwimBuddyDTO` (accepted) | Requests | in memory |
| `POST /me/buddies/{id}/decline` / `block` | 204 | Requests | in memory |
| `DELETE /me/buddies/{id}` | 204 | Remove a buddy, cancel a sent request | in memory |

There is **no dashboard route**. Home builds itself from profile, goal, swims, planned swims and C.Flo. It works out this week's goal progress and each swim's time and distance from the logged swims, using the same rules as the rest of the app.

### Shapes

```
ProfileDTO        id (uuid), username, email, display_name | null, timezone (IANA)

SwimSessionDTO    id (uuid), started_at (timestamp), location | null, pool_length_metres (int, 25),
                  notes | null, source ("manual" | "apple_health"), scheduled_swim_id (uuid) | null,
                  items [WorkoutItem]
  location        kind ("pool" | "other"), pool_id (int, for "pool"), pool_name (for "pool"),
                  name (free text for "other", optional)
  WorkoutItem     type "exercise": id, stroke, metres | null, duration_seconds | null,
                                   rest_seconds | null (not inside a set), repeat_count
                  type "set":      id, rounds, items [exercise | rest]
                  type "rest":     id, seconds (only inside a set)
  stroke          front_crawl | backstroke | breaststroke | butterfly | kick | pull | drill | mixed

ScheduledSwimDTO  id (uuid), pool_id (int), pool_name, slot_id (int) | null, starts_at, ends_at,
                  status ("planned" | "cancelled"), swimming_with { id, username, display_name } | null

WeeklyGoalDTO     kind ("swims" | "metres" | "minutes"), target (int, per week)

CFloWeekDTO       week_start (date), rating (int)

SwimBuddyDTO      id (uuid, the connection), username, display_name | null,
                  status ("pending_incoming" | "pending_outgoing" | "accepted" | "blocked"),
                  since (timestamp)
```

### Rules the backend should apply (the app relies on them; the fixtures copy them)

- **Swims.** `PUT` with a new id creates the swim; with an existing id it replaces it. For an `apple_health` swim, refuse any change except the strokes, the pool and the notes (CLAUDE.md 8, item 4). The fixture server doesn't enforce this.
- **Buddy errors**, as `detail` codes that the app turns into its messages:
  - `user_not_found` (404)
  - `cannot_add_yourself` (400)
  - `already_buddies` (409)
  - `request_already_sent` (409)
  - `request_pending_from_them` (409)
  - `daily_limit_reached` (429; the limit is TBD, and the fixtures use 10)
  - `request_no_longer_available` (404, for accept, decline, block or remove on a row that changed)
- Usernames are matched without case. Sending a request to someone you blocked unblocks them.

### Choices worth a second look

- **Profile at `/me/profile`**, not on `GET /me`. `/me` already exists with another shape (`id`, `email`, `is_anonymous`). Merging the two is fine too: tell us and we'll move it.
- **`location.pool_name`** is repeated on swims and planned swims, so the app doesn't have to load the catalog to show a name. The backend can fill it from `pool_id` and ignore it on writes.
- **Ids.** Swim, exercise, set and rest ids are created by the app (UUIDs), so a swim saved offline keeps its id. The backend should accept client ids.
- **Totals.** The app doesn't send a swim's total time or distance; it works them out from the workout. If the backend needs totals (leaderboards, goals on the server), it should compute them with the same rules (CLAUDE.md 7.5, "Rest counts toward time") instead of trusting a client value.
- **Planned swim status.** `status` here is only "planned" or "cancelled" by the user. The computed schedule status (cancelled by the City, no longer on the schedule, pool closed; CLAUDE.md 7.4) isn't modelled yet and would be another field.
- **Not covered yet:** creating or changing planned swims (S5), notifications, calendar connection, account routes. They'll follow the same conventions when those screens are built.
