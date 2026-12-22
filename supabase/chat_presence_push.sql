-- Idempotent chat-only infrastructure. Apply after the social and live chat migrations.
begin;
create table if not exists public.device_push_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  token text not null unique,
  platform text not null check (platform in ('android','ios')),
  created_at timestamptz not null default now()
);


alter table public.device_push_tokens enable row level security;
grant select,insert,update,delete on public.device_push_tokens to authenticated;
drop policy if exists "users manage own push tokens" on public.device_push_tokens;
create policy "users manage own push tokens" on public.device_push_tokens for all to authenticated
using (user_id = auth.uid()) with check (user_id = auth.uid());

alter table public.device_push_tokens add column if not exists previews boolean default false;
create table if not exists public.chat_mutes(
 user_id uuid references auth.users on delete cascade default auth.uid(), target uuid, primary key(user_id,target));
create table if not exists public.chat_activity(
 user_id uuid primary key references auth.users on delete cascade default auth.uid(),
 seen timestamptz default now(), visible boolean default true, active boolean default true);
alter table public.chat_activity enable row level security;
alter table public.chat_mutes enable row level security;
grant select,insert,update,delete on public.chat_activity,public.chat_mutes to authenticated;
drop policy if exists "activity owner" on public.chat_activity;
create policy "activity owner" on public.chat_activity for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
drop policy if exists "visible activity" on public.chat_activity;
create policy "visible activity" on public.chat_activity for select to authenticated using(visible);
drop policy if exists "manage mutes" on public.chat_mutes;
create policy "manage mutes" on public.chat_mutes for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());


grant select on public.device_push_tokens,public.chat_mutes,public.connection_requests,public.direct_messages,public.blocked_users to service_role;
revoke update on public.direct_messages,public.connection_requests from authenticated,anon,public;
grant update(body,edited) on public.direct_messages to authenticated;
grant update(status) on public.connection_requests to authenticated;
-- Reconnect can switch the requester and recipient in the existing protected row.
grant update(requester_id,recipient_id,created_at) on public.connection_requests to authenticated;
create or replace function public.veyra_protect_connection_request()
returns trigger language plpgsql set search_path = '' as $$
begin
  if old.status = 'accepted'
     and new.status = 'disconnected'
     and auth.uid() in (old.requester_id, old.recipient_id)
     and new.requester_id = old.requester_id
     and new.recipient_id = old.recipient_id then
    new.created_at := old.created_at;
    new.accepted_at := old.accepted_at;
    return new;
  end if;

  if old.status = 'disconnected'
     and new.status = 'pending'
     and auth.uid() = new.requester_id
     and ((new.requester_id = old.requester_id and new.recipient_id = old.recipient_id)
       or (new.requester_id = old.recipient_id and new.recipient_id = old.requester_id)) then
    new.created_at := now();
    new.accepted_at := null;
    return new;
  end if;

  if old.status = 'pending'
     and new.status = 'accepted'
     and auth.uid() = old.recipient_id
     and new.requester_id = old.requester_id
     and new.recipient_id = old.recipient_id then
    new.created_at := old.created_at;
    new.accepted_at := now();
    return new;
  end if;

  raise exception 'This connection change is not allowed';
end;
$$;


revoke insert on public.connection_requests,public.direct_messages from authenticated,anon,public;
grant insert(requester_id,recipient_id) on public.connection_requests to authenticated;
grant insert(id,connection_id,sender_id,body) on public.direct_messages to authenticated;
drop policy if exists social_activity_block on public.chat_activity;
create policy social_activity_block on public.chat_activity as restrictive for select to authenticated
using (not public.social_blocked(user_id,auth.uid()));
do $$ begin
 if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='chat_mutes') then
   alter publication supabase_realtime add table public.chat_mutes;
 end if;
end $$;
create or replace function public.veyra_activity(online boolean) returns void language sql set search_path='' as $$
 insert into public.chat_activity(user_id,active) values(auth.uid(),online)
 on conflict(user_id) do update set seen=now(),active=excluded.active;
$$;
grant execute on function public.veyra_activity(boolean) to authenticated;
notify pgrst,'reload schema';
commit;
