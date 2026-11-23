-- 23 Nov 2026: the usage numbers for stats.ethantraister.com, in one read-only call. Counts only, no names.
-- Only the service role can run it: the stats Worker calls it with the secret key, never a browser.
-- Run once on the live project (schema.sql already includes it).

create or replace function public.usage_dashboard() returns jsonb
language sql stable security definer set search_path = '' as $$
  with t as (select (now() at time zone 'America/New_York')::date as today)
  select jsonb_build_object(
    'generated_at', now(),

    -- Sign-ups, people active today / 7 / 30 days, and daily ÷ monthly actives.
    'headline', (
      with u as (select user_id, day from public.usage_days),
      since as (select min(day) as d from u),
      daily as (
        select g::date as day, (select count(distinct u.user_id) from u where u.day = g::date) as people
        from t, since, generate_series(greatest(t.today - 6, coalesce(since.d, t.today)), t.today, interval '1 day') g
      ),
      mau as (select count(distinct u.user_id) as n from u, t where u.day > t.today - 30)
      select jsonb_agg(to_jsonb(q)) from (select
        (select count(*) from public.profiles) as students,
        (select count(*) from public.profiles, t where (created_at at time zone 'America/New_York')::date > t.today - 7) as new_7d,
        (select count(*) from public.profiles, t where (created_at at time zone 'America/New_York')::date between t.today - 13 and t.today - 7) as new_prev_7d,
        (select count(distinct u.user_id) from u, t where u.day = t.today) as active_today,
        (select count(distinct u.user_id) from u, t where u.day > t.today - 7) as active_7d,
        (select count(distinct u.user_id) from u, t where u.day between t.today - 13 and t.today - 7) as active_prev_7d,
        (select n from mau) as active_30d,
        (select round(avg(people), 2) from daily) as avg_daily_7d,
        (select round(avg(people) / nullif((select n from mau), 0), 3) from daily) as stickiness,
        (select d from since) as counting_since) q),

    -- The last 7 days against the 7 before.
    'weekly', (
      with m as (
        select 1 as sort, (created_at at time zone 'America/New_York')::date as day, 1 as n from public.profiles
        union all select 2, day, 1 from public.usage_days where feature = 'open'
        union all select 3, (created_at at time zone 'America/New_York')::date, 1 from public.plans
        union all select 4, (pm.updated_at at time zone 'America/New_York')::date, 1
          from public.plan_members pm join public.plans p on p.id = pm.plan_id where pm.user_id <> p.host
        union all select 5, (created_at at time zone 'America/New_York')::date, 1 from public.friendships where status = 'accepted'
        union all select 6, day, 1 from public.usage_days where feature in ('checkin', 'auto_checkin')
        union all select 7, day, 1 from public.usage_days where feature = 'going_soon'
        union all select 8, (created_at at time zone 'America/New_York')::date, 1 from public.groups
        union all select 9, (sent_at at time zone 'America/New_York')::date, coalesce(cardinality(recipients), 0)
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
      with p as (select (created_at at time zone 'America/New_York')::date as day from public.profiles),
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
        from t, generate_series(greatest(coalesce((select min(day) from public.usage_days), t.today), t.today - 29), t.today, interval '1 day') g
      )
      select jsonb_agg(jsonb_build_object('day', days.day,
                                          'people', (select count(distinct u.user_id) from public.usage_days u where u.day = days.day))
                       order by days.day)
      from days),

    -- People who used each feature at least once in the last 7 days.
    'features', (
      select jsonb_agg(to_jsonb(q) order by q.people desc, q.person_days desc, q.feature) from (
        select f.feature, count(distinct u.user_id) as people, count(u.user_id) as person_days
        from unnest(array['open', 'menu', 'together', 'going_soon', 'join', 'checkin', 'auto_checkin', 'plan', 'rsvp',
                          'alert', 'friend', 'group']) as f(feature)
        left join public.usage_days u on u.feature = f.feature and u.day > (select today from t) - 7
        group by f.feature) q),

    -- Students grouped by how many accepted friends they have.
    'friends', (
      with f as (
        select requester as id from public.friendships where status = 'accepted'
        union all
        select addressee from public.friendships where status = 'accepted'
      ),
      c as (select p.id, count(f.id) as friends from public.profiles p left join f on f.id = p.id group by p.id)
      select jsonb_agg(jsonb_build_object('bucket', bucket, 'students', students, 'share', share) order by sort) from (
        select b.bucket, b.sort, count(c.id) as students,
               round(count(c.id)::numeric / nullif((select count(*) from c), 0), 3) as share
        from (values ('No friends yet', 0, 0, 0), ('1–2 friends', 1, 1, 2), ('3–6 friends', 2, 3, 6),
                     ('7 or more', 3, 7, 1000000)) as b(bucket, sort, lo, hi)
        left join c on c.friends between b.lo and b.hi
        group by b.bucket, b.sort) q),

    -- Of people who first opened the app at least N days ago, how many opened it again exactly N days later.
    'retention', (
      with firsts as (select user_id, min(day) as first_day from public.usage_days group by user_id),
      r as (
        select n.n as day_n,
               count(f.user_id) filter (where f.first_day <= t.today - n.n) as eligible,
               count(f.user_id) filter (where f.first_day <= t.today - n.n and exists (
                 select 1 from public.usage_days u where u.user_id = f.user_id and u.day = f.first_day + n.n)) as returned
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
      with firsts as (select user_id, date_trunc('week', min(day))::date as cohort from public.usage_days group by user_id),
      w as (
        select distinct u.user_id, f.cohort, (date_trunc('week', u.day)::date - f.cohort) / 7 as week
        from public.usage_days u join firsts f using (user_id)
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
