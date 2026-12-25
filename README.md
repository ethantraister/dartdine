# Dart Dine

**An iPhone app for Dartmouth students: see which friends are at Foco ('53 Commons), say you're heading over, and
check what's on the menu.** Native SwiftUI on a Supabase (PostgreSQL) backend, built and shipped through TestFlight by
one person in fall 2026. Version 1.1, iOS 26 and later.

<p>
<img src="docs/screenshots/1-foco.jpg" width="230" alt="Foco: friends at Foco as pins in one room, and who's heading over">
<img src="docs/screenshots/2-menu.jpg" width="230" alt="Menu: the week's days, meals, desserts and each station's dishes">
<img src="docs/screenshots/3-dish.jpg" width="230" alt="A dish: nutrition, allergens and an alert when it's served">
</p>

<sub>Screenshots use the made-up demo students from <code>backend/local/demo.sql</code>.</sub>

**Engineering highlights**

- **Privacy lives in the database, not the app.** Row-level-security policies decide who can see a check-in or a
  profile (friends, or close friends; blocks both ways). 19 migrations, all in `backend/migrations/`.
- **Tested against the real schema:** 200 API and privacy checks run against a local Postgres + PostgREST stand-in,
  plus unit tests of the app's logic and UI tests of every flow (accessibility audit, dark mode, the largest text
  size, the smallest iPhone, notification taps, a stress run).
- **Push notifications** through APNs from a Supabase Edge Function, fed by a notification queue only the server can
  read.
- **Automatic check-in** by geofence during dining hours (opt-in), with the location never leaving the phone.
- **The live menu** from Dartmouth Dining's Nutrislice feed, fetched ahead of time and kept for 12 hours, so it's
  ready when you open it.
- No third-party packages.

## What it does

**Foco** (the first tab when you're signed in). The meal that's on and until when, and Foco as one room: friends
inside are pins under "Here now", and friends heading over wait at the door under "On their way". Tap a friend for a
small bubble (when they got there and where they're sitting, or when they'll arrive) and "I'm coming"; tap their name
in it for their page. "I'm heading over" posts when you'll arrive (15 min, 30 min, 1 hour, or a time you pick) and
which side you'll sit on. Checking in is automatic if you turn it on; otherwise "I'm already here" is in the same
screen as heading over.

**Menu.** The next seven days, Breakfast · Lunch · Dinner · Late Night, desserts first, then each station's dishes in
a row you slide, ending in See all. Search the week, filter by diet (dishes Dining didn't label say "Not labeled"),
and follow foods to get an alert when they're on. Works without an account.

**Me.** Your photo (the camera on it changes it), friends, diet, notifications, and Settings: automatic check-in,
blocked people, the privacy policy, Contact us, sign out, delete account. Report or block someone from the ⋯ on
their page.

Signing in uses your NetID: the app emails a 6-digit code to NetID@dartmouth.edu (no password). Losing signal never
signs you out. Foco is open 7:30 AM–8:30 PM and 9:30 PM–1:30 AM; heading over turns away times when it's closed.

## Where things are

| Folder | What's in it |
|---|---|
| `FoCo/` | The app (the folder keeps the app's first name). `Theme.swift` is the design system: every color, font, spacing and button. `MenuView.swift`, `Stores.swift` (the menu, saved menus, diet preferences) and `NutrisliceAPI.swift` are the menu; `Models.swift` has meals, hours and dishes. |
| `FoCo/Social/` | Everything with friends. `TogetherView.swift` is the Foco tab, `TogetherSheets.swift` its sheets, `SocialStore.swift` the state, `SupabaseClient.swift` the server calls, `PresenceMonitor.swift` automatic check-in, `MeView.swift` the Me tab, `PersonProfile.swift` a person's page. |
| `FoCoTests/` | Unit tests: meal times and hours, the menu's rules, the Foco tab's wording. |
| `FoCoUITests/` | UI tests of every flow, run against the local test server. |
| `backend/` | `schema.sql` (the whole database), `storage.sql`, `migrations/`, and `local/`: the test server, its demo data, and the API tests. |
| `supabase/functions/` | Edge Functions: `push` (notifications) and `daily-requests` (switched off). |
| `site/` | dartdine.com: the landing page, privacy policy and support page. |
| `docs/` | `app-store.md` (what to paste into App Store Connect), `backend.md` (Supabase setup, notifications, migrations), `strategy.md` (why the app does two things), `release-1.1/` (the release report, audit and decisions), `audits/` (earlier audits). |

## Run it on your Mac

```sh
~/FoCoSocial-devtools/venv/bin/python ~/FoCoSocial/backend/local/dev_server.py
```

Then open `FoCo.xcodeproj` in Xcode and add `-useLocalServer YES` under Product → Scheme → Edit Scheme → Run →
Arguments (without it, a debug build talks to the live project). Pick an iPhone simulator and press ▶. Sign in with
any `name@dartmouth.edu`; the code is **123456**. Ctrl-C stops the server.

- The test server runs real Postgres and PostgREST, the same software Supabase uses, against `backend/schema.sql`.
  Only sign-in emails and photo storage are imitated.
- It seeds **made-up** students; five befriend you when you sign up, two are at Foco and one is heading over. The
  app shows a note saying the data is fake.
- `--reset` wipes the database. `--lan` lets a real iPhone on the same Wi-Fi connect (put
  `http://<your-Mac's-IP>:54321` in `FOCO_DEMO_SERVER`); only on a network you trust.

## Tests

```sh
# API and privacy rules (200 checks), while the test server is up
~/FoCoSocial-devtools/venv/bin/python backend/local/test_api.py <server log file>

# Unit and UI tests (the scheme runs both; UI tests need the test server)
xcodebuild test -project FoCo.xcodeproj -scheme FoCo -destination "platform=iOS Simulator,name=iPhone 17 Pro Max"
```

Some UI tests run only on request: `TEST_RUNNER_DESIGN_TOUR=1` takes screenshots of every screen (add
`TEST_RUNNER_SAMPLE_MENU=1` for a sample week, `TEST_RUNNER_APPSTORE=1` for App Store shots), and
`TEST_RUNNER_NOTIFICATION_TAP=1` waits for a push sent with `xcrun simctl push` titled "Tap test". Automatic
check-in's test runs only during a meal.

The test server has test-only switches: `POST /dev/offline?seconds=N` drops every connection, `/dev/ratelimit` turns
token refreshes away with a 429, `/dev/storagefail` makes photo storage fail, and NetIDs starting with `shortlived.`
get tokens that expire before every request. Debug builds have launch switches for the menu: `-sampleMenu`,
`-menuOffline`, `-menuRefreshFails`, `-menuSavedHoursAgo N`.

## Releasing

Version 1.1 is on `main`; each uploaded build is tagged (`v1.1-b17` is build 17). The steps before submitting, the
test results and the known issues are in `docs/release-1.1/report.md`; the App Store text and review notes are in
`docs/app-store.md`. Setting up or changing the server: `docs/backend.md`.
