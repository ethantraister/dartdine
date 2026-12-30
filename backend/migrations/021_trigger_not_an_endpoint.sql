-- 30 Dec 2026 (final audit). Optional: not needed before submitting.
-- push_join_cancelled() (migration 020) was made after schema.sql's "revoke execute on all functions" ran on the live
-- project, so it kept Postgres's default EXECUTE for everyone, and Supabase lists it as callable at
-- /rest/v1/rpc/push_join_cancelled. It's a trigger function, which Postgres refuses to run outside a trigger, so nothing
-- could use it; this takes it out of the API like the others. The trigger keeps working (triggers don't check EXECUTE).
-- schema.sql defines it before that revoke, so a fresh install already has this.
revoke execute on function public.push_join_cancelled() from public, anon, authenticated;
