# Dart Dine on the App Store

What to paste into App Store Connect, and what's done. The steps before submitting are in `docs/release-1.1/report.md`.

As of 25 Dec 2026 (branch `release-audit`, version 1.1). Meal plans and groups are gone from the app; the redesign is in, with the Foco page as pins and bubbles (Dec 25). See `docs/release-1.1/report.md` for the audit and the exact steps before submitting.

## Done

- The app works end to end against a local copy of the server: sign-in, the menu with diet filters, food alerts, friends and close friends, automatic and manual check-in, heading over, notifications, report and block, account deletion. See `docs/release-1.1/report.md` for what was tested and how.
- Privacy policy and support pages are at https://dartdine.com/privacy and https://dartdine.com/support; the privacy policy is linked inside the app (Me → Settings → Privacy policy) and Contact us emails support@dartdine.com.
- The server only lets Dartmouth emails sign up, and only the App Review account signs in with a password (Supabase Auth hooks, on since 17 Nov).
- Privacy manifest, export compliance (HTTPS only), account deletion in the app, report and block, the rules agreement at sign-up ("Agree and join": no harassment or hate).

## App Store listing (paste into App Store Connect)

- **Name:** Dart Dine
- **Subtitle (28/30):** Who's at Foco, and what's on
- **Category:** Food & Drink; secondary Social Networking
- **Promotional text (141/170):** See which friends are at Foco before you walk in, and what's on the menu with your diet filters. Get an alert when a food you love is served.
- **Keywords (92/100):** `dartmouth,dining,menu,53 commons,foco,friends,allergens,vegan,vegetarian,gluten free,hanover`
- **Description:**

  > Dart Dine is the easiest way to eat with friends at '53 Commons (Foco).
  >
  > WHO'S AT FOCO
  > See which friends are inside right now, and who's heading over and when. Tap a friend to see when they got there and where they're sitting, and say you're coming. Walk in during a meal and your friends see you're there (automatic if you turn it on).
  >
  > WHAT'S ON
  > Every meal for the week by station, with desserts up top, ready before you open the app. Filter for vegan, vegetarian, gluten free, halal, or kosher, and hide foods with the allergens you avoid. Follow your favorite dishes and get an alert when they're served.
  >
  > PRIVATE BY DESIGN
  > Only Dartmouth students can join. Your location never leaves your phone: friends only see that you're at Foco. Block or report anyone, and delete your account anytime.
  >
  > Menus and allergen labels come from Dartmouth Dining. Labels can be incomplete, and peanuts and tree nuts aren't labeled; with a serious allergy, always confirm at the station.

- **What's New (version 1.1):**

  > A new look. Foco shows who's there at a glance: friends are pins in the room, and whoever's heading over waits at the door. Tap a friend to see when they got there and say you're coming. The menu loads ahead of time, has its own colors for desserts, and says when a dish isn't labeled for allergens. Meal plans and groups are gone, so the app does two things well. Also fixes the Late Night menu after midnight.

- **Age rating:** Yes to user-generated content (names and profile photos); No to messaging and chat (there is none) and everything else. Expect 13+.
- **App Privacy:** Email Address, Name, User ID, Photos, Other User Content (all App Functionality); Product Interaction (Analytics: daily feature counts). All linked to the user, none used for tracking. Location: not collected (it never leaves the phone). Open question in `docs/release-1.1/report.md`: whether a check-in ("at Foco") should be declared as Coarse Location.
- **Screenshots:** 6.9-inch iPhone, 1320 × 2868, from the simulator with the made-up demo students and a sample menu, taken during a meal: see `docs/release-1.1/report.md` for the folder.

## App Review notes (paste into App Review Information)

> Dart Dine is for Dartmouth College students: signing in normally emails a code to a @dartmouth.edu address. For review, type the NetID `focoreview` and the password in the sign-in fields of this form; it skips the emailed code. The menu works without signing in.
>
> To see the social side: the review account is friends with a student account. On the Foco tab, tap a friend's pin to see when they got there and tap "I'm coming". "I'm heading over" posts when you'll arrive (your pin waits at the door); in that same screen, "I'm already here" checks you in by hand during meal hours (7:30 AM–8:30 PM and 9:30 PM–1:30 AM, US Eastern).
>
> Location ("Always") is only used for optional automatic check-in: when the student walks into '53 Commons (Foco) during a meal, friends see they're there. The location itself never leaves the phone.
>
> User content is limited to names and profile photos of verified Dartmouth students, who agree to the community rules ("no harassment or hate") when they join. Report or block someone: open their page and tap ⋯. Reports go to support@dartdine.com and are reviewed within 24 hours; accounts that break the rules are removed. Delete account: Me → Settings → Delete my account.
>
> Menus and allergen labels come from Dartmouth Dining's public menu feed, with Dining's permission.
