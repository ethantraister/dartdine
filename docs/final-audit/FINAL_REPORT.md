# Dart Dine: final audit before submitting (30 Dec 2026)

## 1. Verdict: SUBMIT AFTER MY STEPS

The app itself is ready: one high issue was found (peanut labels dropped) and fixed, nothing blocker or high is left in
the code, and the final suite passes from a clean build (§7). It can't be submitted yet because App Store Connect is
still empty (no build 20, no listing, privacy, age rating or screenshots), and two things outside the app need you:
the privacy policy deploy and, for real students (not for review), sign-in codes that reach Dartmouth inboxes.

**Why `build-20` is what ships.** It's `main` (build 19, on TestFlight) plus the two changes you asked for after it
(the bigger fork-and-knife icon, no swipe for alerts). Every other branch (`overnight-polish`, `widget`, `build-19`)
is already merged into it; no finished work is left unmerged. The audit ran on a new branch, `final-audit`, from it.

## 2. What to submit, and how to go back

- **Submit:** the tip of branch `final-audit` (build 1.1 (20)). The app's code last changed in `6e75e1d` (the build
  number); everything after it is tests and docs. The final suite ran on `8c6abe4` and the archive was built from
  `4048d0e`, both with that same app code. Nothing is pushed, merged, or uploaded.
- **Start of the audit:** tag `pre-final-audit` = `4ca0d9b` (local). To go back: `git switch -c back pre-final-audit`.
  Every fix is its own commit, so any one can be undone with `git revert <commit>`.

## 3. What you do before submitting, in order

1. **Merge and push** (I didn't): `cd ~/FoCoSocial && git switch main && git merge --ff-only final-audit && git push origin main`.
2. **Sign-in codes (for students; review uses a password).** Finish the Google Workspace move: the codes@ send-as in
   Gmail, 2-Step Verification on ethan@dartdine.com, an app password into Supabase → Authentication → SMTP
   (smtp.gmail.com, 465, ethan@dartdine.com, sender codes@dartdine.com, name Dart Dine). Then sign in on your phone
   with your NetID: the code should reach your Dartmouth inbox, not Junk, within a minute. In Supabase →
   Authentication → Rate Limits, raise "emails sent per hour" (custom SMTP defaults low) to what sign-up day needs.
3. **Deploy the site** (the privacy policy no longer mentions close friends, sides, or Resend):
   `cd ~/FoCoSocial && npx wrangler@4.161.0 pages deploy site --project-name dartdine --branch main`. If codes still go
   through Resend when you submit, change that one line in `site/privacy.html` back first.
4. **Upload build 1.1 (20)**: tell me to, or Xcode → Product → Archive → Distribute → App Store Connect → Upload. A
   Release archive of this commit was built and exported locally tonight (not uploaded, §7).
5. **App Store Connect** (every value is in `docs/app-store.md`):
   1. App Store tab → the version: change **1.0 to 1.1** (builds are 1.1; a build only attaches to its own version).
   2. Paste promotional text, description, keywords, support URL, marketing URL, copyright.
   3. Screenshots (6.9-inch): `docs/final-audit/screenshots/`, in order.
   4. Build: pick 1.1 (20) once it's processed.
   5. App Review Information: sign-in `focoreview` and its password; your name, phone, email; paste the notes. Keep
      the last sentence (Dining's permission) only if you have it in writing.
   6. App Information: subtitle, category Food & Drink (+ Social Networking), content rights, **age rating**
      questionnaire (answers in the doc).
   7. App Privacy: privacy policy URL https://dartdine.com/privacy, then the data types in the doc, **including Coarse
      Location** (now in the privacy manifest too).
   8. Pricing and Availability: United States only (or provide EU trader status).
   9. Add for Review → Submit.
6. **While it's in review**, check in at Foco or post "heading over" from your account now and then, so the review
   account's friend shows up.
7. Optional, any time: run `backend/migrations/021_trigger_not_an_endpoint.sql` in the Supabase SQL editor (cosmetic).

## 4. Every feature

Ran = I ran it (test or by hand on a simulator); read = from the code only; couldn't = needs a phone, a person, or Apple.

| Feature | Result | How it was tested | Left |
|---|---|---|---|
| Menu: days, meals, stations, desserts, See all, a dish's page | pass | ran: UI `TourTests.testFullTour` on Dining's live feed (Dec 30); iPad window by hand | none |
| Allergens and diet filter, "Not labeled" | **fixed** (F1, peanuts) | ran: unit `testEveryAllergenDiningLabelsIsKnown`, `testTheDietFilter`; UI `ReleaseAuditTests`; Dining's feed (930 dishes) against the app's labels | tree nuts unlabeled by Dining (the app says so) |
| Meal times, closed, after midnight, another time zone, New Year, leap day, clock changes | pass | ran: unit `MealTimesTests` (7, one new) | break/interim hours (F4) |
| Saved menus, offline, refresh fails | pass | ran: UI `FeedbackTests`, `testSavedMenuSaysItCouldntBeUpdated`; unit reuse tests | none |
| Search (emoji, right-to-left, quotes, wildcards, 270-character text) | pass | ran: random walk typed each into menu and friend search | none |
| Food alerts: follow, unfollow, Coming up, alert times | pass | ran: UI `testAFoodYouFollowIsCalledOut`, `testHoldingACardOffersItsAlert`; unit `testFoodAlertTimes` | real delivery needs a phone (§8); F6 |
| No swipe for alerts (TestFlight feedback) | pass | ran: UI `PagerTests.testSidewaysSwipesOnTheMenu` | none |
| Onboarding | pass | ran: UI `testFullTour` | none |
| Sign in (code), review account (password), sign out, offline, 429, expired tokens | pass | ran: UI `SocialTourTests` (sign-out sticks, offline, rate limit); API tests | real Dartmouth inbox (F20, §8) |
| Profile: name, class year, photo (library, camera, crop, remove); long names | **fixed** (F5) | ran: UI `testSocialTour`; unit `testServerErrorsInWords` | camera needs a phone |
| Foco page: who's here, on their way, bubble, I'm coming | pass | ran: UI `testSocialTour`, `testBubbleAtLargeTextAndThePhotoBadge` | none |
| Heading over (open and closed hours), I'm already here, Not going | pass | ran: UI `testReleaseFlows`, unit heading-over tests | none |
| Automatic check-in | pass in code | read; UI `testAutoCheckIn` runs only during a meal (skipped tonight) | walk in on a phone (§9) |
| Friends: search, add, accept, decline, cancel, remove | pass | ran: UI `testSocialTour`; API tests | none |
| Report and block, blocked people, unblock | pass | ran: UI `testReleaseFlows`; API tests (blocks hide both ways) | Report is an email (F7) |
| Notifications: settings, friend pushes, backing out | pass | ran: API tests (queue contents); unit | delivery and tap need a phone (§8) |
| Delete account (photos first) | pass | ran: UI `testDeleteAccountKeepsGoingOnlyOncePhotosAreGone`; API tests | none |
| Widget (2x2, 2x4) | pass | ran: unit `FocoWidgetTests` (renders, prunes, clears on sign-out) | on a Home Screen (§9) |
| Me, Settings, privacy policy and Contact us links | pass | ran: UI tours; pages load (200) | none |
| Tabs, swipes, top bar, back gesture, tapping a tab twice | pass | ran: UI `PagerTests` (6), `StressTests`, random walk | none |
| Dark mode, largest text, VoiceOver audit, Increase Contrast | pass | ran: UI `testDarkMode`, `testLargeText`, `testAccessibilityAudit`, social versions; Increase Contrast by hand | Reduce Motion and Reduce Transparency read only |
| Smallest and largest iPhones, iPad | pass | ran: SE and Pro Max simulators; iPad Pro 13 (iPhone window) | none |


## 5. Bugs fixed

One commit each, on `final-audit`. Full list with file and line: `docs/final-audit/AUDIT.md`.

| # | What was wrong | Cause | Commit | Proof |
|---|---|---|---|---|
| F1 (high) | Peanut dishes said "Contains sesame, soy", couldn't be hidden, and every note said Dining doesn't label peanuts | `Allergen` had no `peanuts`, though Dining's feed labels them (5 of 5 real peanut dishes in 4 weeks) | `3c95c2c` | unit `testEveryAllergenDiningLabelsIsKnown` (fails to build before: no `.peanuts`) |
| F5 (low) | A name over 40 characters showed Postgres's raw error | the server's message wasn't put in words | `8186c6a` | unit `testServerErrorsInWords` |
| F8 (low) | The session token could, in principle, be saved in UserDefaults on a device | the unsigned-simulator fallback wasn't limited to the simulator | `b22918e` | UI tests still sign in on the simulator; on a phone the branch can't run |
| F10 (low) | Comments about removed features | left over | `ea8c8aa` | comments only |
| F12 (low) | Privacy manifest left out coarse location (a check-in says you're at Foco) | not declared | `3e45610` | `plutil -lint` passes |
| F2 (medium) | dartdine.com/privacy described close friends, sides, Resend | out of date | `088844d` | file only; you deploy (§3.3) |
| F18 (low) | Opening a photo full screen logged "Invalid frame dimension (negative)" | the size was `width - 48` before layout | `1f996fc` | the warning appears 2 times in the baseline log, 0 after |
| F9 (info) | The trigger from migration 020 is listed by Supabase's advisor as callable | made after the live project's blanket revoke | `b1c9257` (file, optional) | live API answers "not found" for it (PGRST202); revoke applied on the local copy |
| build | Build number 19 was already uploaded | | `6e75e1d` | build 20 in all four places |


## 6. Bugs not fixed

| # | Severity | What a user sees | Why it's left |
|---|---|---|---|
| F19 | blocker for submitting | App Store Connect is empty | yours to fill in (§3.5); every field drafted |
| F20 | high for launch, not for review | Students may not get the sign-in code (Dartmouth drops Resend mail; Google Workspace setup unfinished); email rate limit | outside the app; your steps (§3.2) |
| F3 | medium | The App Store version is 1.0, builds are 1.1 | App Store Connect (§3.5.1) |
| F4 | medium | During breaks and interims the status line uses term hours ("Dinner · until 8:30 PM") | needs an hours source: a feature, not tonight |
| F21 | **high (review and legal)** | Apple can ask for proof the app may use Dining's menu (5.2.2: "specifically permitted… authorization must be provided upon request"), and Nutrislice's general terms bar using its APIs outside the permitted scope | yours: get Dartmouth Dining's OK in writing (they're Nutrislice's client) before submitting, or be ready to; description says not affiliated with Dartmouth |
| F24 | medium (review) | Guideline 1.2 asks for filtering of user content; names and photos aren't filtered automatically | a feature; review notes explain the safeguards |
| F6 | low | Unfollowing a food while an earlier refresh is loading can leave that alert until the app next opens | rare, self-heals; concurrency change not worth it tonight |
| F7 | low | Report opens an email; with no Mail account it can't send | a server-side report is a feature |
| F13 | low | Friend search offline says "No one by that name has joined yet." | small, cosmetic |
| F14 | low | Alcohol is still a filter (TestFlight feedback asked to drop it) | Dining labels 268 dishes with alcohol (wine, extracts); your call |
| F15 | low | Class years stop at 2030 | matters next fall |
| F16 | low | `%` and `_` match anything in friend search | names are visible to signed-in students anyway |
| F17 | low | Leaked-password protection off | only the review account has a password; optional setting |
| F22 | low | A malformed dish in Dining's feed would blank that meal's week | none in 4 weeks; fails closed |
| F23 | low (later) | Who's-at-Foco gets slower as campus check-ins grow (75 ms at 700) | fine at launch numbers |
| F11 | low | A Debug-only usage string ships in Release (never shown) | harmless |
| F25 | low | EU trader status / China notices | availability setting (§3.5.8) |


## 7. Test results

| Run | Where | Result |
|---|---|---|
| Baseline, clean build, at `pre-final-audit` | iPhone 17 Pro Max sim, iOS 26.5 | unit 31/31; UI 34 passed, 2 skipped (opt-in), 0 failed; warnings: "Invalid frame dimension" (F18) |
| API and privacy checks | local Postgres + PostgREST | 203/203 |
| Final suite #1, clean build, at `4048d0e` | iPhone 17 Pro Max sim, while two walks and open/close ran on other simulators | unit 34/34; UI 36 passed, 2 skipped, 1 failed: `PagerTests.testSwipeBetweenTabs` (a swipe-back didn't register under load). PagerTests then passed 12/12 in two reruns; no navigation code changed tonight (only comments) |
| **Final suite #2, clean build, at `8c6abe4`** | iPhone 17 Pro Max sim, nothing else running | **unit 34/34; UI 37 passed, 2 skipped (opt-in), 0 failed**; no warnings but Xcode's AppIntents note; "Invalid frame dimension" gone |
| API and privacy checks, final | local copy | 203/203 |
| Release archive + App Store export (not uploaded) | this Mac | succeeded, 0 warnings, 0 errors; 1.1 (20); signed Apple Distribution; push production; no test-only switches in the binary; no keys but the public anon keys |
| Thread Sanitizer | iPhone 17 Pro sim | 37/37 (34 unit, 3 UI), 0 reports |
| Address Sanitizer | iPhone 17 Pro sim | 38/38 (34 unit, 4 UI incl. the stress test), 0 reports |
| Random walk, seed **20261230**, 30 min | iPhone 17 Pro Max | 664 steps, app running throughout (25 steps skipped: their starting point wasn't on screen) |
| Random walk, seed **777** | iPhone SE (3rd gen) | 164 steps, then stopped on a test artifact (a tap during iOS's open animation; regression test `MeAfterAwayTests` added) |
| Random walk, seed **777**, 30 min | iPhone 17 Pro | 669 steps in 30.4 min, app running throughout (31 skipped). The first try stopped at step 336 on a test artifact (a card slid under the bar before the tap); the walk now checks first |
| Open and close every screen ×100 (a dish, Food alerts, search, My diet, Notifications, Settings, Friends) | iPhone SE | 100/100 rounds (700 opens), 0 failures, 61 min |
| Memory | sampled from the Mac every 15 s | open/close (1 hour, 239 samples): 357 MB average in the first quarter, 336 in the middle, 294 in the last, peak 378: it levels off and falls, no leak. 30-min walk: 315 → 356 MB average, peak 425, as it loaded every day's and meal's menu (cached data) |
| Lunch rush, local copy | 4,000 students, 86,389 friendships, 48,281 old notifications | 700 check-ins at once at 11 ms each with notifications; who's at Foco 75 ms; friends 2 ms; search 16 ms; one check-in per person (no duplicates) |
| Live project, read-only | Supabase | RLS on all 22 tables; emails unreadable; signed-out calls refused; helpers' schema not exposed; review account ready |

Replay a walk: `TEST_RUNNER_WALK_SEED=<seed> TEST_RUNNER_WALK_MINUTES=30 xcodebuild test … -only-testing:FoCoUITests/RandomWalkTests`
(each run logs its steps to `walk-<seed>.log` in the screenshots folder).


## 8. What I couldn't test

- **Couldn't (needs a phone or a person):** push notifications arriving and opening the app (`NotificationTapTests`
  needs a push sent by hand); automatic check-in by walking into Foco (`testAutoCheckIn` runs only during a meal; it
  was 4 AM in Hanover); the camera; the widget on a real Home Screen; a real Dartmouth inbox getting the code; App
  Review's iPad (simulated only); real cellular and slow networks (offline and 429 were simulated; 500s and malformed
  replies on the social side were read in the code, not run).
- **Couldn't (outside my reach tonight, by your rules):** anything in App Store Connect (read only), the live
  database (read only), Supabase Auth settings (hooks on, email rate limits: not readable by SQL), the site deploy,
  signing in as `focoreview` (the password is yours).
- **Read only, not run:** Reduce Motion and Reduce Transparency (the code switches animations to fades), daylight-saving
  nights at 1 AM in November (Late Night's hour happens twice; the app follows the clock).
- **Not tested at all:** an upgrade from an App Store build (there isn't one; TestFlight builds 18–19 upgrade the same
  saved data, which the menu cache and keychain code handle by name).


## 9. 15 minutes on a real iPhone (riskiest first)

With build 1.1 (20) from TestFlight, on your phone (and a friend's for steps 5–6):

1. **Sign-in code (riskiest):** delete the app, install, open Dart, sign in with your NetID. The code reaches your
   Dartmouth inbox, not Junk, within a minute.
2. **Peanuts:** Me → My diet: Peanuts is a choice, and the note says only tree nuts aren't labeled. Find a dish with
   peanuts: search "pad thai" for Five Vegetable Pad Thai (dinner, Tue Jan 5); its page says "Contains peanuts, soy…".
   Pick Peanuts: it's gone from that dinner.
3. **Not labeled:** with Dairy picked, a dish without labels says "Not labeled", never looks safe.
4. **The menu now:** it opens on the meal being served (or next), by Hanover time; switch days and meals quickly.
5. **Heading over:** post a time; your friend's phone gets "… is going to Foco", taps it, and the app opens on Dart.
   Then "Not going": they get "… isn't coming" only if they'd tapped I'm coming.
6. **Automatic check-in:** Me → Settings → on, allow Always. Walk into Foco during a meal: your friend sees your pin, and
   nobody gets a notification for it.
7. **Leave and come back:** close heading over and go to the Home Screen at once; come back, tap your photo: Me opens.
8. **Photo:** Me → the camera → Take photo: the prompt says "Take a profile picture."; it shows at once.
9. **Report and block:** a friend's page → ⋯ → Report opens an email to support@dartdine.com; Block hides them.
10. **Widget:** add the 2x2 widget; a friend at Foco shows; tap it and the app opens on Dart.
11. **Privacy link:** Me → Settings → Privacy policy (after the deploy): no close friends, sides, or Resend.
12. **Delete account** on a spare account: it's gone, and signing back in starts over.
13. **Dark mode and the largest text:** nothing cut off on Dart, Dine, a dish, or Settings.

