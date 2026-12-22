-- Manual opt-in for account deletion requests. An operator processes requests.
begin;
create table if not exists public.account_deletion_requests(
  owner uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  requested_at timestamptz not null default now()
);
alter table public.account_deletion_requests enable row level security;
revoke all on public.account_deletion_requests from public,anon,authenticated;
grant select,insert(owner),delete on public.account_deletion_requests to authenticated;
drop policy if exists manage_own_request on public.account_deletion_requests;
create policy manage_own_request on public.account_deletion_requests
  for all to authenticated using (owner=auth.uid()) with check (owner=auth.uid());
notify pgrst,'reload schema';
commit;
