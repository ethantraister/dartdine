# Overnight polish: progress

Branch `overnight-polish` in `~/FoCoSocial`, from `main` at `d22e67e` (tagged `pre-polish-2026-12-26`, on GitHub).
How to resume: read this file and `DECISIONS.md`, then continue from the first unchecked step. Push only this branch.

## Steps

- [x] 1. Save the current version: secrets scan clean (only the two public anon keys), `.wrangler/` ignored,
      `main` and tag `pre-polish-2026-12-26` pushed and matching GitHub (d22e67e)
- [x] 2. Baseline: the 00:05 full run on 347d13e (22 unit, 31 + 2 skipped UI, 200 API); every screen light and dark
      looked at; bugs logged (DECISIONS 6: a menu wait that turned out to be Dining's speed)
- [x] 3. Meal slider: fixed in 0370413, measured 1.2:1 → 12.4:1 with a finger on it; other glass checked
- [x] 4. Research (RESEARCH.md)
- [x] 5. Ideas, scored (IDEAS.md): building 2–10 first
- [x] 6. Build rounds (one commit each)
      Round 1: meal status line (3fddde5), card press (6eca917), card-to-page zoom (5d61955), followed foods +
      bell (8468957), empty room (09778ed), SE tab bar clearance (d1d3e36).
      Round 2 (after walking the app again, light and dark): heading over opens on a time Foco is open (6a9be04),
      remembers your side (9da893f); meal-switch fade tried and removed (fde671e, DECISIONS 7); first-launch logo
      drop (2ffaa46); "Everyone's at Foco" (bcb7bb3); "is on now" (57dc71c).
      Round 3 (the SE, light, dark, large text): success taps on accepting a friend and adding a food alert
      (2f30a92); the last half hour of a meal counts down (fb85799). Search already lists soonest first (idea 24);
      the SE's day strip is big enough (idea 30).
- [x] 7. Final, on 4f79a9e from a clean build: 28/28 unit, 34 UI + 2 skipped (the baseline's two), 200/200 API,
      SE tours 6/6, Release archive succeeds (0 warnings); every screen looked at in light and dark. Late fixes found
      while writing the report: no meal times for a meal Dining hasn't posted (9057d04), signing out forgets your
      side (4f79a9e). Report: MORNING_REPORT.md

## Test setup

- Test server: `~/FoCoSocial-devtools/venv/bin/python backend/local/dev_server.py` from `~/FoCoSocial` (running).
- UI tests: the job's `uitest-redesign.sh <simulator> <label> [-only-testing:…]`, wrapped in `caffeinate -i` (the
  Mac sleeps otherwise). iPhone 17 Pro Max iOS 26.5 `744F5470-…`, iPhone SE `9B1CB4D4-…`.
- Don't use the iPhone 17 iOS 26.5 (`EE6FD4BF-…`, Ethan's demo) or the iPhone 17 iOS 27.2 (`529B9580-…`, Ethan's
  live-server copy).
