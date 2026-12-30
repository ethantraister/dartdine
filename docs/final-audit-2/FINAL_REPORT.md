# Dart Dine: final audit 2 (30 Dec 2026, afternoon)

The first audit (docs/final-audit/FINAL_REPORT.md) covered the whole app up to build 20. This one covers what changed
since (stations ranking, desserts as cards, friend bells, the build-20 TestFlight fixes, the five-day strip) and re-runs
every stress, sanitizer, security and review check on the whole app.

## 1. Verdict: SUBMIT AFTER MY STEPS

The new work holds up: three small bugs were found and fixed, nothing blocker or high is open in the code, and the
final suite passes from a clean build with 0 failures (§7). What's left is the same App Store Connect paperwork as in
audit 1 (listing, privacy, age rating, version 1.1, screenshots) and your outside-the-app steps (sign-in email, Dining's
written OK, the site deploy); build 1.1 (21) is on TestFlight for your phone check.

**Why `stations-and-bells` is what ships.** It's `main` (build 20) plus everything you asked for since; nothing else is
unmerged. The audit ran on `final-audit-2` from it.

## 2. What to submit, and how to go back

- **Submit:** build 1.1 (21), from `main` (fast-forwarded to `final-audit-2`), tagged `v1.1-b21`. The app's code last
  changed in `a395b2d` (the build number); the final suite and the archive are of that code.
- **Back to the start of this audit:** `git switch -c back pre-final-audit-2` (`1866b60`); to build 20's code,
  `v1.1-b20`. Every fix is its own commit.

## 3. What you do before submitting, in order

Same as audit 1's §3 (docs/final-audit/FINAL_REPORT.md), with these changes:
- Migration 022 (friend bells) is already live; nothing new to run.
- Screenshots: use `docs/final-audit-2/screenshots/` (desserts and the day strip changed).
- The App Store text in `docs/app-store.md` now mentions stations and bells.
- The build to submit is 1.1 (21) (uploaded at the end of this audit, as you asked).

## 4. What changed, and how it was tested

| Feature | Result | How it was tested | Left |
|---|---|---|---|
| Stations ranking (Me → Stations, setup step) | pass | ran: UI `testRankingAStationMovesItOnDine` (drag, Dine follows, kept after relaunch, reset), `testFullTour` (setup step); unit `testStationOrder` | — |
| Older saved settings after the update | pass | ran: unit `testOlderSavedSettingsStillLoad` (diet kept when the new field is missing) | — |
| Desserts as plain cards | pass | ran: tours; `testUnlabeledDessertSaysSoWhenFiltering` (Not labeled still shows on desserts) | — |
| Friend bells | pass | ran: UI `testAFriendsBellTurnsOffAndOn`; API 8 bell checks; live: signed-out read/insert/delete refused | — |
| Getting out of search | pass | ran: UI `testYouCanAlwaysGetOutOfSearch` | — |
| Five days across the top bar | pass | ran: UI `testTheDaysLineUpWithTheTopBar` | — |
| I'm already here, Set up auto check-in | pass | ran: UI `testCheckingInByHandAndSettingUpAutoCheckIn`, `testSocialTour`; unit `testHowLongACheckInLasts` | denied-location path read only (A2-F3) |
| Everything else | see audit 1 §4 | re-run in the full suite and stress runs below | — |

## 5. Bugs fixed in audit 2

| # | What was wrong | Commit |
|---|---|---|
| A2-F1 | Section ids could collide if Dining named a station "Desserts" or "Salad Bar" | `1d3ad97` |
| A2-F2 | Stations list scanned ~20,000 saved dishes on every redraw | `34aad3d` |
| A2-F3 | Set up auto check-in, location off: first tap seemed to do nothing | `afa91d1` |

## 6. Bugs not fixed

A2-F4 (low, tests only: bell ids by first name). Audit 1's open items still stand (F4 break hours, F21 Dining's
permission, F24 no name/photo filter, and the lows); none of them changed.

## 7. Test results

| Run | Where | Result |
|---|---|---|
| Baseline at `1866b60`, clean build | iPhone 17 Pro Max sim | unit 37/37; UI 43 passed, 1 skipped (push tap), 0 failed |
| API and privacy checks | local copy | 211/211 (8 new for bells) |
| Thread Sanitizer | iPhone 17 Pro sim | 0 reports; unit 37/37 and 4 of 5 UI passed; the 5th (`testRankingAStationMovesItOnDine`) couldn't find "Use Dining's order" below the fold on this smaller screen: a test issue, fixed (`5a78c6e`), then passed there |
| Address Sanitizer | iPhone 17 Pro Max sim | 45/45 (37 unit, 8 UI incl. stations, bells, the build-20 fixes, stress), 0 reports |
| Random walk, seed **31122026**, 30 min (now with stations and bells) | iPhone 17 Pro Max | 609 steps, app running throughout; 48 station or bell actions |
| Random walk, seed **4242**, 30 min | iPhone SE (3rd gen) | 647 steps, app running throughout; 51 station or bell actions |
| Open and close every screen ×100 (now with Me → Stations) | iPhone 17 Pro | 100/100 rounds (800 opens), 0 failures, 71 min |
| Memory | sampled every 15 s | open/close: 392 → 387 → 384 MB average by quarter, peak 405 (flat, no leak); Pro Max walk 404 → 443 MB, peak 458, as it loaded every day's menus (cached data) |
| Lunch rush with bells, local | 4,000 students, 87,004 friendships, 11,949 bells off | 700 check-ins at 5.5–6.3 ms each; who's at Foco 73–74 ms; friends 1.2 ms; search 15–16 ms; one check-in per person |
| Live, signed out | Supabase | `friend_alerts_off`: read, insert, delete all refused |
| **Final suite at `a395b2d`, clean build** | iPhone 17 Pro Max | **unit 37/37; UI 43 passed, 1 skipped (push tap), 0 failed**; warnings: AppIntents note only |
| API and privacy, final | local copy | 211/211 |
| Release archive from `main` (`c464074`) + App Store export | this Mac | succeeded, 0 warnings, 0 errors; 1.1 (21); signed Apple Distribution; push production; coarse location in the manifest; no test-only switches or keys in the binary. **Uploaded to App Store Connect 30 Dec 14:03 PST** (Ethan's word), tag `v1.1-b21` |


## 8. What I couldn't test

Audit 1 §8 still applies. New: denying location then tapping Set up auto check-in (the simulator can't deny without
a reset; read only).

## 9. 15 minutes on a real iPhone

Audit 1 §9, plus, first: Me → Stations, drag one to the top, check Dine; Friends, turn a friend's bell off and have
them post "heading over" (no notification for you; on again, it comes); Dine, search, scroll, clear, Cancel.
