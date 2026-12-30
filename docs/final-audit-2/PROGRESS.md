# Final audit 2: progress

Branch `final-audit-2` from `stations-and-bells` at `1866b60` (tagged `pre-final-audit-2`, local). The first audit
(docs/final-audit/) covered everything up to `06ee9d5` (build 20, on TestFlight); this one re-reads and re-tests
everything that changed since, and re-runs every stress, sanitizer, security and review check on the whole app.
After it, Ethan asked for a TestFlight upload (build 21): merge to main, push, archive from main, upload, tag.

## Steps

- [x] 1a. Starting point: `stations-and-bells` = main (06ee9d5) + stations ranking, friend bells, the three build-20
      feedback fixes, the day strip. Migration 022 is already live (Ethan ran it 30 Dec; verified by query).
- [ ] 1b. Baseline at 1866b60: clean build, full suite (started 12:07), API tests
- [ ] 2. Read every changed file in full (AUDIT.md); unchanged files carried from audit 1
- [ ] 3. Break things: walk 30 min x2 (now with stations and bells), open/close x100 (with Stations), memory, TSan,
      ASan, load test with bells, live probes of the new table, secrets
- [ ] 4. Fix (one commit each)
- [ ] 5. Final suite from clean, Release archive, local export
- [ ] 6. App Review check for what changed (screenshots, listing, privacy label, notes)
- [ ] 7. FINAL_REPORT.md, then TestFlight (Ethan's word: "then push to test flight")
