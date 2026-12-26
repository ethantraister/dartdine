# Dart Dine release audit

Branch `release-audit` (from `redesign` 73a71bf), Dec 25 2026. Tested on the iPhone 17 simulator (iOS 26.5) against the
local test server (real Postgres + PostgREST, same schema as production) and Dartmouth's live menu feed. "Tested"
means a UI test or a run in the simulator went through it; "code" means I only read the code.

Severity: **blocker** (crash, data loss, security hole, wrong dining or allergen info shown as fact) · **high** · **medium** · **low**.

## Findings

| # | Area | Finding | Severity | Status |
|---|---|---|---|---|
| A1 | Menu, allergens | With an allergen filter on, a dessert Dining didn't label shows with no "Not labeled" note, so it looks like it passed the filter. Dish cards and rows have the note; dessert tiles don't. VoiceOver doesn't hear the note on any card. | high | **fixed** 93fc653 |
| A2 | Menu, dining data | Between midnight and 1:30 AM the Menu opens on the next night's Late Night instead of the one being served (Dining files Late Night under the evening it starts; checked in the live feed). | high | **fixed** 4109b42 |
| A3 | App Review | The camera permission text says "…or a photo for a group you run." Groups are gone. | medium | **fixed** c7bc4de |
| A4 | Privacy, account deletion | Deleting the account goes ahead even if removing the photos failed, so the photos can stay in the public bucket; the privacy policy says they're removed. (November audit L5, still open.) | medium | **fixed** 8641c67 |
| A5 | Dining data | Hours are the regular term's (7:30 AM–8:30 PM, Late Night 9:30 PM–1:30 AM). During breaks and interims Dining runs shorter hours, and the app can't know; Foco may say "Dinner · until 8:30 PM" when it isn't open. | medium | known issue |
| A6 | Report, Contact us | Both are email links. They need a mail app set up; with none, iOS shows its own prompt. | low | known issue |
| A7 | Code | 13 Swift concurrency warnings in the pre-iOS 26 tab bar's lens effect. | low | **fixed** 0aa7bf0 |
| A8 | App Store text | `docs/app-store.md` (listing text, review notes) and dartdine.com's privacy and help pages still describe meal plans and groups, and the old name. | medium | **drafted** 2dce77d; Ethan deploys the site |
| A9 | Supabase settings | Leaked-password protection is off (only the review account uses a password); `pg_net` sits in `public` (cosmetic). From the live security advisor. | low | Ethan's list |
| A10 | Database | Retired tables (posts, messages, …) still accept writes from signed-in users; `push_queue` keeps sent notifications forever (November audit L1, L3). | low | known issue |
| A11 | Menu, dining data | When the menu couldn't be refreshed but a copy was saved on the phone, that copy showed with nothing saying it might be out of date (Dining's feed was down on Dec 24). | medium | **fixed** e985e75 |
| A12 | App Review | The "Always" location prompt ends "…even when it's closed", which reads as Foco being closed. Clearer: "…even when the app is closed." Text only; left for Ethan so the final test run is on the final code. | low | Ethan's list |
| A13 | Sign-in | Sign-in codes come from a new domain (dartdine.com, through Resend), and Dartmouth's Outlook has been filtering them (Dec 22). If codes land in Junk or nowhere, students can't use the social side. Not testable here: it needs a real Dartmouth inbox. | high | Ethan's list |
| A14 | App Review 1.2 | Apple asks apps with user content for a way to filter objectionable content before it's posted, plus report, block and a contact. Dart Dine has report, block, the community-rules agreement and a support address, but no filter on names or photos. Names and photos of verified students are the only user content, so it may pass; it's a product decision. | medium | Ethan's decision |
| A15 | Server | Supabase's free plan has no backups and pauses a project after a week without use. Not checked here (needs the dashboard). | high | Ethan's list |

## Checked and clean

- **Crashes:** every force unwrap and `!` is on a fixed string or a key set the line before. No `try!`, no `fatalError`.
- **Test-only switches** (`-useLocalServer`, `-resetForUITests`, `-menuOffline`, `-menuRefreshFails`, `-sampleMenu`, `-appStoreShots`) are inside `#if DEBUG`. Release builds always use the live project.
- **Row-level security** is on for all 22 tables in the code, and the live project's security advisor agrees. The four tables with no policies (`devices`, `push_auth`, `push_queue`, `stats_hidden`) are server-only, which is what no policy means.
- **Security definer functions** a signed-in user can call (`delete_my_account`, `register_device`, `unregister_device`, `transfer_group`) only act on the caller's own rows; `transfer_group` refuses anyone but the owner.
- **Secrets:** only the two anon keys are in the repo (public by design; the rules protect the data). The review account's password isn't in any commit. No service keys, Resend key or APNs key.
- **Logs:** the app and the Edge Functions log nothing.
- **API and privacy rules:** 200 of 200 checks pass (`backend/local/test_api.py`).

## Every screen and flow

"Unit", "UI" and "API" name the test that went through it on the final code (results in `docs/release-1.1/report.md`). "Code"
means I only read the code. Everything ran against the local test server, never the live project; the menu tests
use Dining's live feed unless they say "sample menu".

| Area | Feature | Expected | Actual | Tested by | Status |
|---|---|---|---|---|---|
| Menu | Opens on the right meal and day | What's being served now, or next; Late Night after midnight is the evening before's | As expected after A2 | Unit `MealTimesTests` (every boundary, another time zone); UI `TourTests.testFullTour` | pass |
| Menu | Days and meals | A week of days, four meals, today first | As expected | UI `testFullTour`, `FeedbackTests.testPagesNeverShowABigTitle` | pass |
| Menu | Stations and See all | Cards slide sideways; the last card opens the station's full list | As expected | UI `testFullTour` (Salad Bar list) | pass |
| Menu | Desserts | Own row with its colors; "Not labeled" on unlabeled ones while filtering | As expected after A1 | UI `ReleaseAuditTests` (sample menu), `testFullTour` | pass |
| Menu | Dish detail | Calories, protein, allergens and diets, Dining's labels note | As expected | UI `testFullTour` | pass |
| Menu | Diet filters | Hide what you avoid, mark unlabeled dishes "Not labeled", one tap shows all | As expected after A1 | Unit `MenuLogicTests.testTheDietFilter`; UI `testDietLineUnderTheMealPicker`, `ReleaseAuditTests` | pass |
| Menu | Search this week | Whole words, plurals, across the week | As expected | Unit `testSearchAndAlertMatches`; UI `testFullTour` | pass |
| Menu | Food alerts | Follow a food (bell or press and hold); breakfast alerts at 8 PM the night before, lunch at 9 AM, dinner at 3 PM, Late Night at 7 PM; a note if notifications are off | As expected | Unit `testFoodAlertTimes` (breakfast and dinner times; lunch and Late Night: code); UI `testFullTour`. The "notifications are off" note: code | pass |
| Menu | Menu can't load | "Can't load the menu" with a full-size Try again | As expected | UI `testTryAgainButtonIsFullSize` (offline switch) | pass |
| Menu | Saved copy | When refreshing fails, the saved menu shows with a note saying so | As expected after A11 | UI `ReleaseAuditTests.testSavedMenuSaysItCouldntBeUpdated` | pass |
| Menu | Nothing posted | "No late night posted… Try another meal or day." | Read in the code; Jan 4's Late Night is empty in the live feed today | Code | pass (code) |
| Menu | Hours | Closed 8:30–9:30 PM and 1:30–7:30 AM; next opening named | Regular-term hours only (A5) | Unit `testWhatsBeingServed`, `testWhatOpensNextWhileClosed` | pass; A5 known |
| Start | Onboarding | Welcome, diet, favorite foods, Start eating | As expected | UI `testFullTour`, `NotificationTapTests` | pass |
| Account | Sign in | NetID, emailed 6-digit code, signs in on the sixth digit; Dartmouth addresses only | As expected (the test server stands in for email) | UI `SocialTourTests.testSocialTour`; API (non-Dartmouth rejected) | pass; real email is A13 |
| Account | Review account | NetID `focoreview` asks for a password instead of a code | As expected | UI `testReleaseFlows`; API (wrong password refused) | pass |
| Account | Profile setup | Name, class year, optional photo, community rules | As expected | UI `testSocialTour` | pass |
| Account | Staying signed in | Offline, a busy sign-in server (429) and closing the app never sign you out; signing out sticks | As expected | UI `testStaysSignedInOffline`, `testRateLimitKeepsYouSignedIn`, `testSignOutSticks` | pass |
| Account | Delete account | Photos removed, then the account; stops and says so if photos can't be removed | As expected after A4 | UI `testReleaseFlows`, `testDeleteAccountKeepsGoingOnlyOncePhotosAreGone` | pass |
| Foco | Who's there | One room: friends inside as pins, whoever's heading over at the door | As expected | UI `testSocialTour`, `testSocialAccessibilityAndQuietMenu` | pass |
| Foco | Heading over | Pick a time in 5-minute steps; friends get told; the time reads right in any time zone | As expected | UI `testSocialTour`, `testGoingSoonTimeMatchesThePicker`, `testTimesStepByFiveMinutes`; Unit `FocoTextTests`; API (quiet and repeat rules) | pass |
| Foco | Join a friend | "Me too" on a friend heading over tells them you're joining | As expected | UI `testSocialTour`; API | pass |
| Foco | I'm already here | Check in by hand during meals, say your side, leave; a popup when Foco is closed | As expected | UI `testSocialTour` | pass |
| Foco | Automatic check-in | Walk in during a meal, get checked in; walk out, get checked out; a note if location is off | Skipped tonight (it only runs in meal hours); passed Dec 24 15:35, and the code hasn't changed since build 8 | UI `testAutoCheckIn` (Dec 24). The location-off note: code | pass (Dec 24) |
| Foco | Notifications | Heading over, getting to Foco, someone joining; tapping one opens the app | As expected | API (what's queued and for whom); UI `NotificationTapTests` (pushes sent with simctl) | pass |
| Friends | Find and add | Search by name (not NetID), request, accept or decline | As expected | UI `testSocialTour`; API | pass |
| Friends | Close friends | Mark on their page; the list says so; only you see it | As expected | UI `testSocialTour`; API | pass |
| Friends | Remove a friend | In the ⋯ on their page | As expected | UI `testSocialTour`, `testRowSwipeActionsStillWork` | pass |
| Safety | Report and block | ⋯ on a person's page; blocking hides check-ins both ways and stops search and requests; unblock in Settings | As expected | UI `testReleaseFlows`; API | pass |
| Me | Edit profile and photo | Change name, class year, photo (library; camera if the phone has one), crop; your photo shows at once | As expected | UI `testSocialTour`, `testYourPhotoShowsAtOnce`; API (own folder only) | pass |
| Me | Notification settings | Friends heading over and getting to Foco: everyone, close friends or off; someone joins me | As expected | UI `testSocialTour` | pass |
| Me | Settings | Automatic check-in, blocked people, privacy policy link, Contact us, sign out, delete, version | As expected | UI `testReleaseFlows`. The links: code (A6) | pass |
| Me | Plans and groups gone | Nothing about plans or groups, even when the server has invites; their notifications switched off once per account | As expected | UI `testSocialTour` (the test server gives every new account a plan and a group invite); the switch-off: checked in the local database after the final suite (all 14 accounts the app made have both off) | pass |
| App | Tabs | Swipe between tabs, slide along the bar, tap the current tab to go back, swipe back from a pushed screen | As expected | UI `PagerTests` (6 tests) | pass |
| App | Fast use | Fast swipes and taps don't crash or strand a screen | As expected | UI `StressTests` | pass |
| App | Accessibility | Dark mode, the largest text size, Apple's accessibility audit, VoiceOver labels | As expected | UI `TourTests` (dark, large text, audit), `testSocialAccessibilityAndQuietMenu`, `testSocialDarkMode` | pass |
| App | Screen sizes | iPhone SE (smallest) to Pro Max: nothing cut off or overlapping | As expected | UI on iPhone SE (14 tests and the screenshot tour) and Pro Max (8 and the tour, light and dark) | pass |

## After the audit: Ethan's design changes (Dec 25), re-audited

Changes since `0aa7bf0`, made at Ethan's request and audited again: the Foco page as pins and bubbles, the chunky
heading-over button, the menu fetched ahead of time, the camera on your photo, icon-only tabs, and the wording he
asked for. Found and fixed while re-auditing:

| # | Area | Finding | Severity | Status |
|---|---|---|---|---|
| B1 | Menu | Fetching ahead of time saved the 2 MB menus file on the main thread after each of nine weeks, so the app could stutter right after opening. | medium | **fixed** e36f8f9 |
| B2 | Menu | Reusing a week for 12 hours meant a day Dining posted later (Late Night is often posted last) could stay "not posted" for up to 12 hours. | medium | **fixed** 38d5a7c (an empty day on screen is checked again after 30 minutes) |
| B3 | Menu | Fetching both weeks ahead of time is about 13 MB, up to twice a day, on cellular too. | medium | **fixed** 38d5a7c (only this week on cellular, a hotspot or Low Data Mode) |
| B4 | Tests | The camera badge was labeled "Add photo" to VoiceOver, the same as the button in Edit profile, so the photo test found two. | low | **fixed** (now "Change your photo") |
| B5 | Tests | Saved menus outlive a test now, so a later test saw an earlier test's menu. | low | **fixed** (debug builds: the tests' reset clears saved menus) |
| B6 | Foco | "I'm coming" on a friend at 8:25 PM posts that you'll arrive at 8:35, after Foco closes. The heading-over sheet checks for this; joining doesn't (it didn't before either). | low | known issue |
| B7 | iOS 18 | The app supported iOS 18, but no iOS 18 simulator can be downloaded with this Xcode (27.2: Apple offers none of 18.0–18.6), so the pre-iOS 26 tab bar had not run in any test. | medium | **fixed**: the app requires iOS 26 (Ethan's call) |
| B8 | Accessibility | Apple's accessibility audit flags one piece of text on the Foco page with a bubble open that it can't match to VoiceOver, most likely the first name under each pin (VoiceOver reads it as part of the pin's label). | low | known issue |
| B9 | Foco | At the largest text size a long name in the bubble was cut off ("Sam O…."). | low | **fixed** eac1c87 (two lines), with "Here now" and "On their way" read as headings |
| B10 | Foco | Opening a friend's photo from their page (reached through the bubble) logs a SwiftUI warning, "Invalid frame dimension (negative or non-finite)", in the screenshot tours; none in the morning's baseline. Both screens look right. | low | known issue |
| B11 | iPhone Duo | On the iPhone Duo simulator (iOS 27.2 for "iPhone19,4", a wide, short screen with the status bar down the right side) the app runs and Foco, the bubble and the menu lay out fine, but on a pushed screen (a dish) the back button sits faded in the top-right corner, in the status bar's column, and the UI test can't find a navigation bar. Not yet known whether every app looks like that on the Duo. Swiping back still works. | medium | open: check on a real Duo, or Apple's apps on it |
| B12 | Tests | On iOS 27 at the largest text size, the test's tap to close the bubble landed in the status bar, so the bubble stayed open over the tabs. | low | **fixed** d32526d (the test taps the popover's own dismiss area) |

Checked and clean: tapping a friend opens their bubble and tapping their name opens their page; your own pin opens
your page; the bubble's I'm coming fits at the largest text size; pins, chips and the badge have VoiceOver labels,
and the tabs keep their names; the saved menus and their fetch times live in one file; a fresh install fetches and
saves all nine weeks (checked in the simulator's files); the location text no longer says "even when it's closed"
(A12 fixed, 2bafeae).

## Further checks (Dec 25, night)

- **iOS 27.2** (iPhone 17), full suite from a clean build: 21 / 21 unit tests; UI tests 30 passed, 2 skipped
  (notification tap; automatic check-in, after dinner), 1 failed in the test itself (B12), which passes after the fix
  on iOS 27.2 and 26.5.
- **iPhone 18 Pro Max** (iOS 27.2): the screenshot tour passes. **iPhone Duo**: see B11.
- **Xcode's static analyzer**: no issues.
- **Memory**: `leaks` finds 0 leaks in a fresh launch (33 MB) and in the demo app after 4 hours 13 minutes of use
  (52 MB, peak 52.5 MB).
