-- 17 Nov 2026: the server, not just the app, decides who can sign in (audit findings H1 and H2).
-- Run once on the live project, then turn both hooks on in Dashboard → Authentication → Hooks:
--   Before User Created                  → public.hook_dartmouth_only_signup
--   Customize Access Token (JWT) Claims  → public.hook_foco_access_token
-- Not in schema.sql: the local test server's sign-in is a stand-in and has no hooks (or supabase_auth_admin role).

-- Accounts are only made for Dartmouth addresses.
create or replace function public.hook_dartmouth_only_signup(event jsonb)
returns jsonb language plpgsql set search_path = '' as $$
begin
  if lower(coalesce(event->'user'->>'email', '')) like '%@dartmouth.edu' then
    return '{}'::jsonb;
  end if;
  return jsonb_build_object('error', jsonb_build_object(
    'http_code', 403, 'message', 'Foco is for Dartmouth students. Use your @dartmouth.edu email.'));
end $$;

-- Every sign-in and refresh: Dartmouth addresses only, and a password only for the App Review account
-- (everyone else signs in with the emailed code, so a password someone else set can't open their account).
create or replace function public.hook_foco_access_token(event jsonb)
returns jsonb language plpgsql set search_path = '' as $$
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

-- Only Supabase Auth runs them; the app can't call them.
grant execute on function public.hook_dartmouth_only_signup(jsonb) to supabase_auth_admin;
grant execute on function public.hook_foco_access_token(jsonb) to supabase_auth_admin;
revoke execute on function public.hook_dartmouth_only_signup(jsonb) from authenticated, anon, public;
revoke execute on function public.hook_foco_access_token(jsonb) from authenticated, anon, public;
