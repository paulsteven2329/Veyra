-- Disposable test database only. Existing schema and synthetic users are required.
begin;
insert into auth.users(id) values('11111111-1111-1111-1111-111111111111'),('22222222-2222-2222-2222-222222222222'),('33333333-3333-3333-3333-333333333333');
insert into public.profiles(id,display_name,username) values('11111111-1111-1111-1111-111111111111','Alice','alice'),('22222222-2222-2222-2222-222222222222','Bob','bob'),('33333333-3333-3333-3333-333333333333','Cara','cara');
set local role authenticated;
set local request.jwt.claim.sub='11111111-1111-1111-1111-111111111111';
insert into public.posts(id,body) values('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','Hello');
insert into public.post_media(post_id,path) values('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','11111111-1111-1111-1111-111111111111/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa/image.png');
insert into public.connection_requests(id,requester_id,recipient_id) values('cccccccc-cccc-cccc-cccc-cccccccccccc',auth.uid(),'22222222-2222-2222-2222-222222222222');
set local request.jwt.claim.sub='22222222-2222-2222-2222-222222222222';
update public.connection_requests set status='accepted' where id='cccccccc-cccc-cccc-cccc-cccccccccccc';
insert into public.direct_messages(connection_id,sender_id,body) values('cccccccc-cccc-cccc-cccc-cccccccccccc',auth.uid(),'Existing message');
insert into public.post_likes(post_id) values('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
insert into public.bookmarks(post_id) values('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
insert into public.posts(body,parent_id) values('Reply','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
do $$begin if (select count(*) from public.post_media)<>1 then raise exception 'Media visibility failed';end if;end$$;
set local request.jwt.claim.sub='11111111-1111-1111-1111-111111111111';
do $$begin if (select count(*) from public.social_notifications where kind in ('liked your post','replied to your post'))<>2 then raise exception 'Notification failed';end if;end$$;
update public.profiles set private_account=true where id=auth.uid();
set local request.jwt.claim.sub='33333333-3333-3333-3333-333333333333';
do $$begin if exists(select 1 from public.posts where id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa') or exists(select 1 from public.post_media) then raise exception 'Private account visibility failed';end if;end$$;
set local request.jwt.claim.sub='11111111-1111-1111-1111-111111111111';
update public.profiles set private_account=false where id=auth.uid();
insert into public.blocked_users values('11111111-1111-1111-1111-111111111111','22222222-2222-2222-2222-222222222222');
set local request.jwt.claim.sub='22222222-2222-2222-2222-222222222222';
do $$begin
 if exists(select 1 from public.posts where id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa') then raise exception 'Block failed';end if;
 if exists(select 1 from public.direct_messages where connection_id='cccccccc-cccc-cccc-cccc-cccccccccccc') then raise exception 'Blocked chat readable';end if;
 begin
 insert into public.direct_messages(connection_id,sender_id,body) values('cccccccc-cccc-cccc-cccc-cccccccccccc',auth.uid(),'Forbidden message');
 raise exception 'Blocked message accepted';
 exception when insufficient_privilege then null;
 end;
end$$;
reset role;
do $$begin if (select count(*) from public.direct_messages where connection_id='cccccccc-cccc-cccc-cccc-cccccccccccc')<>1 then raise exception 'Message history not preserved';end if;end$$;
rollback;
