# Morning report: the overnight polish (Dec 26, 2026)

## First

- **The backup worked.** `main` is unchanged at `d22e67e`, tagged `pre-polish-2026-12-26` and on GitHub.
- **Tonight's work is on the `overnight-polish` branch, pushed.** Nothing was merged, uploaded or deployed, and
  nothing touched production data or App Store Connect.
- **Safe to release? Yes, for TestFlight, once it's merged.** Every test passes on the final code: 28 unit, 34 UI
  (the same 2 skips as before) and 200 API. The signed Release archive builds with no warnings, and the test-only
  code isn't in it. Two things only a real phone can show are how the glass reads under your finger and how the
  haptics feel. Do the 10-minute check below on your own phone before the build goes to the public link.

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

### 1. The meal slider reads while you slide it (the one you asked for)

The picked label was drawn in the page color on an ink thumb. On iOS 26 the thumb is Liquid Glass: while your finger
is on it, it turns into a clear lens and the ink isn't drawn. That left the label white on clear glass in light mode
(1.2:1), and near-black on dark glass in dark mode. Every label is now ink, the picked one semibold on a white thumb.
In dark mode the thumb is a step lighter than the cards. It's still Apple's own glass control.

![Meal slider, before and after](shots/meal-picker-before-after.jpg)

### 2. The menu says whether the meal is on

A line under the meal picker reads "Serving now · until 8:30 PM" with Foco's marigold dot. Otherwise it shows
"Starts at 4:00 PM", "Ended at 4:00 PM", or a meal's hours on another day. In a meal's last 30 minutes it counts
down ("Serving now · ends in 18 min"), and so does Foco's line ("Dinner · ends in 18 min"). It only shows once
Dining has posted that meal, so over a break it can't say a closed meal is on.

![Menu, before and after](shots/meal-status-before-after.jpg)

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
- **"Everyone's at Foco"** replaces the count when every one of your friends (at least three) is inside.
- **Success taps** now play when you accept a friend request or add a food on Food alerts. These were the only
  good moments that had no haptic.

## The meal slider: cause, fix, measured contrast

- **Cause:** a global style in `Theme.apply()` set the segmented control's thumb to ink and the picked label to the
  page color. iOS 26 draws the thumb as Liquid Glass, and while you press it the glass becomes a clear lens without
  the ink. The label was then drawn in nearly the color of what was behind it.
- **Fix (0370413):** every label is ink, the picked one semibold. The thumb is white in light mode and `#33433C` in
  dark mode. The same fix covers the check-in sheet's duration picker, the only other segmented control.
- **How it was measured:** WCAG contrast, measured from screenshots and screen-recording frames of the simulator. The
  tool is in `tools/contrast.swift`: the background is the region's median color, and the text is the pixel 3% from
  the far end.

| Label | Before | After |
|---|---|---|
| Light, finger held on Late Night (the bug) | **1.2:1** | **12.4:1** |
| Dark, finger held on Late Night | **1.3:1** | **12.3:1** |
| Light, picked, at rest | 15.3:1 | 16.7:1 |
| Light, not picked | 13.2:1 | 13.2:1 |
| Dark, picked, at rest | 15.9:1 | 9.2:1 |
| Dark, not picked | 12.2:1 | 12.2:1 |
| Increase Contrast and Reduce Transparency on, light and dark | not measured | 11.0–16.8:1 |

Every label in every state is at least 9.2:1, twice the 4.5:1 target. The dark-mode picked label dropped from 15.9
to 9.2 because the thumb is now lighter than the track, so you can see which meal is picked.

**Other glass, checked:** the toolbar buttons pass (6.6:1 light, 6.4:1 dark), the green buttons in the ⋯ list pass
(4.8:1), and every white label the app draws itself sits on a solid fill. The tab bar is drawn by the system. One
fails: the red "Block" in the ⋯ list, at 2.5:1. It's Apple's destructive color in Apple's own action list, so apps
can't recolor it, and Increase Contrast darkens it. It's on the checklist below.

## Every change

| Commit | Change | How it was tested |
|---|---|---|
| 0370413 | Meal slider readable while sliding | New `MealPickerTests.testSlidingAlongTheMealPicker` (light and dark), screen recordings measured frame by frame, Increase Contrast and Reduce Transparency |
| 3fddde5 | Menu says whether the meal is on | `MealTimesTests.testTheMenuSaysWhetherAMealIsOn`; `testDietLineUnderTheMealPicker` (the diet line stays right under the picker) |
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
| fb85799 | The last half hour of a meal counts down | `MealTimesTests`, `FocoTextTests.testFocoStatusCountsDownTheLastHalfHour` |
| 9057d04 | No meal times for a meal Dining hasn't posted | New `MealPickerTests.testNoMealTimesWhenNothingIsPosted`: fails without the change, passes with it |
| fde671e | Meal-switch fade: tried, recorded, removed | Frames showed two times on top of each other mid-fade |

Notes and logs: `PROGRESS.md`, `DECISIONS.md` (every call I made on my own), `RESEARCH.md`, `IDEAS.md`. Where one working copy held two
changes, I split them into separate commits. Each pair was built and tested together, so the first commit of a pair
(6eca917, 09778ed, 6a9be04, bcb7bb3) wasn't built on its own.

## Tests: baseline and final

| | Baseline (the saved version) | Final (4f79a9e, clean build) |
|---|---|---|
| Unit tests | 22 / 22 | 28 / 28 (6 new) |
| UI tests | 33: 31 passed, 2 skipped | 36: 34 passed, 2 skipped (3 new) |
| API and privacy tests | 200 / 200 | 200 / 200 |
| Release build | not run tonight | Archive succeeds: 1.1 (17), signed, not uploaded. The sample menu and test switches aren't in the binary |
| Compiler warnings | 0 | 0 |

The two skips are the same in both runs. One test only runs while Foco is serving, and the other needs a push sent
by hand. Both runs also log the same runtime layout warning in
the two design tours (B10).

The final run was on the iPhone 17 Pro Max simulator (iOS 26.5), from a clean build, 01:44–02:12. On the iPhone SE,
the final code also passes the light and dark design tours, large text, the friend bubble at large text, and both
meal-picker tests (6 of 6). Every screen of the final run was looked at in light and dark mode.

**Before you upload:** set the build to 18 (Xcode → target FoCo → General → Build), as `docs/release-1.1/report.md`
says. Build 17 is already in App Store Connect.

## Still open

- **Hours are the regular term's (A5, from before tonight).** During breaks Dining runs shorter hours, and the app
  can't know. Tonight's menu line only shows once Dining has posted that meal, but a posted meal on a shorter
  break day could still say "Serving now" after it closes. The same is true of Foco's line, as before. A real fix
  needs hours from Dining, which the menu feed doesn't carry.
- **The red "Block" in the ⋯ list is 2.5:1** (Apple's color, can't be changed). Check it on your phone.
- **iPhone Duo (B11)** and **the photo-viewer layout warning (B10)**, both from the Dec 25 audit, are unchanged.
- **Seen only in tests, not on screen:** the last-half-hour countdown. No meal was in its last half hour after it
  was built, so it's covered by unit tests only. It's on the checklist.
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

1. **Meal slider, light mode (2 min).** Put a finger on Breakfast, slide slowly to Late Night, and hold. The label
   under your finger should stay dark and readable the whole way. Switch to dark mode and do it again.
2. **With accessibility on (1 min).** In Settings → Accessibility → Display & Text Size, turn on Increase Contrast
   and Reduce Transparency, slide once more, then turn them off.
3. **Cards (1 min).** Press and hold a dish card: it should sink slightly the instant you touch it. Tap one: it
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
   over" in the last half hour of a meal: it should open on 15 minutes, and both status lines should count down.
   Post with a side, then open it again: the side should be picked for you.
7. **First launch (1 min).** Delete the app and install it again. The logo should drop in on the welcome screen,
   and Continue should work right away.
8. **The ⋯ list's red Block (30 s).** On a friend's page, tap ⋯. Is "Block" easy enough to read in light mode?
