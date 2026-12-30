# Final audit: progress

Branch `final-audit` in `~/FoCoSocial`, from `build-20` at `4ca0d9b` (tagged `pre-final-audit`, local only).
To resume: read this file, then `DECISIONS.md` and `AUDIT.md`, and continue from the first unchecked step.
Hard limits: no push, merge, deploy, upload, App Store Connect or production changes.

## Steps

- [x] 1a. Starting point: `build-20` (= main/build 19 + new icon + no swipe for alerts), every branch merged into it
      (overnight-polish, widget, build-19); clean tree; tagged `pre-final-audit`; working on `final-audit`
- [x] 1b. Baseline (ran, 29–30 Dec, at `pre-final-audit` 4ca0d9b, clean build, DD-ProMax iOS 26.5): unit 31/31; UI 34
      passed, 2 skipped (opt-in: NotificationTapTests needs a push sent by hand, testAutoCheckIn a simulated location),
      0 failed, 26 min. Warnings: SwiftUI "Invalid frame dimension (negative or non-finite)" in the design tour (F18),
      AppIntents metadata note. API/privacy tests 203/203 (run after migration 021 was applied locally).
- [ ] 2. Read every first-party file (AUDIT.md checklist), map features, list findings
- [x] 3. Break things: all done (FINAL_REPORT §7): walks 30 min x2 (seeds 20261230, 777), open/close x100, memory,
      TSan 37/37, ASan 38/38, load test, live read-only probes, secrets, iPad, Increase Contrast, AX text.
- [x] 4. Fix: F1 F2 F5 F8 F9 F10 F12 F18 + build 20, one commit each
- [~] 5. Retest: final suite #1 from clean at 4048d0e: 70/73, 2 skipped, 1 flake (PagerTests.testSwipeBetweenTabs
      under load; 12/12 PagerTests on two reruns). Release archive + local export: succeeded, 0 warnings. Final
      suite #2 from clean at 8c6abe4 started 01:46 (fa-final2).
- [x] 6. App Review check: guidelines and upcoming requirements read online; App Store Connect read (empty); docs/app-store.md
- [~] 7. FINAL_REPORT.md: written; final suite #2 and the commit to fill in

## Test setup

- Local server: `~/FoCoSocial-devtools/venv/bin/python backend/local/dev_server.py` from `~/FoCoSocial` (running).
  API tests: `~/FoCoSocial-devtools/venv/bin/python backend/local/test_api.py <server log>`.
- UI tests: `zsh $CLAUDE_JOB_DIR/tmp/uitest-redesign.sh <sim> <label> [-only-testing:…]` under `caffeinate -i`.
  Logs `$CLAUDE_JOB_DIR/tmp/uitest-<label>.log`, screenshots `shots-<label>`.
- Simulators: DD-ProMax iOS 26.5 `744F5470-…`, DD-SE `9B1CB4D4-…`. Don't use `EE6FD4BF-…` or `529B9580-…` (Ethan's).
