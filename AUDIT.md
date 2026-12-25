# Dart Dine release audit

Branch `release-audit` (from `redesign` 73a71bf), Dec 25 2026. Tested on the iPhone 17 simulator (iOS 26.5) against the
local test server (real Postgres + PostgREST, same schema as production) and Dartmouth's live menu feed. "Tested"
means a UI test or a run in the simulator went through it; "code" means I only read the code.

Severity: **blocker** (crash, data loss, security hole, wrong dining or allergen info shown as fact) · **high** · **medium** · **low**.

## Findings

| # | Area | Finding | Severity | Status |
|---|---|---|---|---|
| A1 | Menu, allergens | With an allergen filter on, a dessert Dining didn't label shows with no "Not labeled" note, so it looks like it passed the filter. Dish cards and rows have the note; dessert tiles don't. VoiceOver doesn't hear the note on any card. | high | open |
| A2 | Menu, dining data | Between midnight and 1:30 AM the Menu opens on the next night's Late Night instead of the one being served (Dining files Late Night under the evening it starts; checked in the live feed). | high | open |
| A3 | App Review | The camera permission text says "…or a photo for a group you run." Groups are gone. | medium | open |
| A4 | Privacy, account deletion | Deleting the account goes ahead even if removing the photos failed, so the photos can stay in the public bucket; the privacy policy says they're removed. (November audit L5, still open.) | medium | open |
| A5 | Dining data | Hours are the regular term's (7:30 AM–8:30 PM, Late Night 9:30 PM–1:30 AM). During breaks and interims Dining runs shorter hours, and the app can't know; Foco may say "Dinner · until 8:30 PM" when it isn't open. | medium | known issue |
| A6 | Report, Contact us | Both are email links. They need a mail app set up; with none, iOS shows its own prompt. | low | known issue |
| A7 | Code | 13 Swift concurrency warnings in the pre-iOS 26 tab bar's lens effect. | low | known issue |
| A8 | App Store text | `docs/launch-checklist.md` (listing text, review notes) and dartdine.com's privacy and help pages still describe meal plans and groups, and the old name. | medium | open |
| A9 | Supabase settings | Leaked-password protection is off (only the review account uses a password); `pg_net` sits in `public` (cosmetic). From the live security advisor. | low | Ethan's list |
| A10 | Database | Retired tables (posts, messages, …) still accept writes from signed-in users; `push_queue` keeps sent notifications forever (November audit L1, L3). | low | known issue |

## Checked and clean

- **Crashes:** every force unwrap and `!` is on a fixed string or a key set the line before. No `try!`, no `fatalError`.
- **Test-only switches** (`-useLocalServer`, `-resetForUITests`, `-menuOffline`, `-sampleMenu`, `-appStoreShots`) are inside `#if DEBUG`. Release builds always use the live project.
- **Row-level security** is on for all 22 tables in the code, and the live project's security advisor agrees. The four tables with no policies (`devices`, `push_auth`, `push_queue`, `stats_hidden`) are server-only, which is what no policy means.
- **Security definer functions** a signed-in user can call (`delete_my_account`, `register_device`, `unregister_device`, `transfer_group`) only act on the caller's own rows; `transfer_group` refuses anyone but the owner.
- **Secrets:** only the two anon keys are in the repo (public by design; the rules protect the data). The review account's password isn't in any commit. No service keys, Resend key or APNs key.
- **Logs:** the app and the Edge Functions log nothing.
- **API and privacy rules:** 200 of 200 checks pass (`backend/local/test_api.py`).

## Every screen and flow

(Filled in from the test runs: see below.)
