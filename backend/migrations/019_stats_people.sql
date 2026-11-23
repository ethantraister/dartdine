-- 23 Nov 2026: stats.ethantraister.com leaves out the team's own accounts (Ethan and Apple's App Review login), and
-- lists who is using the app by name. Nothing new is collected: names and usage_days were already linked by user id.
-- Run once on the live project (schema.sql already includes it).

-- Accounts the stats leave out. Only the service role can read or change it (row-level security, no policies).
create table if not exists public.stats_hidden (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  why     text not null
);
alter table public.stats_hidden enable row level security;
revoke all on public.stats_hidden from anon, authenticated;

insert into public.stats_hidden (user_id, why)
select p.id, v.why
from (values ('63dd7308-526c-48fa-b059-7d83367dab77'::uuid, 'Ethan'),
             ('df402672-0d6f-43f8-a3a1-830c4f54373f'::uuid, 'Apple App Review account')) v(id, why)
join public.profiles p on p.id = v.id -- only accounts that exist, so this runs on any copy of the database
on conflict (user_id) do nothing;

create or replace function public.usage_dashboard() returns jsonb
language sql stable security definer set search_path = '' as $$
  with t as (select (now() at time zone 'America/New_York')::date as today),
  hidden as (select user_id from public.stats_hidden),
  students as (select * from public.profiles where id not in (select user_id from hidden)),
  use_days as (select * from public.usage_days where user_id not in (select user_id from hidden))
  select jsonb_build_object(
    'generated_at', now(),
    'not_counted', (select coalesce(jsonb_agg(p.name order by p.name), '[]'::jsonb)
                    from public.profiles p where p.id in (select user_id from hidden)),

    -- Sign-ups, people active today / 7 / 30 days, and daily ÷ monthly actives.
    'headline', (
      with since as (select min(day) as d from use_days),
      daily as (
        select g::date as day, (select count(distinct u.user_id) from use_days u where u.day = g::date) as people
        from t, since, generate_series(greatest(t.today - 6, coalesce(since.d, t.today)), t.today, interval '1 day') g
      ),
      mau as (select count(distinct u.user_id) as n from use_days u, t where u.day > t.today - 30)
      select jsonb_agg(to_jsonb(q)) from (select
        (select count(*) from students) as students,
        (select count(*) from students, t where (created_at at time zone 'America/New_York')::date > t.today - 7) as new_7d,
        (select count(*) from students, t where (created_at at time zone 'America/New_York')::date between t.today - 13 and t.today - 7) as new_prev_7d,
        (select count(distinct u.user_id) from use_days u, t where u.day = t.today) as active_today,
        (select count(distinct u.user_id) from use_days u, t where u.day > t.today - 7) as active_7d,
        (select count(distinct u.user_id) from use_days u, t where u.day between t.today - 13 and t.today - 7) as active_prev_7d,
        (select n from mau) as active_30d,
        (select round(avg(people), 2) from daily) as avg_daily_7d,
        (select round(avg(people) / nullif((select n from mau), 0), 3) from daily) as stickiness,
        (select d from since) as counting_since) q),

    -- Who is using it: one row per student, most recent first.
    'people', (
      select jsonb_agg(to_jsonb(q) order by q.last_opened desc nulls last, q.name) from (
        select s.name, s.class_year,
               (s.created_at at time zone 'America/New_York')::date as joined,
               (select max(day) from use_days u where u.user_id = s.id) as last_opened,
               (select count(distinct day) from use_days u where u.user_id = s.id and u.day > t.today - 7) as days_7,
               (select count(distinct day) from use_days u where u.user_id = s.id and u.day > t.today - 30) as days_30,
               (select coalesce(jsonb_agg(f.feature order by f.n desc, f.feature), '[]'::jsonb) from (
                  select feature, count(*) as n from use_days u
                  where u.user_id = s.id and u.day > t.today - 7 and feature <> 'open' group by feature) f) as did_7,
               (select count(*) from public.friendships fr where fr.status = 'accepted' and s.id in (fr.requester, fr.addressee)) as friends
        from students s, t) q),

    -- The last 7 days against the 7 before.
    'weekly', (
      with m as (
        select 1 as sort, (created_at at time zone 'America/New_York')::date as day, 1 as n from students
        union all select 2, day, 1 from use_days where feature = 'open'
        union all select 3, (created_at at time zone 'America/New_York')::date, 1
          from public.plans where host not in (select user_id from hidden)
        union all select 4, (pm.updated_at at time zone 'America/New_York')::date, 1
          from public.plan_members pm join public.plans p on p.id = pm.plan_id
          where pm.user_id <> p.host and pm.user_id not in (select user_id from hidden)
        union all select 5, (created_at at time zone 'America/New_York')::date, 1 from public.friendships
          where status = 'accepted'
            and (requester not in (select user_id from hidden) or addressee not in (select user_id from hidden))
        union all select 6, day, 1 from use_days where feature in ('checkin', 'auto_checkin')
        union all select 7, day, 1 from use_days where feature = 'going_soon'
        union all select 8, (created_at at time zone 'America/New_York')::date, 1
          from public.groups where created_by not in (select user_id from hidden)
        union all select 9, (sent_at at time zone 'America/New_York')::date,
                         (select count(*) from unnest(recipients) r where r not in (select user_id from hidden))
          from public.push_queue where sent_at is not null and kind <> 'test'
      ),
      labels as (
        select * from (values (1, 'New students'), (2, 'Daily visits'), (3, 'Plans made'), (4, 'Replies to plans'),
                              (5, 'Friendships made'), (6, 'Check-ins at Foco'), (7, 'Going-soon posts'),
                              (8, 'Groups created'), (9, 'Notifications delivered')) v(sort, metric)
      ),
      c as (
        select l.sort, l.metric,
               coalesce(sum(m.n) filter (where m.day > t.today - 7), 0) as this_week,
               coalesce(sum(m.n) filter (where m.day between t.today - 13 and t.today - 7), 0) as last_week
        from labels l cross join t left join m on m.sort = l.sort
        group by l.sort, l.metric
      )
      select jsonb_agg(jsonb_build_object('metric', metric, 'this_week', this_week, 'last_week', last_week,
                                          'change', this_week - last_week) order by sort)
      from c),

    -- New accounts per day and the running total, last 90 days.
    'signups', (
      with p as (select (created_at at time zone 'America/New_York')::date as day from students),
      days as (
        select g::date as day
        from t, generate_series(greatest(coalesce((select min(day) from p), t.today), t.today - 89), t.today, interval '1 day') g
      )
      select jsonb_agg(jsonb_build_object('day', days.day,
                                          'signups', (select count(*) from p where p.day = days.day),
                                          'total', (select count(*) from p where p.day <= days.day)) order by days.day)
      from days),

    -- People who opened the app each day, last 30 days.
    'active', (
      with days as (
        select g::date as day
        from t, generate_series(greatest(coalesce((select min(day) from use_days), t.today), t.today - 29), t.today, interval '1 day') g
      )
      select jsonb_agg(jsonb_build_object('day', days.day,
                                          'people', (select count(distinct u.user_id) from use_days u where u.day = days.day))
                       order by days.day)
      from days),

    -- People who used each feature at least once in the last 7 days.
    'features', (
      select jsonb_agg(to_jsonb(q) order by q.people desc, q.person_days desc, q.feature) from (
        select f.feature, count(distinct u.user_id) as people, count(u.user_id) as person_days
        from unnest(array['open', 'menu', 'together', 'going_soon', 'join', 'checkin', 'auto_checkin', 'plan', 'rsvp',
                          'alert', 'friend', 'group']) as f(feature)
        left join use_days u on u.feature = f.feature and u.day > (select today from t) - 7
        group by f.feature) q),

    -- Students grouped by how many accepted friends they have (friends on the team count: they're real friends).
    'friends', (
      with f as (
        select requester as id from public.friendships where status = 'accepted'
        union all
        select addressee from public.friendships where status = 'accepted'
      ),
      c as (select s.id, count(f.id) as friends from students s left join f on f.id = s.id group by s.id)
      select jsonb_agg(jsonb_build_object('bucket', bucket, 'students', students, 'share', share) order by sort) from (
        select b.bucket, b.sort, count(c.id) as students,
               round(count(c.id)::numeric / nullif((select count(*) from c), 0), 3) as share
        from (values ('No friends yet', 0, 0, 0), ('1–2 friends', 1, 1, 2), ('3–6 friends', 2, 3, 6),
                     ('7 or more', 3, 7, 1000000)) as b(bucket, sort, lo, hi)
        left join c on c.friends between b.lo and b.hi
        group by b.bucket, b.sort) q),

    -- Of people who first opened the app at least N days ago, how many opened it again exactly N days later.
    'retention', (
      with firsts as (select user_id, min(day) as first_day from use_days group by user_id),
      r as (
        select n.n as day_n,
               count(f.user_id) filter (where f.first_day <= t.today - n.n) as eligible,
               count(f.user_id) filter (where f.first_day <= t.today - n.n and exists (
                 select 1 from use_days u where u.user_id = f.user_id and u.day = f.first_day + n.n)) as returned
        from unnest(array[1, 7, 30]) as n(n)
        cross join t
        left join firsts f on true
        group by n.n
      )
      select jsonb_agg(jsonb_build_object('day_n', day_n, 'eligible', eligible, 'returned', returned,
                                          'rate', round(returned::numeric / nullif(eligible, 0), 3)) order by day_n)
      from r),

    -- People grouped by the week they first opened the app, and the share who came back in each of the next four weeks.
    'cohorts', (
      with firsts as (select user_id, date_trunc('week', min(day))::date as cohort from use_days group by user_id),
      w as (
        select distinct u.user_id, f.cohort, (date_trunc('week', u.day)::date - f.cohort) / 7 as week
        from use_days u join firsts f using (user_id)
      ),
      now_week as (select date_trunc('week', t.today)::date as wk from t),
      q as (
        select w.cohort,
               count(*) filter (where week = 0) as people,
               case when w.cohort + 7 <= (select wk from now_week) then round(count(*) filter (where week = 1)::numeric / nullif(count(*) filter (where week = 0), 0), 3) end as week_1,
               case when w.cohort + 14 <= (select wk from now_week) then round(count(*) filter (where week = 2)::numeric / nullif(count(*) filter (where week = 0), 0), 3) end as week_2,
               case when w.cohort + 21 <= (select wk from now_week) then round(count(*) filter (where week = 3)::numeric / nullif(count(*) filter (where week = 0), 0), 3) end as week_3,
               case when w.cohort + 28 <= (select wk from now_week) then round(count(*) filter (where week = 4)::numeric / nullif(count(*) filter (where week = 0), 0), 3) end as week_4
        from w group by w.cohort order by w.cohort desc limit 12
      )
      select jsonb_agg(to_jsonb(q) order by q.cohort desc) from q)
  )
  from t;
$$;

revoke all on function public.usage_dashboard() from public, anon, authenticated;
grant execute on function public.usage_dashboard() to service_role;
