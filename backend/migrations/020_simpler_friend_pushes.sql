-- 29 Dec 2026 (build 1.1 (19)): friends' notifications are only for what someone says out loud.
-- * "Sam is at Foco" only when Sam says they're here (the app sends notify = true), never for automatic check-in.
-- * New: "Sam isn't coming" when someone who was joining you backs out before getting there.
-- * No side of the room in notifications: the app no longer asks which side you're on.
-- * Close friends are gone from the app: "close friends only" settings now mean everyone, and arrivals default to on.
-- Run once on the live project (schema.sql already includes it).

update public.notify_settings set going = 'all' where going = 'close';
update public.notify_settings set arrivals = 'all' where arrivals = 'close';
alter table public.notify_settings alter column arrivals set default 'all';

create or replace function public.wants(u uuid, what text, about uuid default null) returns boolean
language sql stable security definer set search_path = public as $$
  select case what
    when 'going'    then coalesce(s.going, 'all') <> 'off'
    when 'arrivals' then coalesce(s.arrivals, 'all') <> 'off'
    when 'joins'    then coalesce(s.joins, true)
    when 'plans'    then coalesce(s.plans, true)
    when 'groups'   then coalesce(s.groups, true)
    when 'messages' then coalesce(s.messages, true)
    else false
  end
  from (select 1) one left join notify_settings s on s.user_id = u;
$$;

create or replace function public.push_checkin() returns trigger
language plpgsql security definer set search_path = public, private as $$
declare
  who text;
  whom uuid[];
begin
  -- Only a new check-in or a new "going soon" notifies, not picking a room.
  if not (tg_op = 'INSERT' or new.started_at is distinct from old.started_at) or new.expires_at <= now() then
    return new;
  end if;
  select first_name(name) into who from profiles where id = new.user_id;

  if new.joining is not null and new.joining <> new.user_id and are_friends(new.joining, new.user_id)
     and not is_blocked(new.joining, new.user_id) and wants(new.joining, 'joins') then
    perform queue_push(array[new.joining], who || ' is joining you',
                       case when new.eta is null then 'At Foco now' else 'At Foco around ' || clock(new.eta) end,
                       '{"tab": "together"}', null, 'join');
  end if;

  -- Only out loud: going soon, or saying you're here. Automatic check-in tells nobody.
  if not new.notify then
    return new;
  end if;

  select array_agg(f) into whom from friends_of(new.user_id) f
  where f is distinct from new.joining and not is_blocked(f, new.user_id)
    and wants(f, case when new.eta is null then 'arrivals' else 'going' end, new.user_id);

  -- At most one "going" and one "at Foco" notification per person every 20 minutes, however often they tap.
  if new.eta is not null
     and not exists (select 1 from push_queue q where q.sender = new.user_id and q.kind = 'going' and q.created_at > now() - interval '20 minutes') then
    perform queue_push(whom, who || ' is going to Foco', 'Around ' || clock(new.eta),
                       '{"tab": "together"}', null, 'going');
  elsif new.eta is null
     and not exists (select 1 from push_queue q where q.sender = new.user_id and q.kind = 'arrival' and q.created_at > now() - interval '20 minutes') then
    perform queue_push(whom, who || ' is at Foco', 'Just got there', '{"tab": "together"}', null, 'arrival');
  end if;
  return new;
end $$;

-- Someone on their way to join you calls it off ("Not going"): you hear so. Not when they arrive (that replaces the
-- row instead of deleting it), and not once their plan has run out.
create or replace function public.push_join_cancelled() returns trigger
language plpgsql security definer set search_path = public, private as $$
declare who text;
begin
  if old.joining is null or old.joining = old.user_id or old.eta is null or old.expires_at <= now() then
    return old;
  end if;
  if are_friends(old.joining, old.user_id) and not is_blocked(old.joining, old.user_id) and wants(old.joining, 'joins') then
    select first_name(name) into who from profiles where id = old.user_id;
    perform queue_push(array[old.joining], who || ' isn''t coming', 'No longer joining you at Foco',
                       '{"tab": "together"}', null, 'join_cancelled');
  end if;
  return old;
end $$;

drop trigger if exists checkins_join_cancelled on public.checkins;
create trigger checkins_join_cancelled after delete on public.checkins
  for each row execute function public.push_join_cancelled();
