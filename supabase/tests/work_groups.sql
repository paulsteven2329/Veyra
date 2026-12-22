-- Synthetic database only. Executed after work_groups.sql and baseline setup.
begin;
insert into auth.users(id) values ('11111111-1111-1111-1111-111111111111'),('22222222-2222-2222-2222-222222222222'),('33333333-3333-3333-3333-333333333333');
insert into public.connection_requests(requester_id,recipient_id,status)
 values('11111111-1111-1111-1111-111111111111','22222222-2222-2222-2222-222222222222','accepted');
set local role authenticated;
do $$
declare
 a uuid:='11111111-1111-1111-1111-111111111111';
 b uuid:='22222222-2222-2222-2222-222222222222';
 c uuid:='33333333-3333-3333-3333-333333333333';
 g uuid; token uuid:=gen_random_uuid();
begin
 perform set_config('request.jwt.claim.sub',a::text,true);
 g:=(public.work_group('create',content=>'Prototype')#>>'{}')::uuid;
 begin perform public.work_group('invite',g,c);raise exception 'stranger invited';
 exception when insufficient_privilege then null;end;
 perform public.work_group('invite',g,b);
 perform public.work_group('post',g,null,'Pilot','decision',token);
 perform public.work_group('post',g,null,'Pilot','decision',token);
 perform set_config('request.jwt.claim.sub',c::text,true);
 begin perform public.work_group('join',g);raise exception 'stranger joined';
 exception when insufficient_privilege then null;end;
 perform set_config('request.jwt.claim.sub',b::text,true);
 if public.work_group('list')->0->>'joined'<>'false' then raise exception 'invitation missing'; end if;
 begin perform public.work_group('read',g);raise exception 'pending read';
 exception when insufficient_privilege then null;end;
 begin perform public.work_group('post',g,null,'x','message',gen_random_uuid());raise exception 'pending write';
 exception when insufficient_privilege then null;end;
 perform public.work_group('join',g);
 if jsonb_array_length(public.work_group('read',g)->'posts')<>1 then raise exception 'bad retry'; end if;
 perform public.work_group('post',g,null,'Follow up','next',gen_random_uuid());
 begin perform public.work_group('remove',g,a);raise exception 'removed owner';
 exception when insufficient_privilege then null;end;
 perform set_config('request.jwt.claim.sub',a::text,true);
 if public.work_group('read',g,category=>'next')->'posts'->0->>'body' is distinct from 'Follow up' then raise exception 'missing post';end if;
 perform public.work_group('remove',g,b);
 perform set_config('request.jwt.claim.sub',b::text,true);
 begin perform public.work_group('read',g);raise exception 'removed member read';
 exception when insufficient_privilege then null;end;
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform public.work_group('invite',g,b);
 perform set_config('request.jwt.claim.sub',b::text,true);
 perform public.work_group('join',g);
 update public.connection_requests set status='disconnected' where requester_id=a and recipient_id=b;
 if public.work_group('list')<>'[]' then raise exception 'disconnected member retained access';end if;
end $$;
set local role anon;
do $$ begin
 begin perform public.work_group('list');raise exception 'anon group access';
 exception when insufficient_privilege then null;end;
end $$;
set local role veyra_retriever;
do $$ begin
 begin perform public.work_group('list');raise exception 'AI group access';
 exception when insufficient_privilege then null;end;
 begin perform body from veyra_groups.posts;raise exception 'AI table access';
 exception when insufficient_privilege then null;end;
end $$;
rollback;
