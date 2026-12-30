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

- **Submit:** branch `final-audit`, commit ⏳ (build 1.1 (20)). Nothing is pushed, merged, or uploaded.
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

⏳

## 8. What I couldn't test

⏳

## 9. 15 minutes on a real iPhone (riskiest first)

⏳
