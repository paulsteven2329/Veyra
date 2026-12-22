-- Apply after live_chat_setup.sql and connection_history_setup.sql.
begin;
alter table public.profiles add column if not exists bio text default '';
alter table public.profiles add column if not exists private_account boolean not null default false;
alter table public.profiles add column if not exists website text default '';
alter table public.profiles add column if not exists location text default '';
grant update(private_account,website,location,bio) on public.profiles to authenticated;
create table if not exists public.followers (
 follower_id uuid references public.profiles(id) on delete cascade,
 followed_id uuid references public.profiles(id) on delete cascade,
 created_at timestamptz not null default now(),
 primary key(follower_id,followed_id), check(follower_id<>followed_id)
);
create table if not exists public.blocked_users (
 owner_id uuid references public.profiles(id) on delete cascade,
 user_id uuid references public.profiles(id) on delete cascade,
 primary key(owner_id,user_id),check(owner_id<>user_id)
);
create table if not exists public.muted_users (like public.blocked_users including all);
alter table public.muted_users drop constraint if exists muted_users_owner_id_fkey;
alter table public.muted_users add foreign key(owner_id) references public.profiles(id) on delete cascade;
alter table public.muted_users drop constraint if exists muted_users_user_id_fkey;
alter table public.muted_users add foreign key(user_id) references public.profiles(id) on delete cascade;
create or replace function public.social_blocked(a uuid,b uuid) returns boolean
language sql stable security definer set search_path='' as $$
 select (auth.uid() is null or auth.uid() in (a,b)) and exists(select 1 from public.blocked_users where (owner_id=a and user_id=b) or (owner_id=b and user_id=a))
$$;
create table if not exists public.posts (
 id uuid primary key default gen_random_uuid(), author_id uuid not null references public.profiles(id) on delete cascade default auth.uid(),
 body text not null check(length(trim(body)) between 1 and 4000),
 visibility text not null default 'public' check(visibility in ('public','followers','connections','private')),
 parent_id uuid references public.posts(id) on delete cascade,
 quote_id uuid references public.posts(id) on delete set null,
 created_at timestamptz not null default now()
);
create table if not exists public.post_media (
 post_id uuid primary key references public.posts(id) on delete cascade,
 path text not null unique check(path ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}/image\.(png|jpg|jpeg|webp)$')
);
alter table public.post_media enable row level security;
revoke all on public.post_media from public,anon,authenticated;
grant select,insert on public.post_media to authenticated;
create index if not exists social_posts_time on public.posts(created_at desc,id desc);
create index if not exists social_posts_author on public.posts(author_id,created_at desc);
create unique index if not exists social_repost_once on public.posts(author_id,quote_id) where quote_id is not null and body='Reposted';
create index if not exists social_posts_parent on public.posts(parent_id);
create table if not exists public.post_likes (post_id uuid references public.posts(id) on delete cascade,user_id uuid references public.profiles(id) on delete cascade default auth.uid(),primary key(post_id,user_id));
create table if not exists public.bookmarks (post_id uuid references public.posts(id) on delete cascade,user_id uuid references public.profiles(id) on delete cascade default auth.uid(),primary key(post_id,user_id));
create table if not exists public.social_reports (
 id uuid primary key default gen_random_uuid(), reporter_id uuid not null references public.profiles(id) on delete cascade default auth.uid(),post_id uuid references public.posts(id) on delete cascade, reason text not null check(length(reason) between 1 and 500),created_at timestamptz default now(),unique(reporter_id,post_id)
);
create table if not exists public.social_notifications (
 id uuid primary key default gen_random_uuid(),recipient_id uuid not null references public.profiles(id) on delete cascade,actor_id uuid not null references public.profiles(id) on delete cascade,kind text not null,post_id uuid references public.posts(id) on delete cascade,created_at timestamptz not null default now(),read_at timestamptz
);
create index if not exists social_notifications_recipient on public.social_notifications(recipient_id,created_at desc);
create or replace function public.social_can_view(a uuid,v text) returns boolean language sql stable security definer set search_path='' as $$
 select a=auth.uid() or (auth.uid() is not null and not public.social_blocked(a,auth.uid()) and
 (v='public' and not exists(select 1 from public.profiles where id=a and private_account)
 or v in ('public','followers') and exists(select 1 from public.followers where follower_id=auth.uid() and followed_id=a) and not exists(select 1 from public.profiles where id=a and private_account)
 or v in ('public','followers','connections') and exists(select 1 from public.connection_requests where status='accepted' and ((requester_id=a and recipient_id=auth.uid()) or (recipient_id=a and requester_id=auth.uid())))))
$$;
do $$ declare t text; begin
 foreach t in array array['followers','blocked_users','muted_users','posts','post_likes','bookmarks','social_reports','social_notifications'] loop
 execute format('alter table public.%I enable row level security',t);
 execute format('revoke all on public.%I from anon,authenticated',t);
 end loop;
end $$;
grant select,insert,delete on public.followers,public.blocked_users,public.muted_users,public.post_likes,public.bookmarks to authenticated;
grant select,delete on public.posts to authenticated;
grant insert(id,body,visibility,parent_id,quote_id) on public.posts to authenticated;
grant update(body,visibility) on public.posts to authenticated;
grant select,insert on public.social_reports to authenticated;
grant select on public.social_notifications to authenticated;
grant update(read_at) on public.social_notifications to authenticated;
create policy social_read_posts on public.posts for select to authenticated using(public.social_can_view(author_id,visibility));
create or replace function public.social_readable_post(p uuid) returns boolean language sql stable security definer set search_path='' as $$ select exists(select 1 from public.posts where id=p and public.social_can_view(author_id,visibility)) $$;
create policy social_create_posts on public.posts for insert to authenticated with check(author_id=auth.uid() and (parent_id is null or public.social_readable_post(parent_id)) and (quote_id is null or public.social_readable_post(quote_id)));
create policy social_media_read on public.post_media for select to authenticated using(public.social_readable_post(post_id));
create policy social_media_insert on public.post_media for insert to authenticated with check(
 path like auth.uid()::text||'/'||post_id::text||'/image.%'
 and exists(select 1 from public.posts p where p.id=post_id and p.author_id=auth.uid()));
create policy social_edit_posts on public.posts for update to authenticated using(author_id=auth.uid()) with check(author_id=auth.uid());
create policy social_delete_posts on public.posts for delete to authenticated using(author_id=auth.uid());
create policy social_follow_read on public.followers for select to authenticated using((follower_id=auth.uid() or followed_id=auth.uid()) and not public.social_blocked(follower_id,followed_id));
create policy social_follow_add on public.followers for insert to authenticated with check(follower_id=auth.uid() and not public.social_blocked(follower_id,followed_id));
create policy social_follow_remove on public.followers for delete to authenticated using(follower_id=auth.uid());
create policy social_blocks on public.blocked_users for all to authenticated using(owner_id=auth.uid()) with check(owner_id=auth.uid());
create policy social_mutes on public.muted_users for all to authenticated using(owner_id=auth.uid()) with check(owner_id=auth.uid());
create policy social_like_read on public.post_likes for select to authenticated using(exists(select 1 from public.posts p where p.id=post_id));
create policy social_like_add on public.post_likes for insert to authenticated with check(user_id=auth.uid() and exists(select 1 from public.posts p where p.id=post_id));
create policy social_like_remove on public.post_likes for delete to authenticated using(user_id=auth.uid());
create policy social_bookmarks on public.bookmarks for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid() and exists(select 1 from public.posts p where p.id=post_id));
create policy social_report_read on public.social_reports for select to authenticated using(reporter_id=auth.uid());
create policy social_report_add on public.social_reports for insert to authenticated with check(reporter_id=auth.uid() and exists(select 1 from public.posts p where p.id=post_id));
create policy social_notifications_read on public.social_notifications for select to authenticated using(recipient_id=auth.uid() and not public.social_blocked(recipient_id,actor_id));
create policy social_notifications_update on public.social_notifications for update to authenticated using(recipient_id=auth.uid()) with check(recipient_id=auth.uid());
create policy social_profile_block on public.profiles as restrictive for select to authenticated using(not public.social_blocked(id,auth.uid()));
create policy social_connection_block on public.connection_requests as restrictive for all to authenticated using(not public.social_blocked(requester_id,recipient_id)) with check(not public.social_blocked(requester_id,recipient_id));
create policy social_message_block on public.direct_messages as restrictive for all to authenticated using(exists(select 1 from public.connection_requests r where r.id=connection_id and not public.social_blocked(r.requester_id,r.recipient_id))) with check(exists(select 1 from public.connection_requests r where r.id=connection_id and not public.social_blocked(r.requester_id,r.recipient_id)));
create or replace function public.social_post_limit() returns trigger language plpgsql security definer set search_path='' as $$
begin
 perform pg_advisory_xact_lock(hashtextextended(new.author_id::text,1));
 if (select count(*) from public.posts where author_id=new.author_id and created_at>now()-interval '1 minute')>=10 then raise exception 'Post rate limit reached';end if;
 new.created_at:=now();
 return new;
end $$;
create trigger social_post_limit before insert on public.posts for each row execute function public.social_post_limit();
create or replace function public.social_notify() returns trigger language plpgsql security definer set search_path='' as $$
declare target uuid; actor uuid; post uuid; event text;
begin
 if tg_table_name='post_likes' then actor:=new.user_id; post:=new.post_id; event:='liked your post'; select author_id into target from public.posts where id=post;
 elsif tg_table_name='followers' then actor:=new.follower_id;target:=new.followed_id;event:='followed you';
 elsif tg_table_name='posts' then actor:=new.author_id;post:=coalesce(new.parent_id,new.quote_id); event:=case when new.parent_id is not null then 'replied to your post' when new.body='Reposted' then 'reposted your post' else 'quoted your post' end;select author_id into target from public.posts where id=post;
 elsif tg_table_name='direct_messages' then actor:=new.sender_id;event:='sent a message';select case when requester_id=actor then recipient_id else requester_id end into target from public.connection_requests where id=new.connection_id;
 else actor:=case when tg_op='INSERT' then new.requester_id else new.recipient_id end;target:=case when tg_op='INSERT' then new.recipient_id else new.requester_id end;event:=case when tg_op='INSERT' then 'requested a connection' else 'accepted your connection' end;if tg_op='UPDATE' and new.status<>'accepted' then return new;end if;
 end if;
 if target is not null and target<>actor and not public.social_blocked(target,actor) then insert into public.social_notifications(recipient_id,actor_id,kind,post_id) values(target,actor,event,post);end if;
 if tg_table_name='posts' then
   if new.visibility='public' and not exists(select 1 from public.profiles where id=actor and private_account) then
     insert into public.social_notifications(recipient_id,actor_id,kind,post_id)
     select distinct p.id,actor,'mentioned you',new.id from public.profiles p
     join regexp_matches(new.body,'@([A-Za-z0-9_]+)','g') m on lower(p.username)=lower(m[1])
     where p.id<>actor and not public.social_blocked(p.id,actor);
   end if;
 end if;
 return new;
end $$;
create trigger social_like_notification after insert on public.post_likes for each row execute function public.social_notify();
create trigger social_follow_notification after insert on public.followers for each row execute function public.social_notify();
create trigger social_post_notification after insert on public.posts for each row execute function public.social_notify();
create trigger social_message_notification after insert on public.direct_messages for each row execute function public.social_notify();
create trigger social_connection_notification after insert or update on public.connection_requests for each row execute function public.social_notify();
do $$ declare t text; begin foreach t in array array['posts','post_likes','followers','social_notifications'] loop
 begin execute format('alter publication supabase_realtime add table public.%I',t); exception when duplicate_object then null; end;
end loop;end $$;
revoke all on function public.social_blocked(uuid,uuid),public.social_can_view(uuid,text),public.social_readable_post(uuid),public.social_notify(),public.social_post_limit() from public,anon;
grant execute on function public.social_blocked(uuid,uuid),public.social_can_view(uuid,text),public.social_readable_post(uuid) to authenticated;
-- The storage policy checks the attached post using the same RLS visibility.
do $$begin
 if to_regclass('storage.buckets') is not null then
  insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
  values('social-media','social-media',false,5242880,array['image/jpeg','image/png','image/webp'])
  on conflict(id) do nothing;
  execute $policy$create policy social_media_upload on storage.objects for insert to authenticated
  with check(bucket_id='social-media' and split_part(name,'/',1)=auth.uid()::text
    and exists(select 1 from public.posts p where p.id::text=split_part(name,'/',2) and p.author_id=auth.uid()))$policy$;
  execute $policy$create policy social_media_storage_read on storage.objects for select to authenticated
  using(bucket_id='social-media' and (split_part(name,'/',1)=auth.uid()::text
    or exists(select 1 from public.post_media m where m.path=storage.objects.name and public.social_readable_post(m.post_id))))$policy$;
  execute $policy$create policy social_media_storage_delete on storage.objects for delete to authenticated
  using(bucket_id='social-media' and split_part(name,'/',1)=auth.uid()::text)$policy$;
 end if;
end$$;
notify pgrst,'reload schema';
commit;
