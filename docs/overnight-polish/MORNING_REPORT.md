# Morning report: the overnight polish (Dec 26, 2026; updated Dec 27)

**Updated Dec 27, after your first look:** the meal slider is back to the ink thumb, and only the label changes, so
it stays readable while held. Holding a card lifts that card alone. The "Serving now · until 8:30 PM" line is gone.
Your page says "In 29 min", and the Friends sheet doesn't say "Friends" twice. Details are under "Every change".

## First

- **The backup worked.** `main` is unchanged at `d22e67e`, tagged `pre-polish-2026-12-26` and on GitHub.
- **Tonight's work is on the `overnight-polish` branch, pushed.** Nothing was merged, uploaded or deployed, and
  nothing touched production data or App Store Connect.
- **Safe to release? Yes, for TestFlight once it's merged, after your 10 minutes.** Every test passes on the
  current code (f8faf28): 29 unit, 35 UI (1 skipped: it needs a push sent by hand) and 200 API. The signed Release
  archive builds with no warnings, and the test-only code isn't in it. What only a real phone can show is how the
  glass reads under your finger and how the haptics feel. That's in the checklist below.

## Going back

- The saved version: https://github.com/ethantraister/dartdine/tree/pre-polish-2026-12-26
- Tonight's branch: https://github.com/ethantraister/dartdine/tree/overnight-polish
- Compare: https://github.com/ethantraister/dartdine/compare/pre-polish-2026-12-26...overnight-polish

```sh
cd ~/FoCoSocial
git switch main                      # the saved version: main never moved (d22e67e)
git switch overnight-polish          # tonight's work
git switch -c restore pre-polish-2026-12-26   # a fresh branch exactly at the saved version, if ever needed
```

If you like it: `git switch main && git merge --ff-only overnight-polish && git push`. It fast-forwards, since
`main` hasn't moved. Then archive in Xcode as usual.

## The five best improvements

### 1. The meal slider reads while you hold it (the one you asked for)

At rest it's the look you liked: an ink thumb with a white label. On iOS 26 the thumb is Liquid Glass: while your
finger is on it, it turns into a clear lens with no ink behind the label, and the white label vanished into it
(1.2:1). Now, while your finger is down, the picked label turns dark. It turns white again 50 ms after you lift,
as the lens darkens back into the thumb. It's still Apple's own glass control.

![Meal slider: held before, held after, and at rest](shots/meal-picker-before-after.jpg)

### 2. Holding a card lifts just that card

Holding a dish or dessert lifted the whole station's row, every card in it. Now only the card you're holding
lifts, with the same "Alert me when … is served".

![Holding a card, before and after](shots/long-press-before-after.jpg)

### 3. A dish card grows into its page

Dish and dessert cards give a little the moment your finger lands. Opening one zooms the card into the dish page
(Apple's zoom transition), and going back shrinks it into the card. With Reduce Motion, the press dims the card
instead of shrinking it. Frames from a screen recording, a tenth of a second apart (open on top, back below):

![Card zoom frames](shots/card-zoom-frames.jpg)

### 4. Your foods are called out

When a food you follow is on the meal on screen, the first line of the menu says so: "Chicken Parmesan is on, at
Ma Thayer's". It reads "is on now" while that meal is being served. The bell on a dish page fills and gives a small
ring when you follow a food.

![Following a food, and the menu calling it out](shots/your-foods.jpg)

### 5. Heading over opens on a time Foco is open

The sheet always opened on 30 minutes. Late in a meal that's a time Foco turns away: at 1:06 AM it said "Foco is
closed at 1:36 AM" and Post was refused. It now opens on 15 minutes when 30 would miss closing. It also remembers
the side you sat on last time, and signing out forgets it.

![Heading over, before and after](shots/heading-over-before-after.jpg)

### Also tonight

- **An empty room says so.** It reads "Quiet in here" while Foco's open and "Closed till breakfast" or "Closed till
  Late Night" when it isn't. Before, it was a silent box. ![Empty room](shots/empty-room.jpg)
- **Small iPhones:** the "I'm heading over" button used to sit under the tab bar on the SE. It now clears it, and
  so does the end of every page. ![SE, before and after](shots/small-iphone-before-after.jpg)
- **First launch:** the logo drops into place like a pin on Foco, and the name follows it in. It settles in under
  half a second, and the screen works the whole time. ![Logo drop frames](shots/logo-drop-frames.jpg)
- **Foco's line counts down** in a meal's last half hour ("Dinner · ends in 18 min").
- **"Everyone's at Foco"** replaces the count when every one of your friends (at least three) is inside.
- **Success taps** now play when you accept a friend request or add a food on Food alerts. These were the only
  good moments that had no haptic.

## The meal slider: cause, fix, measured contrast

- **Cause:** the picked label is drawn in the page color, made for the ink thumb. iOS 26 draws the thumb as Liquid
  Glass, and while you press it the glass becomes a clear lens without the ink, so the white label sat on clear
  glass over the light track. iOS keeps the picked color inside the lens and ignores the pressed-state colors (I
  tried them).
- **Fix (cf5a38a):** a small wrapper around Apple's segmented control (`Segments` in `Components.swift`) turns the
  picked label ink while a finger is down. It turns back 50 ms after the finger lifts. Recorded in 20 ms steps:
  switching back at once left a moment of white on clear glass, and waiting 250 ms left the label dark on the ink
  thumb. At rest it's `main`'s style exactly. The check-in sheet's "For about" picker uses it too.
  Last night's first fix (0370413: a white thumb with every label ink) was replaced, since you preferred the ink
  thumb.
- **How it was measured:** WCAG contrast, measured from screenshots and screen-recording frames of the simulator. The
  tool is in `tools/contrast.swift`: the background is the region's median color, and the text is the pixel 3% from
  the far end.

| Label | Before (`main`) | Now |
|---|---|---|
| Light, finger held on Late Night (the bug) | **1.2:1** | **12.4:1** |
| Dark, finger held on Late Night | **1.3:1** | **12.3:1** |
| Light, picked, at rest | 15.3:1 | 15.3:1 |
| Light, not picked | 13.2:1 | 13.2:1 |
| Dark, picked, at rest | 15.9:1 | 15.7:1 |
| Dark, not picked | 12.2:1 | 12.2:1 |

At rest nothing changed: the 15.9 vs 15.7 is the same style measured on two runs. I didn't re-measure this version
with Increase Contrast and Reduce Transparency on, so that's on the checklist.

**Other glass, checked:** the toolbar buttons pass (6.6:1 light, 6.4:1 dark), the green buttons in the ⋯ list pass
(4.8:1), and every white label the app draws itself sits on a solid fill. The tab bar is drawn by the system. One
fails: the red "Block" in the ⋯ list, at 2.5:1. It's Apple's destructive color in Apple's own action list, so apps
can't recolor it, and Increase Contrast darkens it. It's on the checklist below.

## Every change

| Commit | Change | How it was tested |
|---|---|---|
| cf5a38a | Meal slider: ink thumb back, label dark while held (replaces 0370413) | `MealPickerTests.testSlidingAlongTheMealPicker` (light and dark), recordings measured frame by frame |
| bae7f9b | Holding a card lifts that card alone | New `ReleaseAuditTests.testHoldingACardOffersItsAlert` (a dish and a dessert, follows from the menu), screenshots |
| 3f3daa2 | Removed the "Serving now · until 8:30 PM" line (3fddde5, 9057d04, and the menu half of fb85799) | `MealTimesTests.testWhetherAMealIsBeingServed`; `testDietLineUnderTheMealPicker` |
| aa95206 | Your page: "Heading to Foco · In 29 min" | New `FocoTextTests.testProfileStatus` |
| f8faf28 | Friends sheet: "Friends" once | Light and dark tours, `testSocialTour` |
| 6eca917 | Cards give a little when pressed | Recorded; tours pass |
| 5d61955 | Card grows into its dish page | Recorded frame by frame, opening and going back; tours pass |
| 8468957 | Followed foods called out; bell fills and rings | `MenuLogicTests.testYourFoodsLine`, `ReleaseAuditTests.testAFoodYouFollowIsCalledOut` |
| 09778ed | Empty room says so | `FocoTextTests.testEmptyRoom`; seen on the Pro Max and SE |
| d1d3e36 | SE: pages and the heading-over button clear the tab bar | SE screenshots before and after; SE tours pass |
| 6a9be04 | Heading over opens on a time Foco is open | `FocoTextTests.testHeadingOverPicksATimeFocoIsOpen`; seen at 1:08 AM |
| 9da893f | Heading over remembers your side | `testSocialTour` and the heading-over tests |
| 4f79a9e | Signing out forgets that side | `FocoTextTests.testSigningOutForgetsYourSide`; `testSignOutSticks` |
| 2ffaa46 | Logo drops in on first launch | Recorded, frames every 0.1 s; `testFullTour` |
| bcb7bb3 | "Everyone's at Foco" | `FocoTextTests.testFocoTitle` |
| 57dc71c | "is on now" for a followed food being served | `MenuLogicTests.testYourFoodsLine` |
| 2f30a92 | Success taps: accepting a friend, adding a food alert | `testSocialTour`, `testFullTour` (the simulator can't play haptics: on the checklist) |
| fb85799 | Foco's line counts down a meal's last half hour | `FocoTextTests.testFocoStatusCountsDownTheLastHalfHour` |
| fde671e | Meal-switch fade: tried, recorded, removed | Frames showed two times on top of each other mid-fade |

Notes and logs: `PROGRESS.md`, `DECISIONS.md` (every call I made on my own), `RESEARCH.md`, `IDEAS.md`. Where one working copy held two
changes, I split them into separate commits. Each pair was built and tested together, so the first commit of a pair
(6eca917, 09778ed, 6a9be04, bcb7bb3) wasn't built on its own.

## Tests: baseline and final

| | Baseline (the saved version) | Overnight final (4f79a9e) | Now (f8faf28, clean build) |
|---|---|---|---|
| Unit tests | 22 / 22 | 28 / 28 | 29 / 29 |
| UI tests | 33: 31 passed, 2 skipped | 36: 34 passed, 2 skipped | 36: 35 passed, 1 skipped |
| API and privacy tests | 200 / 200 | 200 / 200 | 200 / 200 |
| Release build | not run | Archive succeeds, signed, not uploaded | Archive succeeds, signed, not uploaded |
| Compiler warnings | 0 | 0 | 0 |

The skips: the push-tap test needs a push sent by hand, every time. The auto check-in test only runs while Foco is
serving: it was skipped at night and ran and passed at lunch. Every run also logs the same runtime layout warning
in the two design tours (B10).

Every run was on the iPhone 17 Pro Max simulator (iOS 26.5), from a clean build. On the iPhone SE, the current code passes the light and dark tours, large text, the slider test and the
held-card test (5 of 5).

**Before you upload:** set the build to 18 (Xcode → target FoCo → General → Build), as `docs/release-1.1/report.md`
says. Build 17 is already in App Store Connect.

## Still open

- **Hours are the regular term's (A5, from before tonight).** During breaks Dining runs shorter hours, and the app
  can't know, so Foco's line ("Dinner · until 8:30 PM") can be wrong then, as before. A real fix needs hours from
  Dining, which the menu feed doesn't carry.
- **The red "Block" in the ⋯ list is 2.5:1** (Apple's color, can't be changed). Check it on your phone.
- **iPhone Duo (B11)** and **the photo-viewer layout warning (B10)**, both from the Dec 25 audit, are unchanged.
- **Seen only in tests, not on screen:** Foco's last-half-hour countdown. It's covered by unit tests, and it's on
  the checklist.
- **Haptics can't be felt in the simulator.** Every haptic is on the checklist.

## Ideas not built

From `IDEAS.md`. Rejected:

- Themes, a time-of-day tint, sounds, swiping the menu sideways (sideways already changes tabs), eating streaks,
  calorie goals, and "station open" labels (Dining's feed doesn't say).
- A fade when changing meal or day: tried and removed (DECISIONS 7).
- Warmer copy for errors and placeholder cards while loading: the current copy is short and says what to do, and
  saved menus mean loading is rare (DECISIONS 8).

Later, if you want them:

- Rating a dish (needs the backend).
- "Popular now" from check-ins (needs the backend, and consent).
- Pins dropping into the room once a day.
- Tap Foco's line for the day's hours.
- A note on big Dartmouth days.
- "Up to date" after pulling to refresh.
- A bigger photo in a friend's bubble.
- Alternate icons (need real artwork).
- Saying Late Night after midnight is still last night's.

## 10 minutes on your iPhone

Install a debug build from Xcode, or wait for the next TestFlight build.

1. **Meal slider, light mode (2 min).** At rest, the picked meal should be white on the ink thumb. Put a finger on
   it, slide slowly to Late Night, and hold: the label under your finger should stay dark and readable the whole
   way. Then lift: it should go back to white on ink with no flash. Switch to dark mode and do it again.
2. **With accessibility on (1 min).** In Settings → Accessibility → Display & Text Size, turn on Increase Contrast
   and Reduce Transparency, slide once more, then turn them off.
3. **Cards (1 min).** Touch a dish card: it should sink slightly the instant you touch it. Keep holding: only that
   card should lift, with "Alert me when … is served". Tap one: it
   should grow smoothly into its page, with no flash or jump. Swipe back from the left edge: it should shrink back
   into its card. Try it while the list is still scrolling.
4. **Haptics (2 min).**
   - Change day and meal: a light tick each time.
   - Turn on "Alert me when it's served" on a dish: a success tap, and the bell fills and rings.
   - Add a food on Food alerts: a success tap.
   - Accept a friend request: a success tap.
   - Post "I'm heading over": a success tap.
   - Press the big green button: a firm tap.
5. **Reduce Motion (1 min).** In Settings → Accessibility → Motion, turn on Reduce Motion. Pressing a card should
   dim it rather than shrink it, the bell shouldn't ring, and the first-launch logo fades in without dropping. Then
   turn it off.
6. **Foco (1 min).** If no friends are in, the room should say "Quiet in here" or "Closed till…". Open "I'm heading
   over" in the last half hour of a meal: it should open on 15 minutes, and Foco's line should count down.
   Post with a side, then open it again: the side should be picked for you.
7. **First launch (1 min).** Delete the app and install it again. The logo should drop in on the welcome screen,
   and Continue should work right away.
8. **The ⋯ list's red Block (30 s).** On a friend's page, tap ⋯. Is "Block" easy enough to read in light mode?
