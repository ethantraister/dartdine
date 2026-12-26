# Dart Dine 1.1 release report

`main` in `~/FoCoSocial` (also on GitHub, ethantraister/dartdine), Dec 25 2026. Version 1.1; the next upload is
build 18. Nothing was uploaded, nothing in App Store Connect or the live database was changed, and the site isn't
deployed.

## Verdict: READY AFTER YOUR STEPS

The app is ready. It was audited feature by feature in the morning (two high and four medium issues, all fixed), then
changed in the afternoon at your request (the Foco page as pins and bubbles, the menu fetched ahead of time, the
camera on your photo, icon-only tabs, iOS 26 only), and everything that changed was audited again (three more
issues, fixed). The full suite passes on the final code (`d673f18`) from a clean build: 21 unit tests, 32 of 33 UI tests (the notification-tap test needs pushes sent by hand; it passed this morning), and 200 of 200 API and privacy checks. A signed Release archive (kept on this Mac, not uploaded) builds with no warnings and holds no test-only code.

It isn't ready to submit until you do the steps at the end. Two can hold up the date:

1. **Sign-in email (high).** Codes come from the new dartdine.com domain, and Dartmouth's Outlook was filtering them
   on Dec 22. If students don't get the code, the social half doesn't work. Only a real Dartmouth inbox can test it.
2. **Dining's permission.** The review notes say Dining lets the app use its menu feed (App Review 5.2.2). Keep that
   line only if you have it in writing.

## Features

Full table with expected and actual behavior: `docs/release-1.1/audit.md`. Summary:

| Feature | Status | How it was tested | Remaining |
|---|---|---|---|
| Menu: meal, day, stations, See all, desserts, dish detail | pass | UI `TourTests.testFullTour` on Dining's live feed; Unit `MealTimesTests` | none |
| Menu fetched ahead of time, reused 12 hours | pass | Unit `testASavedWeekIsReusedForTwelveHours`, `testPrefetchOnCellularIsOnlyThisWeek`, `testAnEmptyDayIsCheckedAgainAfterHalfAnHour`; a fresh install saved all nine weeks (simulator files) | real cellular use on a phone |
| Late Night after midnight | **fixed** (A2) | Unit `testTheMenuOpensOnTheLateNightBeingServed` | none |
| Diet filters and "Not labeled" | **fixed** (A1) | UI `ReleaseAuditTests.testUnlabeledDessertSaysSoWhenFiltering`; Unit `testTheDietFilter` | none |
| Search this week | pass | UI `testFullTour`; Unit `testSearchAndAlertMatches` | none |
| Food alerts | pass | UI `testFullTour`; Unit `testFoodAlertTimes` | "notifications are off" note: code only |
| Menu can't load / saved copy (note after 2 hours) | **fixed** (A11) | UI `testTryAgainButtonIsFullSize`, `testSavedMenuSaysItCouldntBeUpdated`; Unit `testASavedMenuIsOutOfDateAfterTwoHours` | none |
| Hours and closed times | pass | Unit `testWhatsBeingServed`, `testWhatOpensNextWhileClosed`, another time zone | break hours (A5) |
| Onboarding | pass | UI `testFullTour` | none |
| Sign in with NetID and code | pass | UI `testSocialTour` (the test server stands in for email); API | real email (A13) |
| Review account sign-in | pass | UI `testReleaseFlows`; API; live account checked (read only) | none |
| Profile, photo, the camera on your photo | pass | UI `testSocialTour`, `testYourPhotoShowsAtOnce`, `testBubbleAtLargeTextAndThePhotoBadge`; API | none |
| Staying signed in, signing out | pass | UI `testStaysSignedInOffline`, `testRateLimitKeepsYouSignedIn`, `testSignOutSticks` | none |
| Delete account | **fixed** (A4) | UI `testReleaseFlows`, `testDeleteAccountKeepsGoingOnlyOncePhotosAreGone` | none |
| Foco: Here now, On their way, the bubble, I'm coming, their page | pass | UI `testSocialTour` (taps a pin and a chip, checks the bubble, joins), `testBubbleAtLargeTextAndThePhotoBadge`; Unit `testFriendBubbleLine`, `testFocoTitle` | joining near closing (B6) |
| I'm heading over, I'm already here (in its sheet) | pass | UI `testSocialTour`, `testGoingSoonTimeMatchesThePicker`, `testTimesStepByFiveMinutes`; API | none |
| Automatic check-in | pass | UI `testAutoCheckIn` (runs during meals; ran today) | walk in on a real phone |
| Notifications and tapping one | pass | API (who gets what); UI `NotificationTapTests` with simctl pushes (this morning) | real push on a phone |
| Friends, close friends, remove | pass | UI `testSocialTour`, `testRowSwipeActionsStillWork`; API | none |
| Report, block, unblock | pass | UI `testReleaseFlows`; API | filter (A14) |
| Notification settings, Settings | pass | UI `testSocialTour`, `testReleaseFlows` | mailto links (A6) |
| No plans or groups anywhere | pass | UI `testSocialTour`; code; site and App Store text | deploy the site |
| Tabs (icons only), swipes, fast use | pass | UI `PagerTests` (6), `StressTests`; VoiceOver names checked in `testBubbleAtLargeTextAndThePhotoBadge` | none |
| Dark mode, largest text, accessibility audit | pass | UI `TourTests` (3), `testSocialAccessibilityAndQuietMenu`, `testSocialDarkMode`, the bubble at the largest size | B8 |
| Smallest and largest iPhones | pass | iPhone SE and Pro Max runs, screenshot tours on both | none |

## Bugs fixed

From the morning's audit:

| # | Bug | Cause | Commit | Test (failed before, passes after) |
|---|---|---|---|---|
| A2 (high) | Between midnight and 1:30 AM the menu opened on the next night's Late Night | Dining files Late Night under the evening it starts; the menu always opened on today's date | 4109b42 | Unit `testTheMenuOpensOnTheLateNightBeingServed` |
| A1 (high) | With an allergen filter on, an unlabeled dessert showed with no note; VoiceOver never heard the note | The "Not labeled" rule was in two places and missing from dessert tiles and every card's VoiceOver value | 93fc653 | UI `testUnlabeledDessertSaysSoWhenFiltering`; Unit `testTheDietFilter` |
| A11 (medium) | A saved menu showed with nothing saying it might be out of date | The error only showed when nothing was saved | e985e75, 733b7bf | UI `testSavedMenuSaysItCouldntBeUpdated`; Unit `testASavedMenuIsOutOfDateAfterTwoHours` |
| A4 (medium) | Deleting an account went ahead when the photos couldn't be removed | Photo removal used `try?` | 8641c67 | UI `testDeleteAccountKeepsGoingOnlyOncePhotosAreGone` |
| A3 (medium) | The camera prompt mentioned groups | Text from before groups were removed | c7bc4de | text only |
| A8 (medium) | dartdine.com and the App Store text described plans and groups | Written before they were removed | 2dce77d | each claim checked against the schema |
| A12 (low) | The location prompt said "even when it's closed" | Ambiguous wording | 2bafeae | text only |
| A7 (low) | 13 Swift concurrency warnings | The old tab bar's lens | 0aa7bf0, then the old bar was removed (4b6d8ac) | 0 warnings |

From the re-audit of the afternoon's changes:

| # | Bug | Cause | Commit | Test |
|---|---|---|---|---|
| B1 (medium) | The app could stutter right after opening | Fetching ahead of time saved the 2 MB menus file on the main thread nine times | e36f8f9 | a fresh install saved all nine weeks; menu tests |
| B2 (medium) | A day Dining posted late could stay "not posted" for 12 hours | Saved weeks are reused for 12 hours | 38d5a7c | Unit `testAnEmptyDayIsCheckedAgainAfterHalfAnHour` |
| B3 (medium) | Fetching both weeks ahead of time used about 13 MB on cellular | No difference between Wi-Fi and cellular | 38d5a7c | Unit `testPrefetchOnCellularIsOnlyThisWeek` |
| B7 (medium) | The iOS 18 tab bar had never been tested | No iOS 18 simulator for Xcode 27.2 | 79a0b24 (requires iOS 26) | — |
| B9 (low) | A long name in the bubble was cut off at the largest text size | One line only | eac1c87 | UI `testBubbleAtLargeTextAndThePhotoBadge` |

## Known issues

**High (yours, outside the code)**
- A13. Sign-in codes may land in Junk or nowhere in Dartmouth's Outlook (new domain).
- A15. Supabase's free plan has no backups and pauses after a week without use.

**Medium**
- A14. App Review 1.2 asks for a way to filter objectionable content before it's posted. There's report, block, the
  rules agreement and a support address, but no filter on names or photos. Your call (Dec 25): submit without one.
- A5. Hours are the regular term's; during breaks Foco may show a meal when Dining is closed. The menu is right.

**Low**
- B6. "I'm coming" on a friend at 8:25 PM says you'll arrive at 8:35, after closing (heading over checks for this;
  joining never did).
- B11. On the iPhone Duo (iOS 27.2's new wide, short phone), a pushed screen's back button sits faded in the status
  bar's column on the right. The app works otherwise; swiping back works. Not yet known whether all apps look like
  that on the Duo; worth a look on a real one.
- B10. Opening a friend's photo from their page logs a SwiftUI layout warning ("Invalid frame dimension") during the
  screenshot tours, new since the bubble; both screens look right in the screenshots.
- B8. Apple's accessibility audit flags one piece of text on the Foco page it can't match to VoiceOver, most likely
  the first name under each pin; VoiceOver reads it as part of the pin's label.
- A6. Report and Contact us open Mail; with no mail account set up, iOS shows its own prompt.
- A9. Leaked-password protection is off in Supabase (only the review account has a password).
- A10. Retired tables still accept writes from older TestFlight builds; `docs/backend.md` says when they can go.
- App Privacy question: whether a check-in ("at Foco") should be declared as Coarse Location. The location itself
  never leaves the phone.

## Tests

| | Morning baseline (before any change) | Final (d673f18, clean build) |
|---|---|---|
| Build | 13 Swift warnings | 0 warnings |
| Unit tests | none (no target) | 21: 21 passed |
| UI tests | 29: 25 passed, 4 skipped | 33: 32 passed, 1 skipped (notification tap), 0 failed |
| API and privacy rules | 200 / 200 | 200 / 200 |
| Release build | not run | signed archive builds, 0 warnings, iOS 26.0 minimum |

Also run tonight: the full suite on **iOS 27.2** (21 / 21 unit; 30 UI passed, 2 skipped for time of day, and
one failure in the test itself, fixed in d32526d and passing on iOS 27.2 and 26.5); the screenshot tour on the
iPhone 18 Pro Max (passes) and the iPhone Duo (B11); Xcode's static analyzer (no issues); and `leaks` (0 leaks after
launch, and after 4 hours of use at 52 MB). Earlier today: the notification-tap test (passed, with pushes sent by `xcrun simctl push`), the iPhone SE and Pro
Max runs, and the screenshot tours. No test was deleted, skipped or weakened; one (`TogetherView.onTheWay`'s) went
with the line it tested, replaced by `testFocoTitle`. Before/after screenshots: `docs/release-1.1/screenshots/`.

## Release readiness

- **Version** 1.1, **build** 17 in the project; set 18 before uploading (TestFlight has 17).
- **iOS 26** and later, iPhone only, portrait. **Icon**: 1024 × 1024, no transparency, the app's own design.
- **Signing**: automatic, team 8VN4WGJA8Y; Xcode sets the push entitlement to production when it exports.
- **Permission text**: camera "Take a profile picture."; location "…even when the app is closed."
- **Privacy manifest** matches the App Privacy answers in `docs/app-store.md`. **Encryption**: HTTPS only.
- **Production settings**: Release builds always use the live project; every test switch is debug-only.
- **Privacy and support**: dartdine.com/privacy is linked in Settings; Contact us emails support@dartdine.com.
- **Account deletion**: Me → Settings → Delete my account.
- **Reviewer access**: `focoreview` is confirmed on the live project, with a profile and one friend (you).
- **Screenshots**: `~/Desktop/Dart Dine App Store screenshots (Dec 25)`: eight at 1320 × 2868 (6.9-inch), taken
  during dinner with a sample menu and the made-up students.
- **App Store text, What's New, review notes**: `docs/app-store.md`.

## Your steps, in order

1. **Supabase**: move the project to Pro. Turn on leaked-password protection there too, if you like.
2. **Sign-in email**: on your phone, sign in with your NetID; the code should reach your Dartmouth inbox, not Junk,
   within a minute. If not, ask Dartmouth IT to allow mail from dartdine.com.
3. **Dining**: get their OK in writing to use the menu feed, or delete the last line of the review notes.
4. **Deploy the site**: `cd ~/FoCoSocial && npx wrangler@4.161.0 pages deploy site --project-name dartdine --branch main`,
   then check dartdine.com/privacy mentions no plans or groups. (Or tell me to.)
5. **Tell me to upload** (or do it yourself): Xcode → target FoCo → General → Build: 18, then Product → Archive →
   Distribute → App Store Connect → Upload. Testers stuck on build 17, whose menu doesn't load, get it too.
6. **The 10-minute check** below, on your phone, with build 18 from TestFlight.
7. **App Store Connect**: paste the listing, What's New, App Privacy answers and review notes from
   `docs/app-store.md`; the review password in App Review Information; the eight screenshots; answer the Coarse
   Location question. Submit.
8. **While it's in review**, check in at Foco or post "heading over" now and then, so the review account sees a friend.

## 10-minute check on a real iPhone

With build 18 from TestFlight on your phone (and a friend's for the push steps):

1. Delete the app, install build 18, open it. The welcome, diet and favorite-foods steps work; the Menu opens on the
   meal being served now (or next).
2. Menu: switch meals and days; they show right away (fetched ahead of time). Swipe a station, open a dish, See all.
3. Me → My diet → Dairy. Dairy desserts are gone; a dish without labels says "Not labeled". "Show all" undoes it.
4. Foco → Sign in with your NetID. The code reaches your Dartmouth inbox (not Junk) within a minute.
5. Me → the camera on your photo → Take photo: the prompt says "Take a profile picture." Save; it shows right away.
6. Foco: tap a friend's pin. The bubble says when they got there; tap their name for their page.
7. I'm heading over → pick a time. Your friend's phone gets "… is going to Foco"; they tap it and the app opens on Foco.
8. Me → Settings → Check me in automatically → allow location (While Using, then Always). Next time you walk into
   Foco during a meal, your friend sees your pin without you tapping anything.
9. Menu → bell → follow a food; it shows under Coming up when it's on this week.
10. Settings → Privacy policy opens dartdine.com/privacy (after step 4, with no plans or groups).
11. Dark Mode and the largest text size: nothing is cut off or overlapping.
