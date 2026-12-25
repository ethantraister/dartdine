# Decisions made during the release audit

Each one is the safest reasonable choice, made without stopping to ask. Ethan can reverse any of them.

1. **Audit the redesign, not `main`.** `redesign` (73a71bf) is the most current work: it has the redesign Ethan chose (direction A, "The Room"), the Nutrislice address fix without which the menu doesn't load, and every other branch's work. `release-audit` starts there.
2. **The redesign is finished, not restarted.** Direction A was chosen on Dec 23, and Ethan asked for the old Menu layout back (Dec 24) and the dessert colors back (Dec 24). The audit keeps those choices.
3. **Plans and groups stay gone from the app, and their tables and data stay in the database.** No migration drops anything.
