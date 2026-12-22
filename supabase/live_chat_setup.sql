-- Veyra: authenticated discovery, connection requests, and direct messages.
-- Run this once in Supabase Dashboard > SQL Editor.

-- Signed-in users can discover profiles. Profile writes remain owner-only.
alter table public.profiles enable row level security;
drop policy if exists "Veyra profiles are discoverable" on public.profiles;
create policy "Veyra profiles are discoverable"
on public.profiles for select to authenticated using (true);
drop policy if exists "Veyra users create own profile" on public.profiles;
create policy "Veyra users create own profile"
on public.profiles for insert to authenticated with check (id = auth.uid());
drop policy if exists "Veyra users update own profile" on public.profiles;
create policy "Veyra users update own profile"
on public.profiles for update to authenticated
using (id = auth.uid()) with check (id = auth.uid());

create table if not exists public.connection_requests (
  id uuid primary key default gen_random_uuid(),
  requester_id uuid not null references auth.users(id) on delete cascade,
  recipient_id uuid not null references auth.users(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'accepted')),
  created_at timestamptz not null default now(),
  accepted_at timestamptz,
  constraint connection_requests_not_self check (requester_id <> recipient_id)
);

create unique index if not exists connection_requests_one_per_pair
on public.connection_requests (
  least(requester_id, recipient_id), greatest(requester_id, recipient_id)
);
create index if not exists connection_requests_requester_idx
on public.connection_requests (requester_id, status);
create index if not exists connection_requests_recipient_idx
on public.connection_requests (recipient_id, status);

create or replace function public.veyra_protect_connection_request()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.requester_id <> old.requester_id
     or new.recipient_id <> old.recipient_id
     or new.created_at <> old.created_at then
    raise exception 'Connection participants cannot be changed';
  end if;
  if old.status <> 'pending' or new.status <> 'accepted'
     or auth.uid() <> old.recipient_id then
    raise exception 'Only the recipient can accept a pending request';
  end if;
  new.accepted_at := now();
  return new;
end;
$$;

drop trigger if exists veyra_protect_connection_request on public.connection_requests;
create trigger veyra_protect_connection_request
before update on public.connection_requests
for each row execute function public.veyra_protect_connection_request();

alter table public.connection_requests enable row level security;
drop policy if exists "Veyra read own connection requests" on public.connection_requests;
create policy "Veyra read own connection requests"
on public.connection_requests for select to authenticated
using (requester_id = auth.uid() or recipient_id = auth.uid());
drop policy if exists "Veyra send connection requests" on public.connection_requests;
create policy "Veyra send connection requests"
on public.connection_requests for insert to authenticated
with check (requester_id = auth.uid() and recipient_id <> auth.uid() and status = 'pending');
drop policy if exists "Veyra recipient accepts requests" on public.connection_requests;
create policy "Veyra recipient accepts requests"
on public.connection_requests for update to authenticated
using (recipient_id = auth.uid() and status = 'pending')
with check (recipient_id = auth.uid() and status = 'accepted');

create table if not exists public.direct_messages (
  id uuid primary key default gen_random_uuid(),
  connection_id uuid not null references public.connection_requests(id) on delete cascade,
  sender_id uuid not null references auth.users(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 10000),
  created_at timestamptz not null default now(),
  edited boolean not null default false
);
grant select on public.profiles to authenticated;
grant insert, update, select on public.connection_requests to authenticated;
grant select, insert, update, delete on public.direct_messages to authenticated;
create index if not exists direct_messages_connection_time_idx
on public.direct_messages (connection_id, created_at desc);

create or replace function public.veyra_connection_is_accepted(connection uuid)
returns boolean language sql stable security invoker set search_path = '' as $$
  select exists (
    select 1 from public.connection_requests r
    where r.id = connection and r.status = 'accepted'
      and (r.requester_id = (select auth.uid()) or r.recipient_id = (select auth.uid()))
  );
$$;

alter table public.direct_messages enable row level security;
drop policy if exists "Veyra read accepted conversation messages" on public.direct_messages;
create policy "Veyra read accepted conversation messages"
on public.direct_messages for select to authenticated
using (public.veyra_connection_is_accepted(connection_id));
drop policy if exists "Veyra send to accepted connections" on public.direct_messages;
create policy "Veyra send to accepted connections"
on public.direct_messages for insert to authenticated
with check (sender_id = auth.uid() and public.veyra_connection_is_accepted(connection_id));
drop policy if exists "Veyra edit own accepted messages" on public.direct_messages;
create policy "Veyra edit own accepted messages"
on public.direct_messages for update to authenticated
using (sender_id = auth.uid() and public.veyra_connection_is_accepted(connection_id))
with check (sender_id = auth.uid() and public.veyra_connection_is_accepted(connection_id));
drop policy if exists "Veyra delete own accepted messages" on public.direct_messages;
create policy "Veyra delete own accepted messages"
on public.direct_messages for delete to authenticated
using (sender_id = auth.uid() and public.veyra_connection_is_accepted(connection_id));

-- Realtime table streams in the Flutter client need these tables in the publication.
do $$ begin
  alter publication supabase_realtime add table public.profiles;
exception when duplicate_object then null;
end $$;
do $$ begin
  alter publication supabase_realtime add table public.connection_requests;
exception when duplicate_object then null;
end $$;
do $$ begin
  alter publication supabase_realtime add table public.direct_messages;
exception when duplicate_object then null;
end $$;
