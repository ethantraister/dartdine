# Final audit: decisions made without asking

1. **What ships is `build-20`** (4ca0d9b): `main` (build 19, on TestFlight) plus the two changes Ethan asked for after
   it (the bigger fork-and-knife icon, and no swipe for alerts). Every other branch (overnight-polish, widget,
   build-19) is already merged into it; nothing finished is left unmerged.
2. **The audit's notes live in `docs/final-audit/`** (AUDIT.md, PROGRESS.md, DECISIONS.md, FINAL_REPORT.md), like the
   overnight polish's, so the repo's top level stays as Ethan asked.
3. **`pre-final-audit` is a local tag only**: pushing is off limits tonight.
4. **Peanuts became an allergen (F1)** after checking 4 weeks of Dining's feed: every dish with peanuts as an ingredient
   carries the label, and cross-contact notes ("made on equipment that processes peanuts") don't. The notes now say
   only tree nuts aren't labeled; "confirm at the station" stays everywhere.
5. **Alcohol stays a filter** despite the TestFlight note ("no alcohol served"): Dining labels 268 dishes with it
   (cooking wine, extracts), which matters to people who avoid it. Ethan's call.
6. **Coarse location is declared** (manifest now, label in Ethan's steps): a check-in tells friends you're at a place.
   Over-declaring costs nothing; under-declaring can get the app pulled.
7. **The privacy policy names Google Workspace** for codes, because that's the switch Ethan chose; if Resend is still
   sending on submit day, change that one line before deploying.
8. **Build number 20** is committed so tonight's archive is upload-ready; nothing was uploaded.
9. **Dining's permission is high (F21)**, not a footnote: Nutrislice's terms restrict API use, and Guideline 5.2.2 lets
   Apple ask for authorization.
10. **No hours-from-Dining fix (F4)** and **no name/photo filter (F24)**: both are features, and a late feature is the
    kind of change tonight's rule says not to make.
11. **Test-only additions** (random walk, open/close, Me-after-away, calendar edges, load test) are committed: they
    add coverage and don't change the app.
12. **Simulators:** DD-iPad was created for the iPad check and shut down; a busy `mediaanalysisd` inside DD-Widget was
    stopped by PID during the sanitizer runs. Ethan's simulators (EE6FD4BF, 529B9580) weren't touched.
13. **App Store screenshots are a draft set** taken at 1 AM (Foco shows Closed, and Dining's data has one 3,584-cal
    dish on screen); retake during a meal if wanted.
