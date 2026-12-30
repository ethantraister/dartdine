# Final audit 2: progress

Branch `final-audit-2` from `stations-and-bells` at `1866b60` (tagged `pre-final-audit-2`, local). The first audit
(docs/final-audit/) covered everything up to `06ee9d5` (build 20, on TestFlight); this one re-reads and re-tests
everything that changed since, and re-runs every stress, sanitizer, security and review check on the whole app.
After it, Ethan asked for a TestFlight upload (build 21): merge to main, push, archive from main, upload, tag.

## Steps

- [x] 1a. Starting point: `stations-and-bells` = main (06ee9d5) + stations ranking, friend bells, the three build-20
      feedback fixes, the day strip. Migration 022 is already live (Ethan ran it 30 Dec; verified by query).
- [x] 1b. Baseline at 1866b60 (ran, clean build, Pro Max): unit 37/37; UI 43 passed, 1 skipped (push tap), 0 failed;
      warnings: AppIntents note only. API 211/211 (local).
- [x] 2. Read every changed file in full (AUDIT.md); findings A2-F1..F5
- [x] 3. Break things (TSan done: 0 reports; load test with bells done; live probes done; walks seeds 31122026 Pro Max + 4242 SE and open/close x100 on the 17 Pro started 12:42; ASan next): walk 30 min x2 (now with stations and bells), open/close x100 (with Stations), memory, TSan,
      ASan, load test with bells, live probes of the new table, secrets
- [x] 4. Fix: A2-F1 1d3ad97, A2-F2 34aad3d, A2-F3 afa91d1; test fix 5a78c6e
- [x] 5. Final suite at a395b2d: unit 37/37, UI 43 + 1 skipped, 0 failed; API 211/211; archive + export clean
- [x] 6. App Review: screenshots retaken (docs/final-audit-2/screenshots), listing and notes updated, privacy label unchanged
- [x] 7. FINAL_REPORT.md; main pushed (c464074); build 1.1 (21) uploaded 14:03 PST; tag v1.1-b21
