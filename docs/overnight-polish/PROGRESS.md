# Overnight polish: progress

Branch `overnight-polish` in `~/FoCoSocial`, from `main` at `d22e67e` (tagged `pre-polish-2026-12-26`, on GitHub).
How to resume: read this file and `DECISIONS.md`, then continue from the first unchecked step. Push only this branch.

## Steps

- [x] 1. Save the current version: secrets scan clean (only the two public anon keys), `.wrangler/` ignored,
      `main` and tag `pre-polish-2026-12-26` pushed and matching GitHub (d22e67e)
- [ ] 2. Baseline tests, every feature in the simulator, light and dark screenshots, bug log
- [ ] 3. Meal slider: cause, fix, contrast measured, other glass checked
- [ ] 4. Research (RESEARCH.md)
- [ ] 5. Ideas, scored (IDEAS.md)
- [ ] 6. Build rounds (one commit each)
- [ ] 7. Final: full suite, Release build, every feature again, push, MORNING_REPORT.md

## Test setup

- Test server: `~/FoCoSocial-devtools/venv/bin/python backend/local/dev_server.py` from `~/FoCoSocial` (running).
- UI tests: the job's `uitest-redesign.sh <simulator> <label> [-only-testing:…]`, wrapped in `caffeinate -i` (the
  Mac sleeps otherwise). iPhone 17 Pro Max iOS 26.5 `744F5470-…`, iPhone SE `9B1CB4D4-…`.
- Don't use the iPhone 17 iOS 26.5 (`EE6FD4BF-…`, Ethan's demo) or the iPhone 17 iOS 27.2 (`529B9580-…`, Ethan's
  live-server copy).
