-- Launch-day lunch rush, on the LOCAL copy only (never the live project): ~4,000 students, ~60,000 friendships,
-- a month of old notifications, then 700 people checking in or heading over at once, with the queries the app makes
-- timed as a signed-in student. Everything is rolled back at the end.
--   ~/FoCoSocial-devtools/lpsql -q -f backend/local/load_test.sql
\timing on
begin;
set local client_min_messages = warning;

-- Students, each with ~30 friends.
insert into auth.users (id, email)
select ('00000000-0000-4000-b000-' || lpad(to_hex(n), 12, '0'))::uuid, 'load.' || n || '@dartmouth.edu'
from generate_series(1, 4000) n;
insert into public.profiles (id, email, name, class_year)
select u.id, u.email, 'Load ' || split_part(u.email, '.', 2) || ' Student', 2027 + (random() * 3)::int
from auth.users u where u.email like 'load.%';
with p as (select id, row_number() over (order by id) as i from public.profiles where email like 'load.%')
insert into public.friendships (requester, addressee, status)
select a.id, b.id, 'accepted'
from p a cross join generate_series(1, 15) g join p b on b.i = ((a.i + g * g * 7 + g * 131) % 4000) + 1
where a.id <> b.id
on conflict do nothing;
insert into public.devices (token, user_id)
select md5(id::text) || md5(id::text), id from public.profiles where email like 'load.%';
-- Friend bells (migration 022): each student has turned off three friends' bells.
insert into public.friend_alerts_off (user_id, friend_id)
select f.requester, f.addressee from public.friendships f
join public.profiles p on p.id = f.requester and p.email like 'load.%'
where (hashtext(f.requester::text || f.addressee::text) % 5) = 0
on conflict do nothing;

-- A month of notifications already sent (the queue is never emptied).
insert into public.push_queue (sender, kind, recipients, title, body, created_at, sent_at)
select p.id, (array['going', 'arrival', 'join'])[1 + (random() * 2)::int], array[p.id], 'x', 'y',
       now() - random() * interval '30 days', now()
from public.profiles p cross join generate_series(1, 12) where p.email like 'load.%';
analyze;

select count(*) as students from public.profiles where email like 'load.%';
select count(*) as friendships from public.friendships;
select count(*) as old_notifications from public.push_queue;
select count(*) as bells_off from public.friend_alerts_off;

-- The rush: 500 check-ins and 200 "heading over" posts, out loud (each one notifies ~30 friends).
\echo '--- 700 check-ins and heading-over posts at once, each as its own student (with the notification triggers)'
do $$
declare r record; t0 timestamptz := clock_timestamp(); i int := 0;
begin
  for r in select id from public.profiles where email like 'load.%' order by id limit 700 loop
    i := i + 1;
    perform set_config('request.jwt.claims', json_build_object('sub', r.id, 'email', 'x')::text, true);
    set local role authenticated;
    insert into public.checkins (user_id, started_at, expires_at, eta, notify)
    values (r.id, now(), now() + interval '45 minutes', case when i > 500 then now() + interval '15 minutes' end, true)
    on conflict (user_id) do update set started_at = excluded.started_at, expires_at = excluded.expires_at, eta = excluded.eta;
    reset role;
  end loop;
  raise warning '700 check-ins took % ms (% ms each)', round(extract(epoch from clock_timestamp() - t0) * 1000),
    round(extract(epoch from clock_timestamp() - t0) * 1000 / 700, 2);
end $$;
select count(*) as notifications_queued_by_the_rush from public.push_queue where created_at > now() - interval '1 minute';

-- What one student's app asks for, while everyone else is there.
select set_config('request.jwt.claims', json_build_object('sub', (select id from public.profiles where email = 'load.42@dartmouth.edu'), 'email', 'load.42@dartmouth.edu')::text, true);
set local role authenticated;
\echo '--- together(192): who is at Foco (every 30 s per open app)'
explain (analyze, costs off, timing off, summary on) select public.together(192);
\echo '--- my_people(): friends and requests'
explain (analyze, costs off, timing off, summary on) select * from public.my_people();
\echo '--- search_people(an): friend search'
explain (analyze, costs off, timing off, summary on) select * from public.search_people('an');
\echo '--- checkins visible to this student (the policy runs are_friends per row)'
select count(*) as friends_checked_in from public.checkins;
reset role;

-- A duplicate check-in can't happen: one row per person.
select count(*) = count(distinct user_id) as one_checkin_per_person from public.checkins;
rollback;
