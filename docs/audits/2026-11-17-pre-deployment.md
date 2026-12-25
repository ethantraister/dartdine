# Foco pre-deployment audit

17 Nov 2026 · HEAD `3d83141` on `main` (7 local commits since `v1.1-b12`, none pushed) · read-only audit: no code changed, nothing pushed, no writes to the live Supabase project.

Live checks were run against the production project (`nfvzzxnqnogmhmiluszg`) with read-only SQL, and they returned counts only, no personal data.

## Status since the audit (17 Nov)

| Finding | Status |
|---|---|
| H1, H2 | `backend/migrations/016_auth_hooks.sql` is **live** (functions verified on the project). The two hooks still have to be switched on in Dashboard → Authentication → Hooks before they protect anything. |
| M2 sign-out | Fixed on branch `audit-fixes`: the session is cleared at once (`SupabaseClient.signOut(unregistering:)`), and the server calls go out afterwards with the captured token. New UI test `testSignOutSticks`. |
| M3 refresh | Fixed on `audit-fixes`: only 400/401/403 from the token endpoint signs you out. New UI test `testRateLimitKeepsYouSignedIn`, backed by a new `/dev/ratelimit` switch in the test server. The test fails on the old code. |
| L10 stale text | Fixed: the block alert now points to Friends → Blocked people (`audit-fixes`). The group-invite push wording is fixed by `017_group_invite_wording.sql` (**live**) and in `schema.sql`. |
| Everything else | Open. |

## 1. Executive summary

**Verdict: Proceed with Caution.**

- **TestFlight build 1.1 (13):** fine to ship to the current testers. The client code has no Critical or High issue.
- **Public App Store launch:** wait until the two High findings are closed. Both are in the Supabase Auth setup, not the app build, so they affect every version of the app, including the ones already on testers' phones.

| Severity | Count |
|---|---|
| Critical | 0 |
| High | 2 (both REQUIRES VALIDATION) |
| Medium | 5 |
| Low | 14 |

**Top three risk areas**

1. **Who can get a signed-in session (H1, H2).** Supabase Auth accepts any email address and allows password sign-in for every account. The Dartmouth-only rule and the code-only rule are enforced only by the app.
2. **Unsolicited notifications (M1).** Any group member can invite any user. Each invite sends a push containing a group name they typed. There is no limit.
3. **Session handling (M2, M3).** Sign-out can be undone by closing the app quickly. A rate-limited token refresh signs the user out.

## 2. Prioritized findings

| # | Severity | Category | File & line(s) | Description | Recommended fix |
|---|---|---|---|---|---|
| H1 | **High** — REQUIRES VALIDATION | Security: broken access control | `FoCo/Social/SupabaseClient.swift:114-116`; `FoCo/Social/SignInView.swift:87-91`; `backend/schema.sql:417`, `1069-1070`, `846-864`; storage policies (live) | Sign-up by emailed code is open to any email (`create_user: true`). The @dartmouth.edu rule exists only in the app. Anyone who calls the API directly with a non-Dartmouth email gets a signed-in token. That token can read every student's name, class year and photo, search everyone by name, and upload files to the public photo bucket. This breaks the promise in `docs/privacy.html:41` that only "signed-in Dartmouth students" see names. | Add a Supabase Auth hook that refuses tokens and sign-ups for non-Dartmouth emails (section 3). |
| H2 | **High** — REQUIRES VALIDATION | Security: broken authentication | `FoCo/Social/SupabaseClient.swift:123-128`; `FoCo/Social/SignInView.swift:93-97`; Supabase Auth settings | Password sign-in is on for every account, because the App Review account needs it. If Supabase lets someone sign up a student's address with a password, an attacker can register that address before the student joins. Once the student confirms with the emailed code, the attacker's password would still work, giving full access to the account (friends, check-ins, plans). | In the same hook, refuse password sign-in for every account except `focoreview@dartmouth.edu` (section 3). |
| M1 | Medium | Security: abuse / spam | `backend/schema.sql:455-458`, `778-791` | Any joined member can invite any user who hasn't blocked them. User IDs come from `search_people`. Each invite pushes "‹first name› invited you to ‹group name›", where the group name is up to 40 characters of free text (`schema.sql:108`). Nothing limits how many invites one person can send. | Allow group invites only to friends, or cap invites per inviter (for example 30 a day) in the `group_members_add` policy, the way posts are capped. |
| M2 | Medium | Logic: authentication | `FoCo/Social/SocialStore.swift:288-297`; `FoCo/Social/SupabaseClient.swift:130-139` | With a device token, the session stays in the Keychain until the `unregister_device` call finishes (up to the 20 s timeout). Closing the app in that window leaves the user signed in on the next launch, after they were shown "signed out". | Capture the access token, clear the Keychain session right away, then send `unregister_device` and `/logout` with the captured token. |
| M3 | Medium | Resilience: authentication | `FoCo/Social/SupabaseClient.swift:166-187` (catch-all at `179-181`) | Any token-refresh error other than offline or 5xx clears the session, including a 429 rate limit, a timeout reported as another error, or a response the decoder doesn't expect. Students on campus Wi-Fi share IP addresses, so a 429 is plausible. | Clear the session only on 400/401/403 from the token endpoint (a revoked or invalid refresh token). Treat everything else like `offline`. |
| M4 | Medium | Configuration: App Store | `Info.plist` (no `PRIVACY_POLICY_URL`); `FoCo/Social/MeView.swift:43`, `172-177` | The in-app privacy-policy link is hidden because the key is missing. App Review requires a privacy policy reachable inside an app that collects account data. | Host `docs/privacy.html` and set `PRIVACY_POLICY_URL` (https) before submission. |
| M5 | Medium — REQUIRES VALIDATION | Configuration: legal / App Review | `FoCo/Assets.xcassets/DPine.imageset`; `FoCo/Theme.swift:41-42`; shown by `FoCo/OnboardingView.swift:66` and `FoCo/Social/SignInView.swift:103` | The app ships Dartmouth's D-Pine mark on the welcome and sign-in screens. App Review Guideline 5.2.1 requires permission to use another organization's trademarks. I can't tell from the repo whether Dartmouth has given that permission. | If there's no written permission, remove the asset. `BrandHeader` already falls back to the fork-and-knife symbol when the image is missing (`Theme.swift:43-44`). |
| L1 | Low | Security: attack surface | live grants (17 Nov) | Retired tables still accept writes from any signed-in user: `posts`, `post_votes`, `post_reports`, `messages`, `message_reports`, `chat_reads`, `food_requests` (live rows: 1, 1, 0, 0, 0, 5, 2). | Revoke insert/update/delete on them from `authenticated`, or drop them. |
| L2 | Low | Security: abuse | `backend/schema.sql:425-426` | Friend requests have no rate limit. They send no push (`friendships` has no push trigger, confirmed live), so the impact is clutter in the Friends list. | Cap requests per requester per day. |
| L3 | Low | Data retention | `backend/schema.sql:627-639`; live: 120 rows back to 14 Oct | `push_queue` keeps every notification (names, plan notes) forever. | Delete sent rows older than a week, from the push function or a cron job. |
| L4 | Low | Resilience | `supabase/functions/push/index.ts:78-81`, `104` | A notification is marked sent before APNs is called, so one that fails (APNs 5xx, network) is never retried. This is the safer direction, since nothing is ever sent twice. | Accept it, or clear `sent_at` when every device failed with a 5xx. |
| L5 | Low | Data handling | `FoCo/Social/SocialStore.swift:302` | Account deletion ignores a failed photo delete (`try?`) and goes ahead. The photos then stay in the public bucket, and `docs/privacy.html:64` promises they're removed. | Stop and show an error if photo deletion fails, or delete the files server-side (an Edge Function using the service role) as part of `delete_my_account`. |
| L6 | Low | Logic: partial writes | `FoCo/Social/SocialStore.swift:490-491`, `547-548`, `692-693`, `732-733` | Invites and group members are inserted one at a time. A failure halfway leaves some people invited and the rest not, and the error message doesn't say which. | Send one multi-row insert (PostgREST accepts an array), so it all succeeds or all fails. |
| L7 | Low | Configuration | Supabase security advisors | Leaked-password protection is off; `pg_net` is installed in `public`. Only the review account has a password anyone uses. | Turn leaked-password protection on. Leave `pg_net` (moving it is cosmetic). |
| L8 | Low | Hygiene | live Edge Functions | `daily-requests` is still deployed though the feature is gone and no cron job calls it. It does require its secret header (`supabase/functions/daily-requests/index.ts:45-46`). | Delete the function. |
| L9 | Low | Performance | Supabase performance advisors | 49 policies call `auth.uid()` once per row instead of once per query (`auth_rls_initplan`). 16 foreign keys have no index, including `friendships.addressee`, `plan_members.user_id`, `group_members.user_id` and `plans.host`, which the policies filter on. No effect at today's 4 profiles; it adds up across a whole class year. | Wrap `auth.uid()` as `(select auth.uid())` in policies, and index those four columns. |
| L10 | Low | Stale text | `FoCo/Social/PlanSheets.swift:665`; `backend/schema.sql:785` (same text live) | The block alert says "unblock them from Me → About", but Blocked people is now under Friends. The group-invite push says "…meal plans and chat", but chats were removed. | Update both strings. |
| L11 | Low | Dead code | `FoCo/Social/Notifications.swift:52-99`; `FoCo/Social/PlanSheets.swift:161` | `MaybeReminders.schedule(for:)` is never called; only `cancelAll()` and the category are used. The `.invited` footer can't be reached (the composer offers only Friends and Group). | Delete them, keeping `cancelAll()` for one release so old Maybe reminders get cleared. |
| L12 | Low — REQUIRES VALIDATION | Privacy disclosure | `FoCo/PrivacyInfo.xcprivacy`; `docs/privacy.html:52` | No location data type is declared. Coordinates never leave the phone, but a check-in ("at Foco now") is stored on the server and shown to friends, which Apple may count as Coarse Location. This is a judgment call. | Consider declaring Coarse Location (App Functionality, linked, not tracking), and match the App Store Connect privacy label. |
| L13 | Low | Configuration | `Info.plist` (`APP_STORE_URL` = ""); `FoCo/Social/InviteByText.swift:7-9` | "Invite by text" messages carry no link until this is set. | Set it to the `apps.apple.com/app/id…` link once the listing exists. |
| L14 | Low | Type safety | `FoCo.xcodeproj/project.pbxproj:272`, `305` (`SWIFT_VERSION = 5.0`) | Swift 5 mode, so the compiler doesn't check for data races. The code relies on runtime assumptions instead, for example `MainActor.assumeIsolated` in `FoCo/Social/PresenceMonitor.swift:121-162`. That one holds today because Core Location calls back on the thread that created the manager. | Turn on `SWIFT_STRICT_CONCURRENCY = complete` in a branch and fix the warnings. Not before this release. |

### Checked and clean

**Database access rules (verified live 17 Nov)**

- Row-level security is on for all 21 public tables.
- The 51 live policies match `backend/schema.sql` in substance.
- The `anon` role can read, write or call nothing.

**Private data**

- Email addresses can't be read by other users: column grants at `schema.sql:1069-1070`, confirmed live.
- Close-friend lists are readable only by their owner (`schema.sql:436-437`; `backend/local/test_api.py:405-409`).
- Check-ins are visible only to friends, or only to close friends if chosen, and never across a block (`schema.sql:495-498`).

**Server-only pieces**

- `devices`, `push_queue` and `push_auth` have no client access, verified live.
- Trigger functions and `queue_push` can't be called through the API, verified live.
- The eight helper functions live in a `private` schema with a fixed `search_path`.

**Row ownership and roles**

- Friendships and plan replies can't change hands (`backend/migrations/009_lock_row_owners.sql`; triggers present live).
- Group ownership changes only through `transfer_group`, which checks the caller (`backend/migrations/004_group_owner.sql`).

**Input limits (checked in the database)**

- Names and group names: 1–40 characters (`schema.sql:11`, `108`).
- Plan notes: up to 140 characters (`schema.sql:235`).
- Check-ins expire within 3 hours (`schema.sql:500`).
- Search needs at least 2 characters, returns at most 25 people, and skips blocked people (`schema.sql:846-864`).

**Push notifications**

- Recipients are worked out on the server and respect blocks and each person's notification settings (`backend/migrations/014_foco_name.sql:16-36`).
- Junk device tokens are rejected (`backend/local/test_api.py:516`), so a token can't alter the APNs request URL.
- Each notification is claimed before it is sent, so it can never go out twice (`push/index.ts:78-81`).
- Both Edge Functions require a JWT. The live `deliver_push` holds the real key, not the placeholder.
- All 4 registered phones use production tokens.

**Storage**

- The bucket accepts JPEG only, up to 5 MB, and each user can write only to their own folder, verified live.
- Uploads are re-encoded as 600 px squares (`SocialStore.swift:279-284`, `885-899`).
- Picked photos are downsampled to 2400 px before cropping (`ProfilePhoto.swift:205`).

**Secrets**

- None are in the repo.
- The key in `Info.plist` is the public anon key, by design.
- The hard-coded local key only works against the local test server (`SupabaseClient.swift:35`).
- Release builds can't be pointed at a local server (`SupabaseClient.swift:10-17`).

**Crash safety**

- Notification taps finish on the main thread (`FoCo/NotificationRouter.swift:19-57`), the fix for the build-2 crash.
- Every force unwrap in the app was checked and each one is safe:
  - `match.items[0]` (`AlertScheduler.swift:34`): matches always have at least one item (`Stores.swift:92-99`).
  - The tab index (`TabPager.swift:56`): a saved tab is bounds-checked (`TabPager.swift:32`, `95`).
  - The URL literals: fixed strings.

**Client queries**

- Every filter the app builds uses a UUID, so there is no PostgREST filter injection.
- Food-alert keywords are escaped before being used in a regular expression (`NutrisliceAPI.swift:135-139`).

**Resource use**

- The image cache is capped at 80 MB, and duplicate downloads are shared (`RemoteImage.swift`).
- No timers or observers leak; the only two observers are SwiftUI `onReceive` (`FoCoApp.swift:135-136`).
- Together's 30-second refresh runs only while that tab is showing, and stops when it isn't (`TogetherView.swift:149-161`).

## 3. High findings in detail

### H1 — Sign-up isn't limited to Dartmouth on the server (REQUIRES VALIDATION)

**Root cause**

- The app asks Supabase to create an account for whatever email it sends:
  ```swift
  // FoCo/Social/SupabaseClient.swift:114-116
  func sendCode(to email: String) async throws {
      _ = try await send("POST", "/auth/v1/otp", json: ["email": email, "create_user": true], authed: false)
  }
  ```
- Only the sign-in screen checks for `@dartmouth.edu` (`SignInView.swift:87-91`). The database's own check (`schema.sql:10`, `profiles_insert`) applies only to creating a *profile*, not to getting a signed-in token.
- Every signed-in token can then read all profiles: `create policy profiles_read … using (true)` (`schema.sql:417`).

**What I verified, and what I couldn't**

- The database has no hook function that would reject sign-ups.
- Today there are 9 auth accounts, 0 of them non-Dartmouth, so nobody has done this yet.
- I couldn't see whether an HTTP auth hook is configured in the dashboard, because that setting isn't visible from SQL.
- I did not test by signing up on production.

**Failure scenario**

1. Someone outside Dartmouth runs `curl` against `/auth/v1/otp` with their own Gmail address.
2. They enter the code and get a session.
3. They can't create a profile, but with that session they can:
   - page through every student's name, class year and photo (`GET /rest/v1/profiles?select=*`, which returns the granted columns),
   - search anyone by name,
   - upload unlimited 5 MB JPEGs to the public bucket under their own folder.
4. A scraper can do all of this automatically.

### H2 — Password sign-in works for every account (REQUIRES VALIDATION)

**Root cause**

- The review account needs a password, so password sign-in is enabled for the whole project (`SupabaseClient.swift:123-128`; `backend/local/test_api.py:647`).
- Nothing on the server limits it to that one account.

**What I could not verify**

- Whether Supabase Auth keeps a password that an attacker set on an unconfirmed account after the real owner confirms by emailed code.
- Whether "Confirm email" is on. The live data suggests it is: 4 accounts are still unconfirmed after more than a day. If it were off, anyone could sign up any Dartmouth address with a password and get a session at once, with no email check at all, which would be Critical.

**Failure scenario**

1. An attacker calls `/auth/v1/signup` with `victim@dartmouth.edu` and a password they choose.
2. The student later installs Foco and signs in with the emailed code, which confirms the account.
3. If the password survived, the attacker signs in with it and sees what the student's friends share with them, and can post check-ins and plans as the student.

### Remediation for H1 and H2: one migration, two Auth hooks

I checked the hook shapes against Supabase's docs ([Before User Created hook](https://supabase.com/docs/guides/auth/auth-hooks/before-user-created-hook), [Custom Access Token hook](https://supabase.com/docs/guides/auth/auth-hooks/custom-access-token-hook)): each returns `{"error": {"http_code", "message"}}` to refuse, and the access-token hook receives `authentication_method`. The SQL below hasn't been run anywhere. The local test stack can't run it, because its auth server is a Python stand-in (`backend/local/dev_server.py:1-6`).

```sql
-- backend/migrations/016_auth_hooks.sql (proposed)

-- Refuses to create an account for anything but a Dartmouth address.
create or replace function public.hook_dartmouth_only_signup(event jsonb)
returns jsonb language plpgsql as $$
begin
  if lower(coalesce(event->'user'->>'email', '')) like '%@dartmouth.edu' then
    return '{}'::jsonb;
  end if;
  return jsonb_build_object('error', jsonb_build_object(
    'http_code', 403, 'message', 'Foco is for Dartmouth students. Use your @dartmouth.edu email.'));
end $$;

-- Runs before every token, sign-in or refresh: Dartmouth addresses only, and a password only for the App Review account.
create or replace function public.hook_foco_access_token(event jsonb)
returns jsonb language plpgsql as $$
declare
  email  text := lower(coalesce(event->'claims'->>'email', ''));
  method text := event->>'authentication_method';
begin
  if email not like '%@dartmouth.edu' then
    return jsonb_build_object('error', jsonb_build_object('http_code', 403, 'message', 'Dartmouth accounts only.'));
  end if;
  if method = 'password' and email <> 'focoreview@dartmouth.edu' then
    return jsonb_build_object('error', jsonb_build_object('http_code', 403, 'message', 'Sign in with the code we email you.'));
  end if;
  return event;
end $$;

grant execute on function public.hook_dartmouth_only_signup(jsonb) to supabase_auth_admin;
grant execute on function public.hook_foco_access_token(jsonb) to supabase_auth_admin;
revoke execute on function public.hook_dartmouth_only_signup(jsonb) from authenticated, anon, public;
revoke execute on function public.hook_foco_access_token(jsonb) from authenticated, anon, public;
```

Then turn on both hooks under Dashboard → Authentication → Hooks:

- "Before User Created" → `hook_dartmouth_only_signup`
- "Customize Access Token (JWT) Claims" → `hook_foco_access_token`

Check afterwards, by hand, on production:

1. Your own account still signs in with the code.
2. `focoreview` still signs in with its password.
3. A sign-in with a non-Dartmouth email is refused, and no row appears in `auth.users`.

Optional extra defense, so a Dartmouth account that hasn't made a profile yet can't read the directory either:

```sql
create or replace function private.has_profile() returns boolean
language sql stable security definer set search_path = public, private as $$
  select exists (select 1 from profiles where id = auth.uid());
$$;
revoke all on function private.has_profile() from public, anon;
grant execute on function private.has_profile() to authenticated;

drop policy profiles_read on public.profiles;
create policy profiles_read on public.profiles for select to authenticated
  using (id = auth.uid() or private.has_profile());
```

Then add `test_api.py` checks that an account without a profile reads no profiles and finds no one in search.

## 4. Pre-deployment checklist

**Before TestFlight build 1.1 (13)** (none of these block it):

1. Fix the two stale strings (L10). Optional, a few minutes.

**Before the public App Store launch**, in this order:

1. Check Dashboard → Authentication → Providers → Email: "Confirm email" should be ON. If it's off, treat H2 as Critical and fix it first.
2. Apply `016_auth_hooks.sql` (H1, H2), turn on both hooks, and run the three manual checks above.
3. Optional: add the `has_profile` read policy and its `test_api.py` checks.
4. Cap group invites, or limit them to friends (M1). Add a `test_api.py` check for the cap.
5. On an audit branch: make sign-out durable (M2) and refresh errors non-fatal (M3). Run the full UI suite on iOS 26.5 and iOS 27.
6. Host the privacy policy and set `PRIVACY_POLICY_URL` (M4). Set `APP_STORE_URL` once the listing exists (L13).
7. Decide on the D-Pine mark (M5): written permission, or remove the asset.
8. Cleanup, in one migration:
   - revoke writes on the retired tables (L1),
   - purge old `push_queue` rows (L3),
   - add the four indexes (L9).
   Then delete the `daily-requests` function (L8) and turn on leaked-password protection (L7).
9. Settle the location privacy label (L12) before filling in App Store Connect.

## 5. Test coverage

**What exists**

- `backend/local/test_api.py`: about 200 checks against a real Postgres and PostgREST built from `schema.sql`. Row-level security coverage is unusually thorough: ownership, blocks, close friends, group roles, push recipients, storage folders, account deletion.
- 18 UI tests in `FoCoUITests/` covering:
  - the menu,
  - the social tour,
  - plans and groups,
  - release flows,
  - staying signed in offline,
  - notification taps,
  - the tab pager,
  - accessibility audits,
  - dark mode,
  - large text,
  - a stress run.

**Gaps on critical paths**

1. **Supabase Auth isn't tested at all.** The local auth server is a Python stand-in (`backend/local/dev_server.py:1-6`). Domain restriction, password grants, refresh failures and rate limits never meet real Supabase behavior. That's where H1, H2 and M3 live.
2. **Live drift isn't tested.** The test database is built from `schema.sql` (`dev_server.py:95`), not from migrations 001–015, and production was built from the migrations. This audit compared live policies and grants against `schema.sql` by hand; nothing would catch drift automatically.
3. **No tests for the Edge Functions.** Nothing covers the push function's claim step, dead-token cleanup, or APNs token reuse (`supabase/functions/push/index.ts`).
4. **No unit-test target.** Client logic is covered only indirectly by UI tests, or not at all:
   - sign-out and refresh (M2, M3),
   - the after-midnight Late Night date math (`PlanSheets.swift:37-42`, `FoCoCalendar`),
   - `FoodClassifier` keyword matching,
   - `Meal.at` and meal boundaries.
5. **No CI.** There's no `.github/` folder; both suites run only by hand.
6. **Storage is tested against the stand-in.** The real bucket policies were verified live by hand in this audit.

## Coverage

**Read in full**

- Backend: `backend/schema.sql`, `backend/storage.sql`, migrations 003, 004, 006, 009, 011–015, both Edge Functions.
- Config: `Info.plist`, `FoCo/PrivacyInfo.xcprivacy`, `FoCo.entitlements`, `.gitignore`, the build settings in `project.pbxproj`.
- Swift:
  - Social: `SupabaseClient`, `SocialStore`, `SignInView`, `MeView`, `PersonProfile`, `PlanSheets`, `TogetherView`, `PlanDetailView`, `ProfilePhoto`, `RemoteImage`, `InviteByText`, `Notifications`, `PresenceMonitor`, `SocialModels`.
  - App: `FoCoApp`, `NotificationRouter`, `AlertScheduler`, `Stores`, `NutrisliceAPI`, `Models`, `MenuView`, `FoodAlertsView`, `FoodDetailView`, `OnboardingView`, `DietView`, `Theme`, `SystemTabBar`.
- Tests and docs: the test names in all six UI test files and every check name in `test_api.py`; `docs/privacy.html` (the sections cited).

**Scanned, not read line by line**

- `TabBar.swift`, `TabPager.swift`, `Components.swift`, `Glass.swift`: scanned for force unwraps, timers, observers and index access.
- Migrations 001, 002, 005, 007, 008 and most of 010: not read. Their end state was checked instead by comparing the live database against `schema.sql`.

**Not read**

- `backend/local/demo.sql`, `bootstrap.sql`, most of `dev_server.py`
- `docs/launch-checklist.md`, `docs/strategy.md`
