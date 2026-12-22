-- Preserve chats and connection scoped history when people disconnect.
-- Run in Supabase SQL Editor after live_chat_setup.sql.

alter table public.connection_requests
  drop constraint if exists connection_requests_status_check;
alter table public.connection_requests
  add constraint connection_requests_status_check
  check (status in ('pending', 'accepted', 'disconnected'));

create or replace function public.veyra_protect_connection_request()
returns trigger language plpgsql set search_path = '' as $$
begin
  if old.status = 'accepted'
     and new.status = 'disconnected'
     and auth.uid() in (old.requester_id, old.recipient_id)
     and new.requester_id = old.requester_id
     and new.recipient_id = old.recipient_id then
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
    new.accepted_at := now();
    return new;
  end if;

  raise exception 'This connection change is not allowed';
end;
$$;

drop policy if exists "Veyra participants manage connection history"
  on public.connection_requests;
create policy "Veyra participants manage connection history"
on public.connection_requests for update to authenticated
using (
  auth.uid() in (requester_id, recipient_id)
  and status in ('accepted', 'disconnected')
)
with check (
  auth.uid() in (requester_id, recipient_id)
  and status in ('pending', 'disconnected')
);

grant update on public.connection_requests to authenticated;
