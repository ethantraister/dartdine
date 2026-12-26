# Research for the overnight polish

What I looked at, what I took from it, and how it applies to Dart Dine. Links at the end of each part.

## Krillion: why it feels good

Krillion is a free daily trivia game: seven prompts a day, everyone gets the same ones, and a rare but valid answer
scores more than an obvious one (rarity tiers from 10 to 100 points). At the end you see how deep you dove, and you
can share it. The voice is playful and short ("Dive in", "one in a krillion").

The principles, without the ocean theme, pixel art or colors:

| Krillion | Principle | For Dart Dine |
|---|---|---|
| One daily dive, the same for everyone | **One strong central idea** | Already there: who's at Foco, and what's on. Every screen should answer "what's good now, where, is it open" before anything else. |
| One prompt at a time, a timer | **Instant clarity** | The menu didn't say whether the meal on screen is being served. Foco did. Put the answer on the menu too. |
| How deep you dove | **Visible progress** | A meal has a clock: "Serving now · until 8:30 PM" is the progress a hungry student cares about. No streaks or scores: they'd be eating pressure. |
| Rare answers score more; the result screen | **Satisfying payoffs** | Following a food should feel like something, and the day it's on should be noticed ("Steak is on today"). |
| Puns, a personal indie voice | **Personality** | Warm, short copy in the quiet moments: an empty room, a closed hall, nothing posted. Never in the way of hours or allergens. |

- [Krillion](https://krillion.io) · [beebom guide](https://beebom.com/puzzle/krillion/) · [MobileSyrup](https://mobilesyrup.com/2026/11/30/trivia-game-krillion-dive-deep-rare-answers)

## Apple: motion, haptics, Liquid Glass, accessibility

- **Haptics** complement what's on screen, never replace it; keep them short and tied to discrete events; use the
  system patterns (selection, success, impact) for their documented meanings; people can turn them off. → Dart Dine
  already ticks on changing day or meal, taps on heading over, and succeeds on following a food. Add nothing that
  buzzes for decoration.
- **Motion** must never be the only way something is shown. Under Reduce Motion, decorative motion stops and
  meaningful motion becomes a fade; tighten springs; avoid x/y/z travel and blur. → Every new animation here has a
  Reduce Motion version (a fade or nothing).
- **Liquid Glass** is for controls, not content; don't stack glass on glass; use the regular (frosted) variant where
  text is dense; Reduce Transparency frosts it and Increase Contrast adds borders on their own. Text on glass needs
  real contrast. → The meal slider's picked label was drawn assuming an ink thumb that glass removes mid-drag
  (fixed). Keep glass to system controls.
- **Springs** can start with the gesture's velocity, so they feel continuous and interruptible. Community practice:
  press-in scale around 0.96–0.98, acknowledgement within ~100 ms, micro-interactions 150–250 ms.

- [Playing haptics](https://developer.apple.com/design/human-interface-guidelines/playing-haptics) ·
  [Motion](https://developer.apple.com/design/human-interface-guidelines/motion) ·
  [Materials](https://developer.apple.com/design/human-interface-guidelines/materials) ·
  [Meet Liquid Glass (WWDC25)](https://developer.apple.com/videos/play/wwdc2025/219/) ·
  [Reduced Motion criteria](https://developer.apple.com/help/app-store-connect/manage-app-accessibility/reduced-motion-evaluation-criteria/) ·
  [Animate with springs (WWDC23)](https://developer.apple.com/videos/play/wwdc2023/10158/)

## Apps known for delight

- **2025 Apple Design Awards, Delight and Fun:** CapWords (a real-world sound on each flash card, a small detail
  that makes words stick) and Balatro. **Interaction:** DREDGE (seamless, nothing in the way).
  → Delight comes from one fitting detail repeated well, not many effects. For Dart Dine: the card that grows into
  its dish page, the bell that answers when you follow a food.
- [2025 winners](https://developer.apple.com/design/awards/2025/) ·
  [Apple Newsroom](https://www.apple.com/newsroom/2025/06/apple-unveils-winners-and-finalists-of-the-2025-apple-design-awards/)

## What students say about dining apps

- **Nutrislice** (what Dartmouth's feed runs on): slow to load, menus that change or don't match, can't see ahead,
  interface not friendly for people with restrictions; liked: clear visuals, ingredients for every dish.
- **Dine On Campus**: 2.4 / 5; useful for hours, but buggy and slow.
  → Speed and trust beat features: the menu fetched ahead and kept for 12 hours (done Dec 25), hours right on the
  menu, allergen gaps never looking safe (done), and a week ahead (done).
- [Nutrislice reviews](https://justuseapp.com/en/app/567183091/nutrislice/reviews) ·
  [G2](https://www.g2.com/products/nutrislice/reviews) ·
  [Dine On Campus](https://apps.apple.com/us/app/dine-on-campus/id1170602720)
