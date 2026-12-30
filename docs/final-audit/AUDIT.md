# Final audit: every first-party file

Each file read in full before it's checked off. Findings are numbered F1, F2… and listed under Findings.

## Files

- [x] `.gitignore` (23 lines)
- [x] `DartDineWidget-Info.plist` (11 lines)
- [x] `DartDineWidget.entitlements` (10 lines)
- [x] `DartDineWidget/DartDineWidget.swift` (57 lines)
- [x] `FoCo.entitlements` (12 lines)
- [x] `FoCo.xcodeproj/project.pbxproj` (637 lines)
- [x] `FoCo.xcodeproj/xcshareddata/xcschemes/FoCo.xcscheme` (43 lines)
- [x] `FoCo/AlertScheduler.swift` (48 lines)
- [x] `FoCo/Components.swift` (341 lines)
- [x] `FoCo/DietView.swift` (51 lines)
- [x] `FoCo/FoCoApp.swift` (142 lines)
- [x] `FoCo/FoodAlertsView.swift` (138 lines)
- [x] `FoCo/FoodDetailView.swift` (110 lines)
- [x] `FoCo/MenuView.swift` (654 lines)
- [x] `FoCo/Models.swift` (290 lines)
- [x] `FoCo/NotificationRouter.swift` (46 lines)
- [x] `FoCo/NutrisliceAPI.swift` (150 lines)
- [x] `FoCo/OnboardingView.swift` (124 lines)
- [x] `FoCo/PrivacyInfo.xcprivacy` (96 lines)
- [~] `FoCo/SampleMenu.swift` (132 lines) — DEBUG-only gate and generator read; the dish list skimmed
- [x] `FoCo/Social/FocoWidgetSync.swift` (64 lines)
- [x] `FoCo/Social/MeView.swift` (484 lines)
- [x] `FoCo/Social/Notifications.swift` (58 lines)
- [x] `FoCo/Social/PersonProfile.swift` (219 lines)
- [x] `FoCo/Social/PresenceMonitor.swift` (165 lines)
- [x] `FoCo/Social/ProfilePhoto.swift` (398 lines)
- [x] `FoCo/Social/RemoteImage.swift` (94 lines)
- [x] `FoCo/Social/SignInView.swift` (378 lines)
- [x] `FoCo/Social/SocialModels.swift` (75 lines)
- [x] `FoCo/Social/SocialStore.swift` (627 lines)
- [x] `FoCo/Social/SupabaseClient.swift` (335 lines)
- [x] `FoCo/Social/TogetherSheets.swift` (463 lines)
- [x] `FoCo/Social/TogetherView.swift` (591 lines)
- [x] `FoCo/Stores.swift` (346 lines)
- [x] `FoCo/SystemTabBar.swift` (55 lines)
- [x] `FoCo/TabBar.swift` (108 lines)
- [x] `FoCo/TabPager.swift` (208 lines)
- [x] `FoCo/Theme.swift` (418 lines)
- [~] `FoCoTests/FocoTextTests.swift` (98 lines) — first half read
- [~] `FoCoTests/FocoWidgetTests.swift` (90 lines) — test names
- [x] `FoCoTests/MealTimesTests.swift` (82 lines)
- [~] `FoCoTests/MenuLogicTests.swift` (134 lines) — first half read
- [~] `FoCoUITests/DesignTourTests.swift` (144 lines) — structure and launch arguments
- [~] `FoCoUITests/FeedbackTests.swift` (327 lines) — names and sign-up
- [x] `FoCoUITests/MeNavigation.swift` (40 lines)
- [~] `FoCoUITests/MealPickerTests.swift` (46 lines) — name
- [~] `FoCoUITests/NotificationTapTests.swift` (46 lines) — name
- [~] `FoCoUITests/PagerTests.swift` (289 lines) — the station-row swipe part
- [~] `FoCoUITests/ReleaseAuditTests.swift` (146 lines) — names
- [~] `FoCoUITests/SocialTourTests.swift` (683 lines) — names and sign-up
- [x] `FoCoUITests/StressTests.swift` (161 lines)
- [~] `FoCoUITests/TourTests.swift` (200 lines) — names
- [x] `Info.plist` (46 lines)
- [x] `README.md` (103 lines)
- [x] `Shared/FocoWidgetSnapshot.swift` (73 lines)
- [x] `Shared/FocoWidgetView.swift` (148 lines)
- [x] `backend/local/bootstrap.sql` (30 lines)
- [~] `backend/local/demo.sql` (172 lines) — not read; demo data
- [~] `backend/local/dev_server.py` (368 lines) — the failure switches and routing
- [~] `backend/local/test_api.py` (696 lines) — searched for the checks that matter (backing out, deletion)
- [~] `backend/migrations/001_heading_eta.sql` (33 lines) — header read; its content is folded into schema.sql, read in full
- [~] `backend/migrations/002_groups_and_requests.sql` (75 lines) — header read; its content is folded into schema.sql, read in full
- [~] `backend/migrations/003_daily_requests_cron.sql` (18 lines) — header read; its content is folded into schema.sql, read in full
- [~] `backend/migrations/004_group_owner.sql` (53 lines) — header read; its content is folded into schema.sql, read in full
- [~] `backend/migrations/005_profile_photos.sql` (98 lines) — header read; its content is folded into schema.sql, read in full
- [~] `backend/migrations/006_release_hardening.sql` (53 lines) — header read; its content is folded into schema.sql, read in full
- [~] `backend/migrations/007_search_by_name.sql` (26 lines) — header read; its content is folded into schema.sql, read in full
- [~] `backend/migrations/008_group_photos.sql` (63 lines) — header read; its content is folded into schema.sql, read in full
- [~] `backend/migrations/009_lock_row_owners.sql` (29 lines) — header read; its content is folded into schema.sql, read in full
- [~] `backend/migrations/010_social_v2.sql` (693 lines) — header read; its content is folded into schema.sql, read in full
- [~] `backend/migrations/011_usage_days.sql` (45 lines) — header read; its content is folded into schema.sql, read in full
- [~] `backend/migrations/012_foco_caps.sql` (38 lines) — header read; its content is folded into schema.sql, read in full
- [~] `backend/migrations/013_private_helpers.sql` (62 lines) — header read; its content is folded into schema.sql, read in full
- [~] `backend/migrations/014_foco_name.sql` (39 lines) — header read; its content is folded into schema.sql, read in full
- [~] `backend/migrations/015_retire_chat_push.sql` (8 lines) — header read; its content is folded into schema.sql, read in full
- [x] `backend/migrations/016_auth_hooks.sql` (39 lines)
- [~] `backend/migrations/017_group_invite_wording.sql` (15 lines) — header read; its content is folded into schema.sql, read in full
- [~] `backend/migrations/018_usage_dashboard.sql` (151 lines) — header read; its content is folded into schema.sql, read in full
- [~] `backend/migrations/019_stats_people.sql` (190 lines) — header read; its content is folded into schema.sql, read in full
- [x] `backend/migrations/020_simpler_friend_pushes.sql` (85 lines)
- [x] `backend/schema.sql` (1387 lines)
- [x] `backend/storage.sql` (18 lines)
- [x] `site/index.html` (41 lines)
- [x] `site/privacy.html` (62 lines)
- [~] `site/style.css` (61 lines) — not read; styles
- [x] `site/support.html` (36 lines)
- [~] `supabase/functions/daily-requests/index.ts` (76 lines) — first 40 lines; the function is switched off
- [x] `supabase/functions/push/index.ts` (106 lines)

## Findings

Severity: blocker, high, medium, low. "Ran" = reproduced or verified by running it; "read" = from the code only.

| # | Sev | Where | What a user sees | Status |
|---|-----|-------|------------------|--------|
| F1 | high | `FoCo/Models.swift:156`, `DietView.swift:38`, `OnboardingView.swift:89`, `FoodDetailView.swift:80,88` | Dining labels peanuts (all 5 dishes with peanuts as a real ingredient in 4 weeks of the live feed carry the `peanuts` slug), but the app has no Peanuts allergen: it says "Dining doesn't label peanuts", can't hide them, and "Rice Noodle Stir-Fry with Thai Peanut Sauce" reads "Contains sesame, soy". Tree nuts really are never labeled (almonds, pecans unlabeled). Ran: feed analysis. | fix |
| F2 | medium | `site/privacy.html` (live at dartdine.com/privacy) | Policy still describes close friends, "which side", and Resend for codes. Ran: fetched live page. | fix file; Ethan deploys |
| F3 | medium | App Store Connect | The App Store version there is 1.0; builds are 1.1. A build only attaches to a version with the same number. Ran: saw "iOS 1.0 Prepare for Submission". | Ethan step |
| F4 | medium | `Models.swift:53-82` | Hours are term-time only (7:30–8:30, 9:30–1:30, matching dining.dartmouth.edu). During breaks and interims Foco keeps shorter hours, but the app still says "Dinner · until 8:30 PM" and offers Late Night. Read + web. | known, not fixed (needs an hours source: a feature) |
| F5 | low | `SupabaseClient.swift:241` | A name over 40 characters fails with Postgres's raw text ("violates check constraint profiles_name_check"). Read. | fix |
| F6 | low | `AlertScheduler.swift:20` | Unfollowing a food while an earlier reschedule is still loading can leave that alert scheduled until the app next opens. Read. | known |
| F7 | low | `PersonProfile.swift:141` | Report opens a mailto: link; with no Mail account it can't send. Read. | known (review notes) |
| F8 | low | `SupabaseClient.swift:319` | The keychain's UserDefaults fallback (for unsigned simulator builds) isn't limited to the simulator. Never hit on a signed device. Read. | fix |
| F9 | info | live DB | `push_join_cancelled()` (migration 020) is executable through the API; it's a trigger function, which Postgres won't run outside a trigger. Ran: advisor + query. | migration file, optional |
| F10 | low | comments | Stale comments: swipe for alerts (`MenuView.swift:620`), sides (`TogetherView.swift:3,241`), three tabs (`Notifications.swift:5`). | fix |
| F11 | none | build settings | `NSLocalNetworkUsageDescription` is Debug-only: not in the exported Release Info.plist (checked). | not an issue |
| F12 | low | `PrivacyInfo.xcprivacy`, App Store privacy label | Check-ins tell the server you're at Foco (coarse location) but location isn't declared. | fix manifest; Ethan updates label |
| F13 | low | `TogetherSheets.swift:270` | Friend search offline says "No one by that name has joined yet." | known |
| F14 | low | `Models.swift:157` | TestFlight feedback asked to drop Alcohol ("no alcohol served"); the feed labels 268 dishes with alcohol (cooking wine, extracts). Kept. | Ethan decides |
| F15 | low | `SocialModels.swift:5` | Class years stop at 2030; fall 2027 needs 2031. | known |
| F16 | low | `schema.sql:870` | `%` and `_` act as wildcards in friend search (names are visible to every signed-in user anyway). | known |
| F17 | low | Supabase auth | Leaked-password protection off (only the review account has a password). | Ethan, optional |
| F18 | low | `PersonProfile.swift:48` | Opening someone's photo full screen logged SwiftUI's "Invalid frame dimension (negative or non-finite)": the viewer's size is `width - 48` before the cover has a width. Ran: baseline log, at the "Sam's photo" tap. | fix |
| F19 | blocker (for submitting) | App Store Connect | The listing is empty: no description, keywords, support URL, copyright, screenshots, build; review sign-in, contact and notes blank; App Privacy not started, no privacy policy URL; age rating, content rights and category not set; version 1.0. Ran: read every page (nothing changed). | drafted in `docs/app-store.md`; Ethan pastes |
| F20 | high (for launch, not review) | Supabase Auth email | Sign-in codes: Dartmouth drops mail sent through Resend; the move to Google Workspace SMTP isn't finished (Ethan's steps). Supabase's own email rate limit with custom SMTP may also cap sign-ups per hour on launch day. The review account signs in with a password, so review isn't blocked. Read (config isn't readable by SQL). | Ethan |
| F21 | high (review and legal) | listing, content rights | The app uses Dartmouth's name and Dining's menu feed. The earlier review notes claimed Dining's permission; keep that only if it's in writing. The description now says it isn't affiliated with or endorsed by Dartmouth College. Nutrislice's general terms (docs.nutrislice.com/general-terms-of-use.html) bar API use outside the permitted scope. | Ethan: Dining's OK in writing |
| F22 | low | `NutrisliceAPI.swift:5-22` | One dish in Dining's feed with a missing `text`, `icons` or `slug` would fail that meal's whole week ("Couldn't load"). None missing in 4 weeks / 930 dishes. Fails closed (no menu), never shows wrong labels. Ran: feed check. | known |
| F23 | low (post-launch) | `schema.sql:891` `together()` | Cost grows with every active check-in on campus (the policy checks friendship per row): 75 ms with 700 at once (local, 4,000 students). Fine at launch numbers; rewrite to start from your friends before Foco gets busy. Ran: load test. | known |
| F24 | medium (review risk) | Guideline 1.2 | No automatic filter on names or photos (reports, blocks, rules at sign-up, Dartmouth-only accounts are there). Reviewers sometimes ask for one. | review notes; known |
| F25 | low | App Store Connect | EU trader status and China notices: limit availability to the United States, or fill in trader status. | Ethan |
