# Dart Dine release report

Branch `release-audit` in `~/FoCoSocial-redesign` (from `redesign` 73a71bf), Dec 25 2026. Nothing was pushed, merged,
deployed or uploaded, and nothing in App Store Connect or the live database was changed.

## Verdict: READY AFTER MY STEPS

The app itself is ready. Every feature was audited and no blockers turned up. The two high and three medium issues
in the app are fixed, and each logic fix has a test that failed before it and passes after (the third medium, the
camera prompt, is text). The fourth medium, the site and App Store text, is drafted for you to publish. The full suite passes on the final code from a clean
build: 16 unit tests and 28 UI tests pass, 0 fail, the same 4 UI tests as in the baseline are skipped by design, and 200 of 200 API and privacy checks pass. A Release build (a signed archive for real iPhones, kept on this Mac, not uploaded) succeeds with no Swift warnings and contains no test-only code.

It isn't ready to submit as is, for three reasons outside the code:

1. **Sign-in email (high).** Codes come from the new dartdine.com domain, and Dartmouth's Outlook was filtering them
   on Dec 22. If students don't get the code, the social half of the app doesn't work. Only a real Dartmouth inbox can
   test this.
2. **The server plan (high).** Supabase's free plan has no backups and pauses a project after a week without use.
   That's data loss and an outage waiting to happen at launch.
3. **Things only you can do:** deploy the privacy and support pages without plans and groups, confirm Dining's
   permission (the review notes say you have it), bump the build number, upload the new screenshots (6 of 8 are
   ready, 2 need retaking during a meal), and decide on a name and photo filter for App Review 1.2.

Your steps, in order, are at the end, followed by a 10-minute iPhone check.

## Features

Full table with expected and actual behavior: `AUDIT.md` → "Every screen and flow". Summary:

| Feature | Status | How it was tested | Remaining |
|---|---|---|---|
| Menu: meal, day, stations, See all, desserts, dish detail | pass | UI `TourTests.testFullTour` on Dining's live feed; Unit `MealTimesTests` | none |
| Menu: Late Night after midnight | **fixed** (A2) | Unit `testTheMenuOpensOnTheLateNightBeingServed` | none |
| Diet filters and "Not labeled" | **fixed** (A1) | UI `ReleaseAuditTests.testUnlabeledDessertSaysSoWhenFiltering`; Unit `testTheDietFilter` | none |
| Search this week | pass | UI `testFullTour`; Unit `testSearchAndAlertMatches` | none |
| Food alerts | pass | UI `testFullTour`; Unit `testFoodAlertTimes` | "notifications are off" note: read in code only |
| Menu can't load / saved copy | **fixed** (A11) | UI `testTryAgainButtonIsFullSize`, `testSavedMenuSaysItCouldntBeUpdated` | none |
| Hours and closed times | pass | Unit `testWhatsBeingServed`, `testWhatOpensNextWhileClosed`, another time zone | break hours (A5) |
| Onboarding | pass | UI `testFullTour` | none |
| Sign in with NetID and code | pass | UI `testSocialTour` (the test server stands in for email); API | real email (A13) |
| Review account sign-in | pass | UI `testReleaseFlows`; API; live account checked (read only) | none |
| Profile setup, edit profile, photo | pass | UI `testSocialTour`, `testYourPhotoShowsAtOnce`; API | none |
| Staying signed in, signing out | pass | UI `testStaysSignedInOffline`, `testRateLimitKeepsYouSignedIn`, `testSignOutSticks` | none |
| Delete account | **fixed** (A4) | UI `testReleaseFlows`, `testDeleteAccountKeepsGoingOnlyOncePhotosAreGone` | none |
| Foco: who's there, heading over, join, I'm already here | pass | UI `testSocialTour`, `testGoingSoonTimeMatchesThePicker`, `testTimesStepByFiveMinutes`; Unit `FocoTextTests`; API | none |
| Automatic check-in | pass on Dec 24 | UI `testAutoCheckIn` (only runs during meals; skipped tonight; code unchanged since build 8) | walk in on a real phone |
| Notifications and tapping one | pass | API (who gets what); UI `NotificationTapTests` with simctl pushes | real push on a phone |
| Friends, close friends, remove | pass | UI `testSocialTour`, `testRowSwipeActionsStillWork`; API | none |
| Report, block, unblock | pass | UI `testReleaseFlows`; API | filter (A14) |
| Notification settings, Settings | pass | UI `testSocialTour`, `testReleaseFlows` | mailto links (A6) |
| No plans or groups anywhere | pass | UI `testSocialTour`; code; site and App Store text drafted | deploy site (A8) |
| Tabs, swipes, fast use | pass | UI `PagerTests` (6), `StressTests` | none |
| Dark mode, large text, accessibility | pass | UI `TourTests` (3), `testSocialAccessibilityAndQuietMenu`, `testSocialDarkMode` | none |
| Small and large screens | pass | iPhone SE: 14 UI tests (tour, large text, dark mode, accessibility audit, the menu fixes, the feedback tests) and the screenshot tour; Pro Max: 8 (tour, menu fixes, screenshot tour light and dark); all passed | none seen in the screenshots |

## Bugs fixed

| # | Bug | Cause | Commit | Test (failed before, passes after) |
|---|---|---|---|---|
| A2 (high) | Between midnight and 1:30 AM the menu opened on the next night's Late Night | Dining files Late Night under the evening it starts; the menu always opened on today's date | 4109b42 | Unit `MealTimesTests.testTheMenuOpensOnTheLateNightBeingServed` (before: didn't compile; there was no way to ask for the right day) |
| A1 (high) | With an allergen filter on, an unlabeled dessert showed with no note, so it looked like it passed the filter; VoiceOver never heard the note | The "Not labeled" rule was written out in two places and left out of the dessert tiles and of every card's VoiceOver value | 93fc653 | UI `ReleaseAuditTests.testUnlabeledDessertSaysSoWhenFiltering`; Unit `MenuLogicTests.testTheDietFilter` |
| A11 (medium) | A saved menu showed with nothing saying it might be out of date when refreshing failed | The error was only shown when nothing was saved | e985e75, then 733b7bf: a shorter note that waits until the copy is over 2 hours old (your call, Dec 25) | UI `ReleaseAuditTests.testSavedMenuSaysItCouldntBeUpdated`; Unit `testASavedMenuIsOutOfDateAfterTwoHours` |
| A4 (medium) | Deleting an account went ahead when the photos couldn't be removed, leaving them in public storage | Photo removal used `try?`, so its failure was ignored | 8641c67 | UI `SocialTourTests.testDeleteAccountKeepsGoingOnlyOncePhotosAreGone` (before: the server log showed the photo listing fail with 500 and the account deleted anyway) |
| A3 (medium) | The camera prompt mentioned groups | Text left from before groups were removed | c7bc4de | Text only (checked in the project file) |
| A8 (medium) | dartdine.com's privacy and support pages and the App Store text described plans and groups | Written before they were removed | 2dce77d (drafts) | Each claim checked against the schema: notifications, blocking, deletion |
| A7 (low) | 13 Swift concurrency warnings | Constants read by the lens shader's closure were treated as main-actor only | 0aa7bf0 | Clean build: 0 Swift warnings; UI `PagerTests` |

Test setup added: a unit test target (72c6daa, 16 tests of meal times, menu rules and wording) and two test
switches: `-menuRefreshFails` (debug builds only) and the test server's `/dev/storagefail`.

## Known issues

**High (yours to fix, outside the code)**
- A13. Sign-in codes may land in Junk or nowhere in Dartmouth's Outlook (new domain).
- A15. Supabase free plan: no backups, pauses after a week without use.

**Medium**
- A14. App Review 1.2 asks for a way to filter objectionable content before it's posted. There's report, block, the
  rules agreement and a support address, but no filter on names or photos. It's your call: likely fine for verified
  students' names and photos, but a reviewer could ask.
- A5. Hours are the regular term's. During breaks and interims Foco may show a meal as being served when Dining
  is closed. The menu itself comes from Dining and is right.
- The review notes say Dining gave permission to use its menu feed (App Review 5.2.2). Only keep that line if you have
  it in writing.

**Low**
- A12. The "Always" location prompt says "…even when it's closed", which reads as Foco being closed. Suggested:
  "…even when the app is closed."
- A6. Report and Contact us open Mail; with no mail account set up, iOS shows its own prompt.
- A9. Leaked-password protection is off in Supabase (only the review account has a password); `pg_net` sits in the
  `public` schema.
- A10. Retired tables still accept writes from older app versions, and `push_queue` keeps sent notifications forever.
  Older TestFlight builds can still send plan and group invites; the new app switches those notifications off for
  each account the first time it opens.
- Questions for App Privacy: whether a check-in ("at Foco") should be declared as Coarse Location. The location itself
  never leaves the phone.

## Tests: baseline vs final

| | Baseline (73a71bf, before any change) | Final (0aa7bf0, the last code commit, clean build) |
|---|---|---|
| Build | succeeds, 13 Swift warnings | succeeds, 0 Swift warnings |
| Unit tests | none (no target) | 16: 16 passed |
| UI tests | 29: 25 passed, 4 skipped, 0 failed | 32: 28 passed, 4 skipped, 0 failed |
| API and privacy rules | 200 / 200 | 200 / 200 |
| Skipped by design | design tour (2), notification tap, automatic check-in | the same four |
| Run separately | | notification tap: passed (simctl pushes); iPhone SE 14 / 14 and Pro Max 8 / 8 passed, including both screenshot tours |
| Release build | not run | signed archive succeeds, 0 Swift warnings |

After the final run, one change at your request (the saved-copy note: shorter, and only after 2 hours): checked
with all 17 unit tests, both menu fix tests and the Try again test, which pass. The full suite hasn't been rerun on
it yet.

No test was deleted, skipped or weakened. Before/after screenshots: `docs/audit-screenshots/` (A1 and A4 before and after; A11 after, since its before-run failed before reaching the screenshot, and the screen was the same without the note; the iPhone SE tour).

## Release readiness

Checked by reading the project, and by the Release build where it says so:
- **Version** 1.1, **build** 17. TestFlight already has 1.1 (17), so the next upload needs 18 or higher.
- **Icon**: one 1024 × 1024 PNG, no transparency, the app's own pin-and-plate design (no Dartmouth or Dining marks).
- **Launch screen**: generated (plain background). **Orientation**: portrait. **iOS 18** and later, iPhone only.
- **Signing**: automatic, team 8VN4WGJA8Y. Push entitlement `development`; Xcode switches it to production when it
  exports for the App Store, as it did for builds 1–17.
- **Permission text**: camera "Take a profile picture."; location when in use and always (see A12). The local
  network text exists only in Debug builds.
- **Privacy manifest**: UserDefaults (CA92.1); email, name, user ID, photos, other user content (app functionality)
  and product interaction (analytics), all linked to the user, none for tracking. Matches the App Privacy answers in
  `docs/launch-checklist.md`.
- **Encryption**: `ITSAppUsesNonExemptEncryption` = NO (HTTPS only).
- **Production settings**: Release builds always use the live project (`https://nfvzzxnqnogmhmiluszg.supabase.co`);
  every test switch is inside `#if DEBUG`. No `print`, TODO or placeholder text in the app. The Release archive's Info.plist has the live address, no demo server and no local-network text; none of the test switches or the sample menu are in its binary.
- **Privacy and support**: https://dartdine.com/privacy is linked in Settings; Contact us emails
  support@dartdine.com. The live pages still mention plans and groups until you deploy the drafts.
- **Account deletion**: Me → Settings → Delete my account (tested, A4 fixed).
- **Reviewer access**: `focoreview` exists on the live project, is confirmed, has a password, a profile and one
  friend (your profile). It has no check-in now, so the reviewer sees an empty Foco unless you check in or post
  heading over while it's in review.
- **App Store text and screenshots**: new text with no plans or groups in `docs/launch-checklist.md`. New App Store screenshots with the dessert colors are in `~/Desktop/Dart Dine App Store screenshots (Dec 25)` (1320 × 2868, sample menu, made-up students). 3–8 are ready; 1 and 2 were taken at 3 AM and say Foco is closed, so they need retaking during a meal.
- **Review notes and What's New**: drafted in `docs/launch-checklist.md`.

## Your steps, in order

1. **Read the changes**: `cd ~/FoCoSocial-redesign && git log --oneline 73a71bf..release-audit` (10 commits).
   When you're happy, merge `release-audit` into `main` before uploading (your rule: what goes live is on `main`
   first), and into `redesign`, the default branch on GitHub.
2. **Decide what goes to TestFlight testers now.** Build 17, which testers have, uses Dining's old menu address, so
   its menu doesn't load. Either upload the hotfix (`menu-feed-fix` in `~/FoCoSocial-hotfix`, build 17 plus the new address)
   as 18 and this branch as 19, or skip the hotfix and upload this branch as 18.
3. **Supabase**: move the project to Pro (backups, no pausing). While there, turn on leaked-password protection
   (in the Authentication settings) if you like.
4. **Sign-in email**: from your phone, sign in with your NetID and see whether the code reaches your Dartmouth
   inbox, not Junk, within a minute. If it doesn't, ask Dartmouth IT to allow mail from dartdine.com.
5. **Dining**: get their OK to use the menu feed in writing (an email is enough), or delete the last line of the
   review notes.
6. **Optional, one line**: in Xcode, target FoCo → Build Settings, search "Location Always", and change the text
   to end "…even when the app is closed." (A12). Or ask me to.
7. **Deploy the site** after merging: `cd ~/FoCoSocial-redesign && npx wrangler@4.161.0 pages deploy site --project-name dartdine --branch main`,
   then open dartdine.com/privacy and check it has no plans or groups.
8. **Decide on A14** (a name and photo filter) or submit without one and answer the reviewer if asked.
9. **Build number**: Xcode → target FoCo → General → Build: 18 (or 19, step 2). Then Product → Archive →
   Distribute → App Store Connect → Upload.
10. **App Store Connect**: paste the listing, What's New, App Privacy answers and review notes from
    `docs/launch-checklist.md`; put the review password in App Review Information; upload the screenshots
    (step 11); answer the Coarse Location question.
11. **Screenshots**: use `~/Desktop/Dart Dine App Store screenshots (Dec 25)`. Screenshots 3–8 are ready. Ask me to retake 1 and 2 during a meal (they were taken at 3 AM and say "Closed"); it takes a few minutes. The older folder from Dec 24 has the sand-colored desserts.
12. **While in review**, check in at Foco or post "heading over" from your own account now and then, so the review
    account sees a friend.
13. Submit for review.

## 10-minute check on a real iPhone

With the new build from TestFlight, on your own phone (and a friend's for the push steps):

1. Delete the app, install the new build, open it. The welcome, diet and favorite-foods steps work; the Menu opens on
   the meal being served now (or next).
2. Menu: swipe a station's cards, open a dish, open See all. Desserts have their colors.
3. Me → My diet → pick Dairy. Back on the Menu, dairy desserts are gone, and any dish without labels says "Not
   labeled". Tap "Show all" to undo.
4. Turn on Airplane Mode, pull down on the Menu: the menu stays, with no note (it updated less than 2 hours ago).
   Turn Airplane Mode off.
5. Foco → Sign in with your NetID. The code reaches your Dartmouth inbox (not Junk) within a minute.
6. Me → your photo → Edit profile → Take photo: the camera prompt says "Take a profile picture." Crop and save; the
   new photo shows right away.
7. Foco → I'm heading over → pick a time. Your friend's phone gets "… is going to Foco". They tap it: the app opens
   on Foco, without crashing.
8. During a meal, tap I'm already here: your friend sees your pin inside. Tap Leave.
9. Me → Settings → Check me in automatically → allow location (While Using, then Always). Next time you walk into
   Foco during a meal, your friend sees you there without you tapping anything.
10. Menu → bell → follow a food; it shows under Coming up when it's on a menu this week.
11. Settings → Privacy policy opens dartdine.com/privacy (once the site is deployed, it mentions no plans or groups).
12. Switch to Dark Mode and to the largest text size: nothing is cut off or overlapping.
