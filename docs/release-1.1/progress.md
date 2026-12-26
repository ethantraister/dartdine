# Release audit progress

Branch `release-audit` in the worktree `~/FoCoSocial-redesign`, cut from `redesign` at `73a71bf` (the most current work: the redesign, the Nutrislice address fix, the dessert colors). Nothing is pushed, merged, uploaded or deployed.

How to resume: read this file, `docs/release-1.1/decisions.md` and `docs/release-1.1/audit.md`, then continue from the first unchecked step.

## Steps

- [x] Orient: docs, branches (nothing uncommitted anywhere; every other branch is already in `redesign`), November audit
- [x] Baseline: clean build, API tests, full UI suite (results below)
- [x] Audit every feature in `docs/release-1.1/audit.md`
- [x] Fix blockers, high, medium (one commit each, with a test where it's logic): A1, A2, A3, A4, A8 (drafts), A11, and A7 (low, quick)
- [x] Final: clean build, full suite, Release build, re-walk flows, before/after screenshots
- [x] Release readiness and `docs/release-1.1/report.md`

## Test setup

- Local test server: `~/FoCoSocial-devtools/venv/bin/python backend/local/dev_server.py` (VERBOSE=1, log in the job's tmp folder). Same backend code as this branch.
- UI tests: `zsh <job tmp>/uitest-redesign.sh <simulator> <label> [-only-testing:…]`, iPhone 17 on iOS 26.5 (`EE6FD4BF-EF0D-4DF7-B1AF-616FF7BB7CB2`).
- API tests: `~/FoCoSocial-devtools/venv/bin/python backend/local/test_api.py <server log>`.

## Baseline (before any change)

Run on `73a71bf`, Dec 25 01:30–01:57 ET, iPhone 17 / iOS 26.5:
- Clean Debug build: succeeds, 13 warnings (Swift concurrency, pre-iOS 26 tab bar lens).
- API and privacy rules: **200 / 200 pass**.
- UI suite: **29 tests: 25 passed, 4 skipped, 0 failed.** Skipped by design: the two design-tour tests (screenshots on request), the notification-tap test (needs pushes sent from outside), automatic check-in (needs a meal to be on; it passed at 15:35 on Dec 24).
- Screenshots: job tmp `baseline-shots/`.

## Final (after the fixes)

Run on `0aa7bf0`, Dec 25 02:33–02:55 ET, iPhone 17 / iOS 26.5, from a clean build (`build/` deleted first):
- Clean Debug build: succeeds, **0 Swift warnings**.
- Unit tests (new target): **16 / 16 pass**.
- UI suite: **32 tests: 28 passed, 4 skipped, 0 failed** (the same four skipped by design; three new tests).
- API and privacy rules: **200 / 200 pass**.
- Run separately: the notification-tap test passed with pushes sent by `xcrun simctl push`; iPhone SE and Pro Max
  runs (see `docs/release-1.1/report.md`).
- Release: a signed archive (`xcodebuild archive`, kept in the job's tmp folder, not uploaded) succeeds.

## After Ethan's design changes (Dec 25 evening)

Run on `d673f18` (main), 18:46–19:15 ET, iPhone 17 Pro Max / iOS 26.5, clean build, Mac kept awake:
- Unit tests **21 / 21**; UI tests **33: 32 passed, 1 skipped** (notification tap), 0 failed; automatic check-in ran
  (dinner) and passed. API and privacy rules **200 / 200**. Signed Release archive: builds, 0 warnings, iOS 26.0.
