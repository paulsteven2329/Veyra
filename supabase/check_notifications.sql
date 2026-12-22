-- Read-only diagnostics for the Supabase SQL Editor. No token values returned.
select relrowsecurity as rls_enabled,
  has_table_privilege('authenticated',oid,'SELECT') as can_select,
  has_table_privilege('authenticated',oid,'INSERT') as can_insert,
  has_table_privilege('authenticated',oid,'UPDATE') as can_update,
  has_table_privilege('authenticated',oid,'DELETE') as can_delete,
  has_table_privilege('service_role',oid,'SELECT') as sender_can_read,
  exists (select from pg_policies where schemaname='public'
    and tablename='device_push_tokens' and policyname='users manage own push tokens'
    and cmd='ALL' and 'authenticated'=any(roles)) as owner_policy_present,
  (select count(*) from public.device_push_tokens) as registered_devices
from pg_class where oid='public.device_push_tokens'::regclass;
