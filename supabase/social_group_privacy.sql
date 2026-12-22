-- Apply after social_network.sql and work_groups.sql. Keeps existing groups and messages.
begin;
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
   left join public.profiles p on p.id=r.owner_id where m.person=me and not public.social_blocked(me,r.owner_id);
   return coalesce(result,'[]');
 elsif op='create' then
   insert into veyra_groups.rooms(owner_id,title) values(me,trim(content)) returning id into gid;
   insert into veyra_groups.members values(gid,me,true);
   return to_jsonb(gid);
 end if;
 select owner_id into host from veyra_groups.rooms where id=gid;
 if op='invite' then
   if host is distinct from me or target=me or public.social_blocked(me,target) then raise insufficient_privilege; end if;
   perform from public.connection_requests where status='accepted'
    and ((requester_id=me and recipient_id=target) or (recipient_id=me and requester_id=target)) for share;
   if not found then raise insufficient_privilege; end if;
   insert into veyra_groups.members(room,person) values(gid,target) on conflict do nothing;
   return 'true';
 end if;
 if public.social_blocked(me,host) then raise insufficient_privilege; end if;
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
   where m.room=gid and not public.social_blocked(me,m.person) and (m.joined or host=me)),'[]'),
   'posts',coalesce((select jsonb_agg(t order by t.seq desc) from
   (select a.seq,a.author,p.display_name as name,a.kind,a.body,a.sent from veyra_groups.posts a
    left join public.profiles p on p.id=a.author where a.room=gid and not public.social_blocked(me,a.author)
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
