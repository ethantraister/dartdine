-- 30 Dec 2026: a bell next to each friend (Ethan). It decides whether that friend saying they're going to Foco, or
-- that they're there, notifies you. On for everyone to start; a row here means you turned that friend's bell off.
-- Nobody else can see it (no labels, nothing like close friends). Someone joining you, or backing out, still tells you.
-- Run once on the live project (schema.sql already includes it). The app shows the bells only once this table exists.

create table if not exists public.friend_alerts_off (
  user_id     uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  friend_id   uuid not null references public.profiles (id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (user_id, friend_id),
  check (user_id <> friend_id)
);
alter table public.friend_alerts_off enable row level security;
drop policy if exists friend_alerts_off_own on public.friend_alerts_off;
create policy friend_alerts_off_own on public.friend_alerts_off for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
revoke all on public.friend_alerts_off from anon, authenticated;
grant select, insert, delete on public.friend_alerts_off to authenticated;

-- Unfriending clears the bell both ways, so becoming friends again starts with it on.
create or replace function public.forget_friend_alerts() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  delete from friend_alerts_off
  where (user_id = old.requester and friend_id = old.addressee) or (user_id = old.addressee and friend_id = old.requester);
  return old;
end $$;
revoke execute on function public.forget_friend_alerts() from public, anon, authenticated;
drop trigger if exists friendships_forget_alerts on public.friendships;
create trigger friendships_forget_alerts after delete on public.friendships
  for each row execute function public.forget_friend_alerts();

-- Going to Foco and "I'm at Foco" skip whoever turned this friend's bell off (as migration 020, plus that one line).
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
    and wants(f, case when new.eta is null then 'arrivals' else 'going' end, new.user_id)
    and not exists (select 1 from friend_alerts_off o where o.user_id = f and o.friend_id = new.user_id);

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
