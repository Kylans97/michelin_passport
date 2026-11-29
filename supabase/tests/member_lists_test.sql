-- Behaviour test for 20261102100000_add_member_lists.sql. Run against a
-- scratch local stack (never production): psql -f this file. Everything
-- happens in one transaction that is rolled back. Every check prints
-- 'ok: ...' or raises 'FAIL: ...'.
--
-- A owns the lists. B is A's friend. C is a stranger who gets the link.
-- D is blocked by A. E is a stranger without the link. Plus anon.
\set ON_ERROR_STOP on
begin;

insert into auth.users (id, email, instance_id, aud, role)
values ('00000000-0000-0000-0000-00000000000a', 'a@test.local', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated'),
       ('00000000-0000-0000-0000-00000000000b', 'b@test.local', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated'),
       ('00000000-0000-0000-0000-00000000000c', 'c@test.local', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated'),
       ('00000000-0000-0000-0000-00000000000d', 'd@test.local', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated'),
       ('00000000-0000-0000-0000-00000000000e', 'e@test.local', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated');
update profiles set username = 'elise', display_name = 'Elise Laurent' where id = '00000000-0000-0000-0000-00000000000a';
update profiles set username = 'julien', display_name = 'Julien Martens' where id = '00000000-0000-0000-0000-00000000000b';
update profiles set username = 'anna', display_name = 'Anna Verbeek' where id = '00000000-0000-0000-0000-00000000000c';
update profiles set username = 'sam', display_name = 'Sam Peeters' where id = '00000000-0000-0000-0000-00000000000d';
update profiles set username = 'noor', display_name = 'Noor Smit' where id = '00000000-0000-0000-0000-00000000000e';

insert into friendships (requester_id, addressee_id, status, blocked_by, responded_at)
values ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-00000000000b', 'accepted', null, now()),
       ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-00000000000d', 'blocked',
        '00000000-0000-0000-0000-00000000000a', now());

insert into restaurants (id, restaurant_code, name, city_id, country_code, address, location, michelin_stars)
select '00000000-0000-0000-0000-0000000000f1', 'TEST-HVC', 'Hof van Cleve', id, country_code, 'Riemegemstraat 1',
       'POINT(3.5 50.9)'::geography, 3
from cities where country_code = 'BE' limit 1;
insert into restaurants (id, restaurant_code, name, city_id, country_code, address, location, michelin_stars)
select '00000000-0000-0000-0000-0000000000f2', 'TEST-ZW', 'Zilte', id, country_code, 'Kattendijkdok 1',
       'POINT(4.4 51.2)'::geography, 2
from cities where country_code = 'BE' limit 1;

insert into restaurants (id, restaurant_code, name, city_id, country_code, address, location, michelin_stars)
select '00000000-0000-0000-0000-0000000000f3', 'TEST-TS', 'The Jane', id, country_code, 'Paradeplein 1',
       'POINT(4.4 51.2)'::geography, 1
from cities where country_code = 'BE' limit 1;

create temp table t (k text primary key, v text);
grant all on t to authenticated, anon;

-- ============================================================
-- A makes a list
-- ============================================================
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';

insert into member_lists (title, description) values ('  Antwerp favourites ', 'For a weekend')
returning id, share_token \gset
insert into t values ('list', :'id'), ('tok', :'share_token');
do $$ begin
  if (select title from member_lists) <> 'Antwerp favourites' then raise exception 'FAIL: title not trimmed'; end if;
  if (select visibility from member_lists) <> 'private' then raise exception 'FAIL: not private by default'; end if;
  if char_length((select share_token from member_lists)) <> 22 then raise exception 'FAIL: token length'; end if;
  raise notice 'ok: new list is private, trimmed, has a 22 character token';
end $$;

-- The client cannot choose its token or owner
do $$ begin
  insert into member_lists (title, share_token) values ('x', 'aaaaaaaaaaaaaaaaaaaaaa');
  raise exception 'FAIL: client set share_token';
exception when insufficient_privilege then raise notice 'ok: share_token is not a client write';
end $$;
do $$ begin
  insert into member_lists (title, owner_id) values ('x', '00000000-0000-0000-0000-00000000000b');
  raise exception 'FAIL: client set owner_id';
exception when insufficient_privilege then raise notice 'ok: owner_id is not a client write';
end $$;
do $$ begin
  update member_lists set share_token = 'aaaaaaaaaaaaaaaaaaaaaa';
  raise exception 'FAIL: client changed share_token';
exception when insufficient_privilege then raise notice 'ok: share_token cannot be updated';
end $$;

insert into member_list_items (list_id, entity_type, entity_id, note)
values ((select v::uuid from t where k='list'), 'restaurant', '00000000-0000-0000-0000-0000000000f1', ' Order the langoustine '),
       ((select v::uuid from t where k='list'), 'restaurant', '00000000-0000-0000-0000-0000000000f2', '');
do $$ begin
  if (select string_agg(position::text || coalesce(note, '-'), ',' order by position) from member_list_items)
     <> '1Order the langoustine,2-' then
    raise exception 'FAIL: positions or notes: %', (select string_agg(position::text || coalesce(note, '-'), ',' order by position) from member_list_items);
  end if;
  raise notice 'ok: entries appended in order, notes trimmed, empty note is null';
end $$;
do $$ begin
  insert into member_list_items (list_id, entity_type, entity_id)
  values ((select v::uuid from t where k='list'), 'restaurant', gen_random_uuid());
  raise exception 'FAIL: unknown restaurant added';
exception when foreign_key_violation then raise notice 'ok: unknown venue refused';
end $$;
do $$ begin
  insert into member_list_items (list_id, entity_type, entity_id, note)
  values ((select v::uuid from t where k='list'), 'restaurant', '00000000-0000-0000-0000-0000000000f1', 'again');
  raise exception 'FAIL: duplicate entry';
exception when unique_violation then raise notice 'ok: a venue is on a list once';
end $$;
do $$ begin
  update member_list_items set note = repeat('x', 281);
  raise exception 'FAIL: long note';
exception when check_violation then raise notice 'ok: note is at most 280 characters';
end $$;

-- Reorder: Zilte first
select reorder_member_list_items(
  (select v::uuid from t where k='list'),
  array[(select id from member_list_items where entity_id = '00000000-0000-0000-0000-0000000000f2')]);
do $$ begin
  if (select entity_id from member_list_items order by position limit 1) <> '00000000-0000-0000-0000-0000000000f2' then
    raise exception 'FAIL: reorder';
  end if;
  raise notice 'ok: reorder puts the given entries first, the rest after';
end $$;

select 'A own', title, visibility, item_count, follower_count, cover ->> 'name' from get_my_member_lists();

-- ============================================================
-- Private: nobody else sees it
-- ============================================================
reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000b","role":"authenticated"}';
do $$ begin
  if exists (select 1 from member_lists) or exists (select 1 from member_list_items) then
    raise exception 'FAIL: friend sees a private list';
  end if;
  if get_member_list((select v::uuid from t where k='list')) is not null then
    raise exception 'FAIL: friend reads a private list by id';
  end if;
  if get_member_list(null, (select v from t where k='tok')) is not null then
    raise exception 'FAIL: friend reads a private list by token';
  end if;
  if exists (select 1 from get_member_lists_of('00000000-0000-0000-0000-00000000000a')) then
    raise exception 'FAIL: private list on the profile';
  end if;
  raise notice 'ok: private list hidden from a friend, even with the token';
end $$;
do $$ begin
  insert into member_list_items (list_id, entity_type, entity_id)
  values ((select v::uuid from t where k='list'), 'restaurant', '00000000-0000-0000-0000-0000000000f3');
  raise exception 'FAIL: friend added to my list';
exception when insufficient_privilege then raise notice 'ok: friend cannot add to my list';
end $$;
do $$ begin
  perform follow_member_list((select v::uuid from t where k='list'));
  raise exception 'FAIL: followed a private list';
exception when no_data_found then raise notice 'ok: private list cannot be followed';
end $$;

reset role;
set local role anon;
set local request.jwt.claims = '{"role":"anon"}';
do $$ begin
  if get_public_member_list((select v from t where k='tok')) ->> 'state' <> 'unavailable' then
    raise exception 'FAIL: anon sees a private list';
  end if;
  raise notice 'ok: anon gets unavailable for a private list';
end $$;
do $$ begin
  perform 1 from member_lists;
  raise exception 'FAIL: anon reads the table';
exception when insufficient_privilege then raise notice 'ok: anon cannot read member_lists';
end $$;
do $$ begin
  perform get_member_list((select v::uuid from t where k='list'));
  raise exception 'FAIL: anon calls get_member_list';
exception when insufficient_privilege then raise notice 'ok: anon cannot call get_member_list';
end $$;

-- ============================================================
-- Friends
-- ============================================================
reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';
update member_lists set visibility = 'friends';

reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000b","role":"authenticated"}';
do $$
declare j jsonb := get_member_list((select v::uuid from t where k='list'));
begin
  if j is null then raise exception 'FAIL: friend cannot read a friends list'; end if;
  if j ->> 'owner_name' <> 'Elise Laurent' or j ->> 'owner_id' is null then
    raise exception 'FAIL: friend should see the full name and id: %', j;
  end if;
  if j ->> 'share_token' is not null or j ->> 'visibility' is not null or j ->> 'follower_count' is not null then
    raise exception 'FAIL: owner-only fields leak to a friend: %', j;
  end if;
  if jsonb_array_length(j -> 'items') <> 2 then raise exception 'FAIL: items'; end if;
  if (select count(*) from member_list_items) <> 2 then raise exception 'FAIL: friend item rows'; end if;
  if (select count(*) from get_member_lists_of('00000000-0000-0000-0000-00000000000a')) <> 1 then
    raise exception 'FAIL: friend profile lists';
  end if;
  raise notice 'ok: friend reads a friends list with the full name, never the token';
end $$;
do $$ begin
  update member_lists set title = 'Mine now';
  if exists (select 1 from member_lists where title = 'Mine now') then raise exception 'FAIL: friend renamed'; end if;
  update member_list_items set note = 'mine';
  if exists (select 1 from member_list_items where note = 'mine') then raise exception 'FAIL: friend edited a note'; end if;
  delete from member_list_items;
  if (select count(*) from member_list_items) <> 2 then raise exception 'FAIL: friend deleted entries'; end if;
  raise notice 'ok: friend cannot change, rename or empty the list';
end $$;
do $$ begin
  perform reorder_member_list_items((select v::uuid from t where k='list'), '{}');
  raise exception 'FAIL: friend reordered';
exception when no_data_found then raise notice 'ok: friend cannot reorder';
end $$;
do $$ begin
  perform reset_member_list_link((select v::uuid from t where k='list'));
  raise exception 'FAIL: friend reset the link';
exception when no_data_found then raise notice 'ok: friend cannot reset the link';
end $$;
select follow_member_list((select v::uuid from t where k='list'));
insert into t select 'copy', copy_member_list((select v::uuid from t where k='list'));
do $$ begin
  if (select count(*) from get_followed_member_lists()) <> 1 then raise exception 'FAIL: friend follow'; end if;
  if (select visibility from member_lists where id = (select v::uuid from t where k='copy')) <> 'private'
     or (select owner_id from member_lists where id = (select v::uuid from t where k='copy')) <> auth.uid()
     or (select count(*) from member_list_items where list_id = (select v::uuid from t where k='copy')) <> 2
     or not exists (select 1 from member_list_items where list_id = (select v::uuid from t where k='copy') and note = 'Order the langoustine') then
    raise exception 'FAIL: copy';
  end if;
  raise notice 'ok: friend follows, and saves a private copy with entries and notes';
end $$;

-- Stranger E: a friends list is invisible, even with the token
reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000e","role":"authenticated"}';
do $$ begin
  if exists (select 1 from member_lists) then raise exception 'FAIL: stranger sees lists'; end if;
  if get_member_list(null, (select v from t where k='tok')) is not null then
    raise exception 'FAIL: stranger reads a friends list by token';
  end if;
  if exists (select 1 from get_member_lists_of('00000000-0000-0000-0000-00000000000a')) then
    raise exception 'FAIL: stranger sees profile lists';
  end if;
  raise notice 'ok: stranger sees nothing of a friends list, even with the token';
end $$;

-- ============================================================
-- Anyone with the link
-- ============================================================
reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';
update member_lists set visibility = 'link' where owner_id = auth.uid();

reset role;
set local role anon;
set local request.jwt.claims = '{"role":"anon"}';
do $$
declare j jsonb := get_public_member_list((select v from t where k='tok'));
begin
  if j ->> 'state' <> 'open' then raise exception 'FAIL: anon cannot open a link list'; end if;
  if j ->> 'maker_first_name' <> 'Elise' then raise exception 'FAIL: first name: %', j; end if;
  if j::text like '%Laurent%' or j::text like '%elise%' or j::text like '%00000000-0000-0000-0000-00000000000a%' then
    raise exception 'FAIL: public page leaks the surname, username or id: %', j;
  end if;
  if jsonb_array_length(j -> 'items') <> 2 or (j -> 'items' -> 0 ->> 'name') <> 'Zilte'
     or (j -> 'items' -> 1 ->> 'note') <> 'Order the langoustine' then
    raise exception 'FAIL: public items: %', j -> 'items';
  end if;
  if get_public_member_list('aaaaaaaaaaaaaaaaaaaaaa') ->> 'state' <> 'unavailable' then
    raise exception 'FAIL: unknown token';
  end if;
  raise notice 'ok: anon opens a link list: first name only, entries in order with notes';
end $$;
do $$ begin
  perform follow_member_list((select v::uuid from t where k='list'), (select v from t where k='tok'));
  raise exception 'FAIL: anon followed';
exception when insufficient_privilege then raise notice 'ok: anon cannot follow';
end $$;

-- C, a stranger with the link
reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000c","role":"authenticated"}';
do $$
declare j jsonb;
begin
  if exists (select 1 from member_lists) then raise exception 'FAIL: stranger browses a link list without the link'; end if;
  if get_member_list((select v::uuid from t where k='list')) is not null then
    raise exception 'FAIL: stranger reads a link list by id alone';
  end if;
  j := get_member_list(null, (select v from t where k='tok'));
  if j is null then raise exception 'FAIL: link holder cannot read'; end if;
  if j ->> 'owner_name' <> 'Elise' or j ->> 'owner_id' is not null then
    raise exception 'FAIL: link holder should see the first name only: %', j;
  end if;
  if exists (select 1 from get_member_lists_of('00000000-0000-0000-0000-00000000000a')) then
    raise exception 'FAIL: link list on the profile for a stranger';
  end if;
  raise notice 'ok: link holder reads by token, first name only, not on the profile';
end $$;
select follow_member_list((select v::uuid from t where k='list'), (select v from t where k='tok'));
do $$ begin
  if (select count(*) from get_followed_member_lists()) <> 1 then raise exception 'FAIL: link follow'; end if;
  if (select owner_name from get_followed_member_lists()) <> 'Elise' then raise exception 'FAIL: follower sees more than the first name'; end if;
  if get_member_list((select v::uuid from t where k='list')) ->> 'access' <> 'follower' then
    raise exception 'FAIL: follower reads by id';
  end if;
  if (select count(*) from member_list_items) <> 2 then raise exception 'FAIL: follower reads entries'; end if;
  raise notice 'ok: link holder follows; the list stays readable by id';
end $$;
do $$ begin
  insert into member_list_follows (user_id, list_id) values (auth.uid(), gen_random_uuid());
  raise exception 'FAIL: direct follow insert';
exception when insufficient_privilege then raise notice 'ok: follows are written only through the RPC';
end $$;
insert into t select 'ccopy', copy_member_list((select v::uuid from t where k='list'), (select v from t where k='tok'));

-- D, blocked by A, has the link
reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000d","role":"authenticated"}';
do $$ begin
  if get_member_list(null, (select v from t where k='tok')) is not null then
    raise exception 'FAIL: blocked member reads by token';
  end if;
  if get_public_member_list((select v from t where k='tok')) ->> 'state' <> 'unavailable' then
    raise exception 'FAIL: blocked member reads the public page signed in';
  end if;
  raise notice 'ok: blocked member gets nothing, even with the link';
end $$;
do $$ begin
  perform follow_member_list((select v::uuid from t where k='list'), (select v from t where k='tok'));
  raise exception 'FAIL: blocked member followed';
exception when no_data_found then raise notice 'ok: blocked member cannot follow';
end $$;
do $$ begin
  perform copy_member_list((select v::uuid from t where k='list'), (select v from t where k='tok'));
  raise exception 'FAIL: blocked member copied';
exception when no_data_found then raise notice 'ok: blocked member cannot copy';
end $$;

-- ============================================================
-- A resets the link, then makes the list private
-- ============================================================
reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';
do $$ begin
  if (select follower_count from get_my_member_lists() where id = (select v::uuid from t where k='list')) <> 2 then
    raise exception 'FAIL: follower count';
  end if;
  if exists (select 1 from member_list_follows) then raise exception 'FAIL: owner sees who follows'; end if;
  raise notice 'ok: owner sees a follower count, not the followers';
end $$;
insert into t select 'tok2', reset_member_list_link((select v::uuid from t where k='list'));

reset role;
set local role anon;
set local request.jwt.claims = '{"role":"anon"}';
do $$ begin
  if get_public_member_list((select v from t where k='tok')) ->> 'state' <> 'unavailable' then
    raise exception 'FAIL: old link still open';
  end if;
  if get_public_member_list((select v from t where k='tok2')) ->> 'state' <> 'open' then
    raise exception 'FAIL: new link closed';
  end if;
  raise notice 'ok: reset closes the old link and opens the new one';
end $$;

reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000c","role":"authenticated"}';
do $$ begin
  if exists (select 1 from get_followed_member_lists()) then raise exception 'FAIL: follower kept access after reset'; end if;
  if exists (select 1 from member_lists where id = (select v::uuid from t where k='list')) then
    raise exception 'FAIL: follower reads the table after reset';
  end if;
  if (select count(*) from member_list_items where list_id = (select v::uuid from t where k='ccopy')) <> 2 then
    raise exception 'FAIL: the copy went with the original';
  end if;
  raise notice 'ok: a reset ends the link follower''s access; their copy stays';
end $$;

reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';
update member_lists set visibility = 'private' where id = (select v::uuid from t where k='list');

reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000b","role":"authenticated"}';
do $$ begin
  if exists (select 1 from get_followed_member_lists()) then raise exception 'FAIL: friend follower sees a private list'; end if;
  raise notice 'ok: made private, it leaves the friend''s followed lists';
end $$;

-- Deleting a list takes its entries and follows with it
reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';
delete from member_lists where id = (select v::uuid from t where k='list');
reset role;
do $$ begin
  if exists (select 1 from member_list_items where list_id = (select v::uuid from t where k='list'))
     or exists (select 1 from member_list_follows where list_id = (select v::uuid from t where k='list')) then
    raise exception 'FAIL: delete left rows';
  end if;
  raise notice 'ok: deleting a list removes its entries and follows';
end $$;

-- Every function: anon may run only get_public_member_list
do $$
declare r record;
begin
  for r in
    select p.oid::regprocedure as fn
      from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname like any (array['%member_list%'])
  loop
    if has_function_privilege('anon', r.fn, 'EXECUTE')
       and r.fn::text <> 'get_public_member_list(text)' then
      raise exception 'FAIL: anon can execute %', r.fn;
    end if;
  end loop;
  if not has_function_privilege('anon', 'public.get_public_member_list(text)', 'EXECUTE') then
    raise exception 'FAIL: anon cannot open the public page';
  end if;
  if has_function_privilege('authenticated', 'public.member_list_access(public.member_lists, uuid, text)', 'EXECUTE')
     or has_function_privilege('authenticated', 'public.member_list_entries(uuid)', 'EXECUTE') then
    raise exception 'FAIL: internal helper executable by authenticated';
  end if;
  raise notice 'ok: anon executes only get_public_member_list; helpers are internal';
end $$;

rollback;
