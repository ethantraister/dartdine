# Decisions made during the release audit

Each one is the safest reasonable choice, made without stopping to ask. Ethan can reverse any of them.

1. **Audit the redesign, not `main`.** `redesign` (73a71bf) is the most current work: it has the redesign Ethan chose (direction A, "The Room"), the Nutrislice address fix without which the menu doesn't load, and every other branch's work. `release-audit` starts there.
2. **The redesign is finished, not restarted.** Direction A was chosen on Dec 23, and Ethan asked for the old Menu layout back (Dec 24) and the dessert colors back (Dec 24). The audit keeps those choices.
3. **Plans and groups stay gone from the app, and their tables and data stay in the database.** No migration drops anything.
4. **A unit test target was added (`FoCoTests`).** The app's meal times, menu rules and wording had no tests, and the fixes needed tests that fail before and pass after. It's test setup, not a feature, and adds no dependency. The scheme's test run starts the app with `-useLocalServer YES`, so unit tests never reach the live project.
5. **One commit per fix, rebuilt from the baseline.** Three fixes touch the Menu screen, so the changes were set aside and reapplied one fix at a time. Each test was run on the code without its fix (it failed) and with it (it passed).
6. **Account deletion stops if the photos can't be removed** (A4) rather than deleting the account and leaving the photos behind. The student sees why and can try again; the privacy policy's promise stays true.
7. **The 13 build warnings were fixed** (A7, low) because the fix was marking pure constants `nonisolated`: no behavior change, and it removes a crash risk if the project ever moves to Swift 6.
8. **No content filter was added for names and photos** (A14). It would be a new feature and is a product call; it's on Ethan's list with the App Review guideline it relates to.
9. **The "Always" location text wasn't reworded** (A12, low). It's a one-line change, but making it after the final test run would mean the suite hadn't run on the final code. It's on Ethan's list with the exact words.
10. **The build number stays 17.** The next upload's number depends on whether Ethan ships the menu-feed hotfix (`menu-feed-fix`) or this branch first, and uploading is his step.
11. **The live project was only read**: the security advisor, and whether the review account exists, has a profile and a friend. Nothing was written. All tests ran against the local test server.
12. **The site drafts aren't deployed.** Deploying is outside this audit; the command is in `docs/release-1.1/report.md`.
13. **The notification-tap test was run** (it's skipped by default) by sending pushes to the simulator with `xcrun simctl push` while it waited.
14. **The app requires iOS 26** (Ethan, Dec 25). No iOS 18 simulator can be downloaded with Xcode 27.2, so the
    pre-iOS 26 tab bar could never be tested; iOS 26 runs on the iPhone 11 and later. The old tab bar code is left in
    place (it can't run now) and goes in the cleanup after launch, so this change stays one line.
