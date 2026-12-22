# Work groups · test guide

## Supabase setup

Use the same project as the signed-in app. A working Connect flow, public.profiles with display_name, live_chat_setup.sql and connection_history_setup.sql are prerequisites. Test on a project copy first.

1. In Supabase open **SQL Editor → New query**. Run the following read-only preflight.

   ```sql
   select to_regclass('public.connection_requests') as connections,
          to_regnamespace('veyra_groups') as existing_groups,
          exists(select 1 from information_schema.columns
                 where table_schema='public' and table_name='profiles'
                 and column_name='display_name') as profile_names;
   ```
2. Expect connection_requests, an empty existing_groups value on first installation and true. Review any pre-existing schema before using it.
3. Run the complete [work_groups.sql](../supabase/work_groups.sql). It creates a private schema, three tables with row-level security and no client table grants, an authenticated RPC with explicit membership checks, and a disconnect trigger. Keep the private schema outside exposed schemas. No new buckets, publication settings, AI keys, redirects or Edge Functions are required.
4. To suspend access, run [work_groups.rollback.sql](../supabase/work_groups.rollback.sql). It revokes RPC execution and retains history. The disconnect trigger stays active. Reapply the original script to resume.

## Try it with two accounts

- Restart the web host with bash tool/stop_web.sh followed by bash tool/run_web.sh in the project root. Rebuild mobile with bash tool/run_dev.sh on a connected development device.
- In separate browser profiles or on two devices, sign in with different Google accounts. Request and accept a connection in Connect. Profile should show each account as the root of its own tree.
- In Spaces create a group. The owner can invite an existing connection from the members panel. Use the speech bubble to open the discussion. Post an initial decision using the plus button.
- Refresh Spaces on the second device. Confirm the invitation shows only the group name and host until accepted. Once joined, read the earlier decision, post a next step and check both filters. Next steps are messages, with no automatic task assignment.
- Test leaving, reinviting and removing. Disconnecting from the owner withdraws both pending invitations and active membership. Reconnecting does not restore access automatically. Non-owner peers in a group can see one another’s names and posts without needing separate direct connections.
- Only the owner can invite or remove participants. Members cannot erase group history by leaving. There is no ownership transfer. Deleting the owner’s auth account cascades to owned groups. Review this lifecycle before production use.

## Boundaries and checks

The active foreground group refreshes every eight seconds and the group list every 30 seconds. Use refresh for immediate checks. This is polling, with ordinary Supabase request and transfer usage. There are no background group notifications. Older posts load in batches of 50. Loss of membership blocks later server reads. Already displayed data can remain visible until the next successful access check.

The new interface removes Studio from navigation, search, cloud loading and the local web proxy. The RAG API no longer serves Studio or brief routes. Previously shared pages may still be visible to old clients until an administrator applies [retire_studio.sql](../supabase/retire_studio.sql). This preserves the stored records.

Local verification used PostgreSQL 16 with simulated Supabase roles and synthetic accounts. [SQL tests](../supabase/tests/work_groups.sql) cover refusals, membership, duplicate post IDs, filtering and disconnects. Run only in disposable fixtures with the pilot roles. [Flutter tests](../test/work_groups_test.dart) exercise the tree and group controls with a fake repository. Hosted OAuth, PostgREST and real phone delivery still require live testing.
