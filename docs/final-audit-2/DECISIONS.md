# Final audit 2: decisions made without asking

1. **What ships is `stations-and-bells`** at `1866b60`: everything Ethan asked for after build 20 (stations ranking in
   Me and setup, desserts as plain cards, friend bells, the build-20 TestFlight fixes, the five-day strip). Nothing
   else is unmerged: `final-audit` is in main.
2. **Audit 1's reading carries over** for files unchanged since `06ee9d5`; every changed file is read again in full.
   Stress, sanitizer, security and review checks run again on the whole app, not just the changes.
3. **The TestFlight upload happens after the audit**, because Ethan asked for it in the same message ("then push to
   test flight"). Per his standing rule, main is updated first (fast-forward), then pushed, then the build is
   archived from main, uploaded as 1.1 (21), and tagged v1.1-b21.
