# Dart Dine on the App Store

Everything to paste into App Store Connect, as of the final audit (30 Dec 2026). Where each field is, and the order
to do it in: `docs/final-audit/FINAL_REPORT.md`, "What you do before submitting".

App Store Connect was empty when checked on 30 Dec (version 1.0, no build, no text, no screenshots, privacy and age
rating not started). The builds are version 1.1, so the version there has to become 1.1 first.

## App Information

- **Name:** Dart Dine
- **Subtitle (28/30):** Who's at Foco, and what's on
- **Category:** Food & Drink; secondary Social Networking
- **Content rights:** the app shows third-party content (Dartmouth Dining's public menu, through Nutrislice). Answer
  "Yes, it contains third-party content", and tick "I have the necessary rights": Dartmouth Dining gave permission
  (Ethan, 31 Dec 2026). Keep their written OK handy in case App Review asks for it (Guideline 5.2.2).

## Version 1.1 (App Store tab)

- **Version:** 1.1 (it says 1.0; the builds are 1.1)
- **Promotional text (141/170):** See which friends are at Foco before you walk in, and what's on the menu with your diet filters. Get an alert when a food you love is served.
- **Keywords (92/100):** `dartmouth,dining,menu,53 commons,foco,friends,allergens,vegan,vegetarian,gluten free,hanover`
- **Support URL:** https://dartdine.com/support
- **Marketing URL:** https://dartdine.com
- **Copyright:** 2026 Ethan Traister
- **Description:**

  > Dart Dine shows what's on at '53 Commons (Foco), and which friends are eating there.
  >
  > DART: WHO'S AT FOCO
  > See which friends are at Foco right now, and who's heading over and when. Say when you'll be there, or tap a friend and say you're coming. Turn on automatic check-in and you show up when you walk in during a meal. The bell next to each friend decides whose plans notify you; only you see it.
  >
  > DINE: WHAT'S ON
  > Every meal for the week, station by station, in the order you rank them. Filter for vegan, vegetarian, gluten free, halal, or kosher, and hide the allergens you avoid. Follow a food and get an alert when it's served. The menu works without an account.
  >
  > PRIVATE BY DESIGN
  > Only Dartmouth students can join. Your location never leaves your phone: friends only see that you're at Foco. Block or report anyone, and delete your account anytime.
  >
  > Menus and allergen labels come from Dartmouth Dining's public menu. Tree nuts aren't labeled and labels can be incomplete; with a serious allergy, always confirm at the station.
  >
  > Dart Dine is made by a Dartmouth student. It isn't affiliated with or endorsed by Dartmouth College.

- **Screenshots (6.9-inch iPhone, 1320 × 2868):** `docs/final-audit/screenshots/`, in order. Taken on 30 Dec from the
  iPhone 17 Pro Max simulator: the live Dining menu, and the local test server's made-up students for the Foco page.
- **Build:** 1.1 (20), once it's uploaded.

## App Review Information

- **Sign-in required:** yes. User name `focoreview`, and the review account's password (yours; not in this repo).
- **Contact:** your name, phone, and email.
- **Notes (paste):**

  > Dart Dine is for Dartmouth College students. Signing in normally emails a code to a @dartmouth.edu address. For review, type the NetID focoreview in the sign-in screen: a password field appears in place of the emailed code. The menu works without signing in.
  >
  > The app has two pages, swiped between or chosen in the bottom bar: Dart (friends at Foco, the '53 Commons dining hall) and Dine (the menu). Your photo at the top left opens Me: your profile, diet, notifications, and Settings.
  >
  > Dart: the review account has a friend. "I'm heading over" posts when you'll get to Foco; your friends see it and can say they're coming. With automatic check-in off, "I'm already here" in that same screen checks you in by hand during meal hours (7:30 AM–8:30 PM and 9:30 PM–1:30 AM, US Eastern), and "Turn on auto check-in" sits under the button. Tap a friend to see when they got there; tap them again for their page. In Friends, the bell beside each friend turns their notifications on or off.
  >
  > Location ("Always") is only for optional automatic check-in: when a student walks into '53 Commons during a meal, friends see that they're there. The location itself never leaves the phone.
  >
  > Dartmouth is on winter break until January 4. Dining has posted breakfast, lunch, and dinner menus through the break; Late Night isn't served until classes start, so its menu is empty.
  >
  > User content is limited to names and profile photos of Dartmouth students, who agree to the community rules ("no harassment or hate") when they join ("Agree and join"). To report or block someone, open their page and tap ⋯. Reports go to support@dartdine.com and are reviewed within 24 hours; accounts that break the rules are removed. Delete account: Me → Settings → Delete my account.
  >
  > Menus and allergen labels come from Dartmouth Dining's public menu feed (Nutrislice), used with Dartmouth Dining's permission.

## App Privacy (Get Started)

Data is collected; none of it is used for tracking. Everything below is **linked to the user**.

| Data type | Purpose | Why |
|---|---|---|
| Contact Info → Email Address | App Functionality | sign-in with your @dartmouth.edu address |
| Contact Info → Name | App Functionality | your profile |
| Identifiers → User ID | App Functionality | your account |
| User Content → Photos or Videos | App Functionality | profile photo |
| User Content → Other User Content | App Functionality | friends, check-ins, heading over |
| Location → Coarse Location | App Functionality | a check-in says you're at Foco (the coordinates stay on the phone) |
| Usage Data → Product Interaction | Analytics | which features were used on which day |

Not collected: precise location, contacts, health, financial info, browsing or search history, diagnostics, device
ID, purchases. Privacy Policy URL: https://dartdine.com/privacy

## Age Rating (Set Up Age Ratings)

- Parental controls: no. Age assurance: no.
- Unrestricted web access: no. Advertising: no. Messaging and chat: no.
- User-generated content: **yes** (names and profile photos). Social media: **yes** (friends, profiles).
- Shared location: **yes** (friends see that you're at Foco).
- Every mature, medical, sexual, violence, and chance-based question: none.
