# Release audit progress

Branch `release-audit` in the worktree `~/FoCoSocial-redesign`, cut from `redesign` at `73a71bf` (the most current work: the redesign, the Nutrislice address fix, the dessert colors). Nothing is pushed, merged, uploaded or deployed.

How to resume: read this file, `DECISIONS.md` and `AUDIT.md`, then continue from the first unchecked step.

## Steps

- [x] Orient: docs, branches (nothing uncommitted anywhere; every other branch is already in `redesign`), November audit
- [x] Baseline: clean build, API tests, full UI suite (results below)
- [ ] Audit every feature in AUDIT.md
- [ ] Fix blockers, high, medium (one commit each, with a test where it's logic)
- [ ] Final: clean build, full suite, Release build, re-walk flows, before/after screenshots
- [ ] Release readiness and RELEASE_REPORT.md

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
