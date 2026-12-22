-- Run only after exporting legacy data and verifying the new social client.
-- Remove legacy features from exposed schemas while preserving rows in an administrator-only archive.
begin;
create schema if not exists veyra_legacy;
revoke all on schema veyra_legacy from public,anon,authenticated;
do $$ declare t text; begin
 foreach t in array array['studio_items','circles','circle_members','circle_posts','post_replies','post_reactions','capsules','capsule_views','capsule_replies','group_memory','vault_metadata'] loop
 if to_regclass('public.'||t) is not null then
 execute format('alter table public.%I set schema veyra_legacy',t);
 execute format('revoke all on veyra_legacy.%I from public,anon,authenticated',t);
 end if;
 end loop;
end $$;
-- Revoke obsolete API functions before archiving retrieval schemas. Retain their data for backup.
do $$ declare f record; t record; begin
 for f in select p.oid::regprocedure as signature from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and (left(p.proname,4)='rag_' or p.proname in ('veya_ticket','veya_controls','veya_exchange','veya_data','make_circle','veyra_is_circle_member')) loop
 execute format('revoke all on function %s from public,anon,authenticated',f.signature);
 end loop;
 for t in select nspname from pg_namespace where nspname in ('veyra_ai','veyra_access') loop
 execute format('revoke all on schema %I from public,anon,authenticated',t.nspname);
 execute format('revoke all on all tables in schema %I from public,anon,authenticated',t.nspname);
 execute format('revoke all on all functions in schema %I from public,anon,authenticated',t.nspname);
 end loop;
 if to_regnamespace('veyra_ai') is not null then alter schema veyra_ai rename to veyra_legacy_ai; end if;
 if to_regnamespace('veyra_access') is not null then alter schema veyra_access rename to veyra_legacy_access; end if;
end $$;
notify pgrst,'reload schema';
commit;
