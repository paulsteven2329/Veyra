-- Run after live_chat_setup.sql and connection_history_setup.sql. No Studio migration.
begin;
create schema if not exists veyra_groups;
revoke all on schema veyra_groups from public,anon,authenticated;
create table if not exists veyra_groups.rooms(
 id uuid primary key default gen_random_uuid(),
 owner_id uuid not null references auth.users(id) on delete cascade,
 title text not null check(length(trim(title)) between 1 and 70),
 created_at timestamptz not null default now()
);
create table if not exists veyra_groups.members(
 room uuid references veyra_groups.rooms on delete cascade,
 person uuid references auth.users(id) on delete cascade,
 joined boolean not null default false,
 primary key(room,person)
);
create index if not exists member_lookup on veyra_groups.members(person);
create table if not exists veyra_groups.posts(
 seq bigint generated always as identity primary key,
 room uuid not null references veyra_groups.rooms on delete cascade,
 author uuid references auth.users(id) on delete set null,
 kind text not null check(kind in ('message','decision','next')),
 body text not null check(length(trim(body)) between 1 and 4000),
 sent timestamptz not null default clock_timestamp(),
 nonce uuid not null,unique(author,nonce)
);
create index if not exists posts_by_room on veyra_groups.posts(room,seq desc);
revoke all on all tables in schema veyra_groups from public,anon,authenticated;
alter table veyra_groups.rooms enable row level security;
alter table veyra_groups.members enable row level security;
alter table veyra_groups.posts enable row level security;

-- Owner disconnection withdraws both invitations and membership. No automatic rejoin.
create or replace function veyra_groups.disconnected() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 delete from veyra_groups.members m using veyra_groups.rooms r
 where r.id=m.room and ((r.owner_id=new.requester_id and m.person=new.recipient_id)
 or (r.owner_id=new.recipient_id and m.person=new.requester_id));
 return new;
end $$;
revoke all on function veyra_groups.disconnected() from public,anon,authenticated;
drop trigger if exists withdraw_group_access on public.connection_requests;
create trigger withdraw_group_access after update of status on public.connection_requests
for each row when (new.status='disconnected') execute function veyra_groups.disconnected();

create or replace function public.work_group(op text, gid uuid default null,
 target uuid default null, content text default null, category text default null,
 request_id uuid default null, before_seq bigint default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare me uuid:=auth.uid(); host uuid; active boolean; result jsonb;
begin
 if me is null or coalesce((nullif(current_setting('request.jwt.claims',true),'')::jsonb->>'is_anonymous')::boolean,false)
 then raise insufficient_privilege; end if;
 if op='list' then
   select jsonb_agg(jsonb_build_object('id',r.id,'title',r.title,'owner',r.owner_id,
   'host',p.display_name,'joined',m.joined) order by r.created_at desc) into result
   from veyra_groups.members m join veyra_groups.rooms r on r.id=m.room
   left join public.profiles p on p.id=r.owner_id where m.person=me;
   return coalesce(result,'[]');
 elsif op='create' then
   insert into veyra_groups.rooms(owner_id,title) values(me,trim(content)) returning id into gid;
   insert into veyra_groups.members values(gid,me,true);
   return to_jsonb(gid);
 end if;
 select owner_id into host from veyra_groups.rooms where id=gid;
 if op='invite' then
   if host is distinct from me or target=me then raise insufficient_privilege; end if;
   perform from public.connection_requests where status='accepted'
    and ((requester_id=me and recipient_id=target) or (recipient_id=me and requester_id=target)) for share;
   if not found then raise insufficient_privilege; end if;
   insert into veyra_groups.members(room,person) values(gid,target) on conflict do nothing;
   return 'true';
 end if;
 select joined into active from veyra_groups.members where room=gid and person=me for share;
 if not found then raise insufficient_privilege; end if;
 if op='leave' and host<>me then
   delete from veyra_groups.members where room=gid and person=me;
 elsif op='join' and not active then
   update veyra_groups.members set joined=true where room=gid and person=me;
 elsif not active then raise insufficient_privilege;
 elsif op='remove' and host=me and target<>me then
   delete from veyra_groups.members where room=gid and person=target;
 elsif op='post' then
   insert into veyra_groups.posts(room,author,kind,body,nonce) values(gid,me,category,trim(content),request_id)
   on conflict(author,nonce) do nothing;
 elsif op='read' then
   return jsonb_build_object('members',coalesce((select jsonb_agg(jsonb_build_object(
   'id',m.person,'name',p.display_name,'joined',m.joined) order by p.display_name)
   from veyra_groups.members m left join public.profiles p on p.id=m.person
   where m.room=gid and (m.joined or host=me)),'[]'),
   'posts',coalesce((select jsonb_agg(t order by t.seq desc) from
   (select a.seq,a.author,p.display_name as name,a.kind,a.body,a.sent from veyra_groups.posts a
    left join public.profiles p on p.id=a.author where a.room=gid
    and (before_seq is null or a.seq<before_seq) and (category is null or category=a.kind)
    order by a.seq desc limit 50) t),'[]'));
 else raise insufficient_privilege;
 end if;
 return 'true';
end $$;
revoke all on function public.work_group(text,uuid,uuid,text,text,uuid,bigint) from public,anon;
grant execute on function public.work_group(text,uuid,uuid,text,text,uuid,bigint) to authenticated;
notify pgrst,'reload schema';
commit;
