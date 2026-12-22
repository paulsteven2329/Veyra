-- Run once in Supabase SQL Editor to enable profile bios.
alter table public.profiles
  add column if not exists bio text not null default '';

grant update (bio, display_name, username, avatar_path)
  on public.profiles to authenticated;
