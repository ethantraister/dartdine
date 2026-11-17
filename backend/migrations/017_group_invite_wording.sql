-- 17 Nov 2026: group invites no longer mention chat (chats were removed). Only the wording changes.
-- Run once on the live project (schema.sql already includes it).

create or replace function public.push_group_invite() returns trigger
language plpgsql security definer set search_path = public, private as $$
begin
  if new.status = 'invited' and wants(new.user_id, 'groups') then
    perform queue_push(array[new.user_id],
                       coalesce((select first_name(name) from profiles where id = new.invited_by), 'Someone')
                         || ' invited you to ' || (select name from groups where id = new.group_id),
                       'Join to see the group''s meal plans.',
                       '{"tab": "together"}');
  end if;
  return new;
end $$;
