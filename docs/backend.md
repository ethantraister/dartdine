# The backend: Supabase setup, notifications, and the database's history

The live project is Supabase `nfvzzxnqnogmhmiluszg`. Everything here is for setting it up or changing it; the app
itself only needs `SUPABASE_URL` and `SUPABASE_ANON_KEY` in `Info.plist`.

## Setting up a project from scratch

1. Create a project at supabase.com.
2. In the SQL editor, run `backend/schema.sql`, then `backend/storage.sql`. **Never run anything in `backend/local/`**
   there; those files hold the fake data and test-only shortcuts.
3. Turn on email sign-in with codes: Authentication → Providers → Email. Then edit the Magic Link email template so
   the email shows `{{ .Token }}` (the 6-digit code) instead of a link.
4. **Set up your own email sender** (Authentication → SMTP; the live project uses Resend from dartdine.com).
   Supabase's built-in sender only allows a few emails per hour.
5. Run `backend/migrations/016_auth_hooks.sql` and turn both hooks on (Authentication → Hooks), so only Dartmouth
   addresses can sign up and only the App Review account signs in with a password.
6. In `Info.plist`, set `SUPABASE_URL` and `SUPABASE_ANON_KEY` (Project Settings → API).

## The App Review account

Reviewers can't receive a Dartmouth email, so the NetID in `REVIEW_NETID` (`focoreview`) signs in with a password
instead of a code. It exists on the live project (`focoreview@dartmouth.edu`, confirmed, with a profile and one
friend). The password goes in App Store Connect → App Review Information, never in the repo.

## Push notifications

Friends heading over, getting to Foco (close friends by default), and someone joining you. Each person picks what they
get in Me → Notifications. (Plans and groups were taken out of the app; the server can still send their
notifications for older versions, so the app switches those two off for each person once.)

How it works: database triggers (migration `010`) put each notification in `push_queue` and call the `push` Edge
Function (`supabase/functions/push/`), which sends it through Apple and forgets phones that deleted the app. The app
registers its push token with `register_device()` after sign-in and removes it on sign-out. Builds installed from
Xcode use Apple's sandbox; TestFlight and App Store builds use production.

Setup on a project (once):

1. **Apple key.** developer.apple.com → Certificates, Identifiers & Profiles → Keys → **+** → tick **Apple Push
   Notifications service (APNs)** → environment **Sandbox & Production** → Register → **Download** the `.p8` file
   (Apple only lets you download it once) and note the **Key ID**.
2. **Secrets.** Supabase → Edge Functions → Secrets: `APNS_KEY` (the whole `.p8` file, BEGIN/END lines included),
   `APNS_KEY_ID`, `APNS_TEAM_ID` = `8VN4WGJA8Y`.
3. **Function.** Edge Functions → Deploy a new function → Via editor → name it `push` → paste
   `supabase/functions/push/index.ts` → Deploy. Leave "Verify JWT" on (the database calls it with the anon key).
4. **Database.** Run `backend/migrations/010_social_v2.sql` with `ANON_KEY_VALUE` replaced by the anon key.
5. **Let the database call the function:** `create extension if not exists pg_net;`. Without it, notifications pile
   up in `push_queue` unsent and nothing else breaks.

To check one went out: `select id, title, sent_at from push_queue order by id desc limit 5;` (a sent one has
`sent_at`), and Edge Functions → push → Logs shows Apple's answer for each phone.

## Privacy model (enforced in the database, tested in `backend/local/test_api.py`)

- Only `@dartmouth.edu` emails can create a profile.
- Check-ins are visible only to friends (or only close friends, if you pick that). They expire after at most 3 hours.
- Your close friends list is readable only by you; nobody can ask the server who marked whom.
- Phones' push tokens and the notification queue can't be read by anyone but the server, and nobody can send a
  notification directly.
- Other people's email addresses can't be read, and people search matches names only.
- Blocking hides check-ins in both directions and stops search and friend requests; it can be undone from Settings →
  Blocked people.
- Feature counts: you can add only your own, only for today, and see only your own; the summaries are for the owner.
- Deleting your account from the app removes all your data, photos and feature counts included.

## Retired features still in the database

Plans, groups, chats, the feed and food requests are gone from the app, but their tables are still in the database
(`plans`, `plan_members`, `groups`, `group_members`, `messages`, `chat_reads`, `message_reports`, `posts`,
`post_votes`, `post_reports`), with their rules and tests, because older TestFlight builds can still use them. Each is
removed with its owner's account. Once every older build has expired (TestFlight builds last 90 days; build 17 was
uploaded Dec 23, 2026), they can be dropped in one migration.

Food requests worked like this, if they ever come back: students sent requests (10 a day max) and the
`daily-requests` Edge Function (`supabase/functions/daily-requests/`) emailed Dining one summary at 7 AM New York time,
with no names. It needs the `GMAIL_USER`, `GMAIL_APP_PASSWORD`, `DIGEST_TO` and `CRON_SECRET` secrets and
`backend/migrations/003_daily_requests_cron.sql`; migration 013 switched the job off.

## Database changes, in order

Each one is already folded into `schema.sql` and `storage.sql`; these are for the live project. All of them are live.

| Migration | What it does | Live since |
|---|---|---|
| `001_heading_eta` | Heading over with a time | 10 Oct 2026 |
| `002_groups_and_requests` | Groups and food requests | 10 Oct 2026 |
| `003_daily_requests_cron` | Daily food-request email (needs secrets; off since 013) | not run |
| `004_group_owner` | One owner per group | 11 Oct 2026 |
| `005_profile_photos` | Profile photos | 11 Oct 2026 |
| `006_release_hardening` | Emails unreadable, photos must be your own, post limits, deletion removes photos | 11 Oct 2026 |
| `007_search_by_name` | Search matches names only, not NetIDs | 11 Oct 2026 |
| `008_group_photos` | Group photos, owner only | 11 Oct 2026 |
| `009_lock_row_owners` | Security fix: a friend request's sender can't be rewritten | 11 Oct 2026 |
| `010_social_v2` | Close friends, joining, group invites, chats, push notifications | 13 Oct 2026 |
| `011_usage_days` | Which features each person used on which day (no times, places, or content) | 19 Oct 2026 |
| `012_foco_caps`, `014_foco_name` | Notifications say "Foco" | 19 Oct 2026 |
| `013_private_helpers` | Privacy helpers moved where the API can't call them | 19 Oct 2026 |
| `015_retire_chat_push` | A chat message no longer notifies anyone | 27 Oct 2026 |
| `016_auth_hooks` | Dartmouth-only sign-up; password only for the review account | 17 Nov 2026 |
| `017_group_invite_wording` | Group invites don't mention chat | 17 Nov 2026 |
| `018_usage_dashboard` | Counts for stats.ethantraister.com (service role only) | 23 Nov 2026 |
| `019_stats_people` | The stats leave out the team's own accounts | 23 Nov 2026 |

Reading usage in the SQL editor:

```sql
select * from usage_by_day where day > current_date - 14;   -- people per feature per day
select * from usage_weekly_retention;                        -- of each week's new people, how many came back
```
