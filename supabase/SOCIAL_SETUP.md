# Social database setup

Use the same Supabase project that already contains Veyra profiles and direct messages.

## 1. Backup and inspect

In the Supabase dashboard, open **Database → Backups** and create or download a backup using the options available to your project. If a dashboard backup is unavailable, use `pg_dump` from a trusted administrator workstation with the project's database connection string. Keep the backup encrypted and outside Git. Include all application schemas and storage objects referenced by old records. Do not use the Flutter publishable key for database administration.

Run this read-only inventory in SQL Editor.

```sql
select schemaname, tablename
from pg_tables
where schemaname in ('public','veyra_ai','veyra_access','veyra_groups')
order by 1,2;
```

Preserve Auth users, profiles, connection_requests, direct_messages, account-deletion requests, push tokens, chat mutes, chat activity and veyra_groups. These are reused by the social application.

## 2. Install the new schema

Open **SQL Editor → New query**. Paste and run [social_network.sql](social_network.sql). It creates the social tables, private media bucket, policies, indexes, notifications, rate limit and Realtime publication entries. It expects the existing Veyra profile and accepted-connection schema. It is a one-time transaction.

If the original group migration is installed, run [social_group_privacy.sql](social_group_privacy.sql) next. On a fresh project, install [work_groups.sql](work_groups.sql) first.

Run [chat_presence_push.sql](chat_presence_push.sql) after the social migration to install or refresh chat presence, mute and device token permissions. This replaces the old combined feature migration. The notification Edge Function handles direct messages. Redeploy it if using Firebase push.

## 3. Verify before retirement

Rebuild Flutter and sign in with two synthetic accounts. Post a test update, like and reply from the second account, check both notification views, and bookmark the post. Switch its visibility, enable private account mode and block the other account. Confirm the hidden post and profile disappear and message access is denied. Test the image upload with a small non-sensitive image.

## 4. Archive the old schemas and tables

After backup and verification, run [social_cleanup.sql](social_cleanup.sql) separately. The eleven known old public tables move to administrator-only `veyra_legacy`. If present, retrieval and AI access schemas are renamed to `veyra_legacy_ai` and `veyra_legacy_access` and their public API permissions are revoked. Existing foreign keys and records remain available to the database administrator. No DROP CASCADE is required.

The archive is a reversible way to remove unwanted tables from the active public schema while preserving old user content. Permanent deletion is a separate decision after backup validation. Keep the known social, messaging, authentication and group tables intact.

No hosted SQL has been executed by the local implementation. Run the scripts through the dashboard using your authorized database administrator account.
