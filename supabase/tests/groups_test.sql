-- Groups (20261102130000): RLS and RPCs under impersonation, on a local
-- replay (scratch stack only, never production): psql -f this file. One
-- transaction, rolled back. Every check raises on failure; ends ALL PASSED.
\set ON_ERROR_STOP 1
\pset pager off
begin;

create or replace function pg_temp.must_fail(q text, frag text) returns void
language plpgsql as $$
begin
  begin
    execute q;
  exception when others then
    if position(frag in sqlerrm) = 0 then
      raise exception 'wrong error for [%]: %', q, sqlerrm;
    end if;
    return;
  end;
  raise exception 'expected a failure: %', q;
end $$;

create or replace function pg_temp.as_user(u uuid) returns void
language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', u, 'role', 'authenticated')::text, false);
  perform set_config('role', 'authenticated', false);
end $$;

create or replace function pg_temp.as_admin() returns void
language plpgsql as $$
begin
  perform set_config('role', 'postgres', false);
  perform set_config('request.jwt.claims', '', false);
end $$;

-- ---------------------------------------------------------------
-- Fixtures (as postgres)
--   O owner, M member, I invited (never answers), F friend of O not in
--   the group, S stranger, B friend of O blocked by M, X friend of O who
--   declines.
-- ---------------------------------------------------------------
insert into auth.users (instance_id, id, aud, role, email, raw_user_meta_data, created_at, updated_at)
select '00000000-0000-0000-0000-000000000000', u.id, 'authenticated', 'authenticated',
       u.n || '@test.local', jsonb_build_object('username', u.n, 'display_name', initcap(u.n)), now(), now()
  from (values
    ('00000000-0000-0000-0000-0000000000a1'::uuid, 'owner'),
    ('00000000-0000-0000-0000-0000000000a2'::uuid, 'member'),
    ('00000000-0000-0000-0000-0000000000a3'::uuid, 'invitee'),
    ('00000000-0000-0000-0000-0000000000a4'::uuid, 'friend'),
    ('00000000-0000-0000-0000-0000000000a5'::uuid, 'stranger'),
    ('00000000-0000-0000-0000-0000000000a6'::uuid, 'blocked'),
    ('00000000-0000-0000-0000-0000000000a7'::uuid, 'decliner')
  ) u(id, n);

insert into public.friendships (requester_id, addressee_id, status, blocked_by) values
  ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a2', 'accepted', null),
  ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a3', 'accepted', null),
  ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a4', 'accepted', null),
  ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a6', 'accepted', null),
  ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a7', 'accepted', null),
  ('00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-0000000000a6', 'blocked', '00000000-0000-0000-0000-0000000000a2');

insert into public.restaurants (id, restaurant_code, name, city_id, country_code, address, location, michelin_stars)
values ('00000000-0000-0000-0000-0000000000b1', 'TEST-R1', 'Test Restaurant',
        (select id from public.cities where country_code = 'BE' order by name limit 1), 'BE', 'Street 1',
        'SRID=4326;POINT(4 51)', 2)
on conflict do nothing;
insert into public.visits (id, user_id, entity_type, entity_id, visited_on, rating, notes, visibility)
values ('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000000a2',
        'restaurant', '00000000-0000-0000-0000-0000000000b1', '2026-11-01', 9,
        'A private evening note', 'private'),
       ('00000000-0000-0000-0000-0000000000c2', '00000000-0000-0000-0000-0000000000a1',
        'restaurant', '00000000-0000-0000-0000-0000000000b1', '2026-10-01', 8, null, 'private');
insert into public.photos (id, user_id, visit_id, entity_type, entity_id, storage_path)
values ('00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-0000000000a2',
        '00000000-0000-0000-0000-0000000000c1', 'restaurant', '00000000-0000-0000-0000-0000000000b1',
        '00000000-0000-0000-0000-0000000000a2/one.jpg'),
       ('00000000-0000-0000-0000-0000000000d2', '00000000-0000-0000-0000-0000000000a2',
        '00000000-0000-0000-0000-0000000000c1', 'restaurant', '00000000-0000-0000-0000-0000000000b1',
        '00000000-0000-0000-0000-0000000000a2/two.jpg'),
       ('00000000-0000-0000-0000-0000000000d3', '00000000-0000-0000-0000-0000000000a1',
        '00000000-0000-0000-0000-0000000000c2', 'restaurant', '00000000-0000-0000-0000-0000000000b1',
        '00000000-0000-0000-0000-0000000000a1/own.jpg');
insert into storage.objects (bucket_id, name, owner)
values ('visit-photos', '00000000-0000-0000-0000-0000000000a2/one.jpg', '00000000-0000-0000-0000-0000000000a2'),
       ('visit-photos', '00000000-0000-0000-0000-0000000000a2/two.jpg', '00000000-0000-0000-0000-0000000000a2');
insert into public.cellar_wines (id, user_id, producer, wine_name, vintage, verdict)
values ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-0000000000a2',
        'Domaine Test', 'Clos Test', 2019, 'again'),
       ('00000000-0000-0000-0000-0000000000e2', '00000000-0000-0000-0000-0000000000a1',
        'Other', 'Not mine', 2018, null);

-- ---------------------------------------------------------------
-- 0. anon: no table, no RPC; internal helpers closed to members
-- ---------------------------------------------------------------
do $$
declare f text;
begin
  for f in
    select p.oid::regprocedure::text from pg_proc p
     where p.pronamespace = 'public'::regnamespace
       and p.proname in ('group_status','is_group_member','group_post_visible',
         'group_has_block_with','group_member_name','group_notify_members',
         'group_posts_after_delete','photos_leave_group_posts','group_members_after_delete',
         'create_group','update_group','delete_group','invite_to_group',
         'respond_to_group_invite','group_keep_lists','leave_group','remove_group_member',
         'set_group_muted','share_to_group','delete_group_post','get_my_groups','get_group',
         'group_post_subject','get_group_feed','get_group_post','chapeau_subject_owner',
         'give_chapeau','take_back_chapeau','get_chapeaus','member_list_items_before_insert',
         'member_list_access','can_view_member_list','can_manage_group_list',
         'is_group_list_member','reset_member_list_link','reorder_member_list_items',
         'get_my_member_lists','create_group_list','get_group_lists','get_group_list',
         'member_lists_after_delete','get_notifications_v10','get_notifications_v10_base',
         'get_notifications_v9','get_notifications_v8','get_unread_notification_count_v10',
         'get_unread_notification_count_v9','notify_push_for_notifications')
  loop
    if has_function_privilege('anon', f, 'EXECUTE') then
      raise exception 'anon can execute %', f;
    end if;
    if has_function_privilege('public', f, 'EXECUTE') then
      raise exception 'public can execute %', f;
    end if;
  end loop;
  for f in select unnest(array['group_has_block_with(uuid,uuid)','group_member_name(uuid)',
      'group_notify_members(uuid,uuid,text,text,uuid)','group_keep_lists(uuid,uuid)',
      'group_post_subject(group_posts)','get_notifications_v10_base()',
      'chapeau_subject_owner(text,uuid)'])
  loop
    if has_function_privilege('authenticated', f, 'EXECUTE') then
      raise exception 'authenticated can execute internal %', f;
    end if;
  end loop;
  if has_table_privilege('anon', 'public.groups', 'SELECT')
     or has_table_privilege('anon', 'public.group_members', 'SELECT')
     or has_table_privilege('anon', 'public.group_posts', 'SELECT') then
    raise exception 'anon can read a group table';
  end if;
  if has_table_privilege('authenticated', 'public.groups', 'INSERT')
     or has_table_privilege('authenticated', 'public.group_members', 'UPDATE')
     or has_table_privilege('authenticated', 'public.group_posts', 'INSERT')
     or has_table_privilege('authenticated', 'public.group_posts', 'DELETE') then
    raise exception 'authenticated can write a group table directly';
  end if;
  if exists (select 1 from pg_class where relname in ('groups','group_members','group_posts')
              and relnamespace = 'public'::regnamespace and not relrowsecurity) then
    raise exception 'RLS off on a group table';
  end if;
end $$;

create temp table ids (k text primary key, v uuid);
grant all on ids to authenticated, anon;

set role anon;
select pg_temp.must_fail('select * from public.groups', 'permission denied');
select pg_temp.must_fail('select public.create_group(''x'')', 'permission denied');
select pg_temp.must_fail('select * from public.get_group_feed(gen_random_uuid())', 'permission denied');
select pg_temp.must_fail('select public.get_group_list(gen_random_uuid())', 'permission denied');
reset role;

-- ---------------------------------------------------------------
-- 1. Create, invite, answer
-- ---------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
insert into ids values ('g', public.create_group('  Supper club ', 'Our table'));
do $$ begin
  assert (select count(*) from public.get_my_groups()) = 1, 'owner sees the group';
  assert (select is_owner from public.get_my_groups()), 'owner is owner';
  assert (select name from public.get_my_groups()) = 'Supper club', 'name trimmed';
end $$;
select pg_temp.must_fail($q$select public.invite_to_group((select v from ids where k='g'),
  array['00000000-0000-0000-0000-0000000000a5'::uuid])$q$, 'only your friends');
do $$ begin
  assert public.invite_to_group((select v from ids where k='g'),
    array['00000000-0000-0000-0000-0000000000a2','00000000-0000-0000-0000-0000000000a3',
          '00000000-0000-0000-0000-0000000000a7']::uuid[]) = 3, 'three invited';
  assert public.invite_to_group((select v from ids where k='g'),
    array['00000000-0000-0000-0000-0000000000a2']::uuid[]) = 0, 'already invited';
end $$;

-- stranger: not a member, cannot invite, reads nothing
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a5');
select pg_temp.must_fail($q$select public.invite_to_group((select v from ids where k='g'),
  array['00000000-0000-0000-0000-0000000000a4'::uuid])$q$, 'no longer available');
do $$ begin
  assert (select count(*) from public.groups) = 0, 'stranger reads no group';
  assert (select count(*) from public.group_members) = 0, 'stranger reads no members';
  assert public.get_group((select v from ids where k='g')) is null, 'stranger gets null';
end $$;

-- invitee: sees the group and its members, not posts; cannot share
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a3');
do $$
declare j jsonb;
begin
  assert (select count(*) from public.groups) = 1, 'invitee reads the group row';
  assert (select status from public.get_my_groups()) = 'invited', 'invitee sees invite';
  assert (select invited_by_name from public.get_my_groups()) = 'Owner', 'invited by Owner';
  j := public.get_group((select v from ids where k='g'));
  assert j->>'status' = 'invited', 'status invited';
  assert jsonb_array_length(j->'members') = 1, 'invitee sees members only, not other invites';
  assert (select count(*) from public.get_notifications_v10() where type = 'group_invite_received'
           and other_display_name = 'Owner' and group_name = 'Supper club'
           and group_member_status = 'invited') = 1, 'invite notification in v10';
  assert (select count(*) from public.get_notifications_v9() where type like 'group_%') = 0, 'v9 hides it';
  assert (select count(*) from public.get_notifications_v8() where type like 'group_%') = 0, 'v8 hides it';
  assert (select count(*) from public.get_notifications_v5() where type like 'group_%') = 0, 'v5 hides it';
  assert (select count(*) from public.get_notifications() where type like 'group_%') = 0, 'v1 hides it';
  assert public.get_unread_notification_count_v10() = 1, 'v10 count 1';
  assert public.get_unread_notification_count_v9() = 0, 'v9 count 0';
  assert public.get_unread_notification_count() = 0, 'v1 count 0';
  assert (select count(*) from public.get_group_feed((select v from ids where k='g'))) = 0, 'invitee no feed';
end $$;
select pg_temp.must_fail($q$select public.share_to_group((select v from ids where k='g'),
  'restaurant', '00000000-0000-0000-0000-0000000000b1')$q$, 'no longer available');
select pg_temp.must_fail($q$select public.set_group_muted((select v from ids where k='g'), true)$q$, 'not in this group');

-- decliner declines
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a7');
select public.respond_to_group_invite((select v from ids where k='g'), false);
do $$ begin
  assert (select count(*) from public.get_my_groups()) = 0, 'declined: gone from my groups';
  assert (select group_member_status from public.get_notifications_v10()
           where type = 'group_invite_received') = 'declined', 'notification shows declined';
end $$;
select pg_temp.must_fail($q$select public.respond_to_group_invite((select v from ids where k='g'), true)$q$,
  'no longer open');

-- re-invite after a decline: a fresh invitation, the old notification replaced
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
do $$ begin
  assert public.invite_to_group((select v from ids where k='g'),
    array['00000000-0000-0000-0000-0000000000a7']::uuid[]) = 1, 're-invited';
end $$;
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a7');
do $$ begin
  assert (select status from public.get_my_groups()) = 'invited', 'invited again';
  assert (select count(*) from public.get_notifications_v10() where type = 'group_invite_received') = 1,
    'one invite notification';
end $$;
select public.respond_to_group_invite((select v from ids where k='g'), false);

-- M accepts
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a2');
select public.respond_to_group_invite((select v from ids where k='g'), true);
do $$ begin
  assert public.is_group_member((select v from ids where k='g')), 'M is a member';
end $$;
-- M cannot invite B (blocked, so not friends)
select pg_temp.must_fail($q$select public.invite_to_group((select v from ids where k='g'),
  array['00000000-0000-0000-0000-0000000000a6'::uuid])$q$, 'only your friends');

-- O invites B (O's friend), but B and member M blocked each other
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
do $$ begin
  assert public.invite_to_group((select v from ids where k='g'),
    array['00000000-0000-0000-0000-0000000000a6']::uuid[]) = 0, 'blocked pair never in one group';
end $$;
-- member cannot run the group; no direct writes
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a2');
select pg_temp.must_fail($q$select public.update_group((select v from ids where k='g'), 'Mine')$q$, 'creator');
select pg_temp.must_fail($q$select public.delete_group((select v from ids where k='g'))$q$, 'creator');
select pg_temp.must_fail($q$select public.remove_group_member((select v from ids where k='g'),
  '00000000-0000-0000-0000-0000000000a1')$q$, 'creator');
select pg_temp.must_fail($q$insert into public.groups (name) values ('x')$q$, 'permission denied');
select pg_temp.must_fail($q$update public.group_members set role = 'owner'$q$, 'permission denied');
select pg_temp.must_fail($q$delete from public.group_posts$q$, 'permission denied');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
select public.update_group((select v from ids where k='g'), 'Supper Club', 'Our table, Thursdays');

-- ---------------------------------------------------------------
-- 2. Sharing and reading
-- ---------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a2');
insert into ids values ('p_r', public.share_to_group((select v from ids where k='g'), 'restaurant',
  '00000000-0000-0000-0000-0000000000b1', ' Book this '));
insert into ids values ('p_e', public.share_to_group((select v from ids where k='g'), 'event',
  (select id from public.events where moderation_status = 'published' limit 1)));
insert into ids values ('p_v', public.share_to_group((select v from ids where k='g'), 'visit',
  '00000000-0000-0000-0000-0000000000c1', 'What a night',
  array['00000000-0000-0000-0000-0000000000d1','00000000-0000-0000-0000-0000000000d3']::uuid[], false));
insert into ids values ('p_w', public.share_to_group((select v from ids where k='g'), 'cellar_wine',
  '00000000-0000-0000-0000-0000000000e1'));
select pg_temp.must_fail($q$select public.share_to_group((select v from ids where k='g'), 'visit',
  '00000000-0000-0000-0000-0000000000c2')$q$, 'only your own visits');
select pg_temp.must_fail($q$select public.share_to_group((select v from ids where k='g'), 'cellar_wine',
  '00000000-0000-0000-0000-0000000000e2')$q$, 'only your own wines');
select pg_temp.must_fail($q$select public.share_to_group((select v from ids where k='g'), 'bogus',
  '00000000-0000-0000-0000-0000000000e2')$q$, 'Unknown item');
do $$
declare s jsonb; paths text[];
begin
  select f.subject, f.photo_paths into s, paths from public.get_group_feed((select v from ids where k='g')) f
   where f.id = (select v from ids where k='p_v');
  assert s->>'venue_name' = 'Test Restaurant', 'snapshot venue';
  assert (s->>'rating')::numeric = 9, 'snapshot rating';
  assert s->'visit_note' = 'null'::jsonb, 'note left out when asked';
  assert paths = array['00000000-0000-0000-0000-0000000000a2/one.jpg'], 'only own chosen photo';
  assert (s->>'can_open_visit')::boolean, 'poster can open own visit';
  assert (select count(*) from public.get_group_feed((select v from ids where k='g'))) = 4, 'four posts';
  assert (select f.note from public.get_group_feed((select v from ids where k='g')) f
           where f.id = (select v from ids where k='p_r')) = 'Book this', 'note trimmed';
  assert (select f.subject->>'name' from public.get_group_feed((select v from ids where k='g')) f
           where f.id = (select v from ids where k='p_r')) = 'Test Restaurant', 'venue live';
  assert (select f.subject->>'name' from public.get_group_feed((select v from ids where k='g')) f
           where f.id = (select v from ids where k='p_e')) = '''t Preuvenemint', 'event live';
  assert (select count(*) from public.get_group_feed((select v from ids where k='g'), now() + interval '1 day', 2)) = 2,
    'paged';
end $$;

-- owner: sees the private visit's snapshot and chosen photo, not the visit
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
do $$
declare s jsonb;
begin
  select f.subject into s from public.get_group_feed((select v from ids where k='g')) f
   where f.id = (select v from ids where k='p_v');
  assert not (s->>'can_open_visit')::boolean, 'private visit not openable';
  assert (select count(*) from public.visits where id = '00000000-0000-0000-0000-0000000000c1') = 0,
    'the visit itself stays private';
  assert (select count(*) from storage.objects
           where name = '00000000-0000-0000-0000-0000000000a2/one.jpg') = 1, 'member reads shared photo';
  assert (select count(*) from storage.objects
           where name = '00000000-0000-0000-0000-0000000000a2/two.jpg') = 0, 'not the unshared photo';
  assert (select count(*) from public.get_notifications_v10() where type = 'group_post_added') = 4,
    'four post notifications';
  assert (select count(*) from public.get_notifications_v10()
           where type = 'group_post_added' and other_display_name = 'Member'
             and group_name = 'Supper Club') = 4, 'post notifications name poster and group';
  assert (select group_subject_name from public.get_notifications_v10()
           where subject_id = (select v from ids where k='p_w')) = 'Clos Test', 'wine name';
  assert (select count(*) from public.group_posts) = 4, 'owner reads posts via RLS';
end $$;

-- friend-not-member F: nothing, not even the photo
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a4');
do $$ begin
  assert (select count(*) from public.group_posts) = 0, 'F reads no posts';
  assert (select count(*) from public.get_group_feed((select v from ids where k='g'))) = 0, 'F no feed';
  assert (select count(*) from public.get_group_post((select v from ids where k='p_r'))) = 0, 'F no post';
  assert (select count(*) from storage.objects
           where name = '00000000-0000-0000-0000-0000000000a2/one.jpg') = 0, 'F no photo';
  assert (select count(*) from public.get_chapeaus('group_post', array[(select v from ids where k='p_r')])) = 0,
    'F sees no Chapeau';
end $$;
select pg_temp.must_fail($q$select public.give_chapeau('group_post', (select v from ids where k='p_r'))$q$,
  'no longer available');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a3');
do $$ begin
  assert (select count(*) from storage.objects
           where name = '00000000-0000-0000-0000-0000000000a2/one.jpg') = 0, 'invitee no photo';
end $$;
select pg_temp.must_fail($q$select public.give_chapeau('group_post', (select v from ids where k='p_r'))$q$,
  'no longer available');

-- ---------------------------------------------------------------
-- 3. Chapeau on a group post
-- ---------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
select public.give_chapeau('group_post', (select v from ids where k='p_r'));
select public.give_chapeau('group_post', (select v from ids where k='p_r'));
do $$ begin
  assert (select chapeau_count from public.get_chapeaus('group_post',
            array[(select v from ids where k='p_r')])) = 1, 'one per person';
end $$;
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a2');
select pg_temp.must_fail($q$select public.give_chapeau('group_post', (select v from ids where k='p_r'))$q$,
  'Chapeau is for');
do $$ begin
  assert (select count(*) from public.get_notifications_v10() where type = 'group_post_chapeau'
           and chapeau_count = 1 and other_display_name = 'Owner') = 1, 'poster hears Chapeau';
  assert (select count(*) from public.get_notifications_v9() where type in ('group_post_chapeau', 'chapeau_received')) = 0,
    'v9 shows nothing for it';
  assert (select recent_names[1] from public.get_chapeaus('group_post',
            array[(select v from ids where k='p_r')])) = 'Owner', 'name shown';
end $$;
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
select public.take_back_chapeau('group_post', (select v from ids where k='p_r'));
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a2');
do $$ begin
  assert (select count(*) from public.notifications where type = 'group_post_chapeau') = 0,
    'taken back: notification gone';
end $$;
-- the existing visit Chapeau rules hold
select pg_temp.must_fail($q$select public.give_chapeau('visit', '00000000-0000-0000-0000-0000000000c1')$q$,
  'Chapeau is for your friends');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
select pg_temp.must_fail($q$select public.give_chapeau('visit', '00000000-0000-0000-0000-0000000000c1')$q$,
  'no longer available');

-- mute: M mutes; O shares and gives a Chapeau; M hears nothing
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a2');
select public.set_group_muted((select v from ids where k='g'), true);
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
select public.share_to_group((select v from ids where k='g'), 'restaurant', '00000000-0000-0000-0000-0000000000b1');
select public.give_chapeau('group_post', (select v from ids where k='p_e'));
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a2');
do $$ begin
  assert (select count(*) from public.notifications where type in ('group_post_added','group_post_chapeau')) = 0,
    'muted: nothing';
  assert (select chapeau_count from public.get_chapeaus('group_post',
            array[(select v from ids where k='p_e')])) = 1, 'the Chapeau itself counts';
  assert (select muted from public.get_my_groups()), 'muted shown';
end $$;
select public.set_group_muted((select v from ids where k='g'), false);

-- ---------------------------------------------------------------
-- 4. Group lists
-- ---------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
insert into ids values ('l', public.create_group_list((select v from ids where k='g'), 'Lisbon', 'For May'));
insert into public.member_list_items (list_id, entity_type, entity_id, note)
values ((select v from ids where k='l'), 'restaurant', '00000000-0000-0000-0000-0000000000b1', 'Owner pick');
do $$ begin
  assert (select count(*) from public.get_my_member_lists()) = 0, 'group list not under my lists';
  assert public.get_member_list((select v from ids where k='l')) is null, 'not through get_member_list';
  assert (select count(*) from public.get_group_lists((select v from ids where k='g'))) = 1, 'in the group';
  assert (select item_count from public.get_group_lists((select v from ids where k='g'))) = 1, 'one place';
end $$;
select pg_temp.must_fail($q$select public.follow_member_list((select v from ids where k='l'))$q$, 'could not be found');
select pg_temp.must_fail($q$select public.copy_member_list((select v from ids where k='l'))$q$, 'could not be found');
select pg_temp.must_fail($q$select public.reset_member_list_link((select v from ids where k='l'))$q$, 'could not be found');
select pg_temp.must_fail($q$update public.member_lists set visibility = 'link' where id = (select v from ids where k='l')$q$,
  'member_lists_group_private');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000a2');
do $$
declare j jsonb;
begin
  assert (select count(*) from public.notifications where type = 'group_list_added') = 1, 'M hears the list';
  assert (select group_list_title from public.get_notifications_v10() where type = 'group_list_added') = 'Lisbon',
    'list title';
  j := public.get_group_list((select v from ids where k='l'));
  assert j->'items'->0->>'added_by_name' = 'Owner', 'added by Owner';
  assert not (j->'items'->0->>'can_edit_note')::boolean, 'not M''s note';
  assert not (j->>'can_manage')::boolean, 'M cannot rename O''s list';
  update public.member_list_items set note = 'hijack' where list_id = (select v from ids where k='l');
  assert (select note from public.member_list_items where list_id = (select v from ids where k='l')) = 'Owner pick',
    'note unchanged';
  delete from public.member_list_items where list_id = (select v from ids where k='l');
  assert (select count(*) from public.member_list_items where list_id = (select v from ids where k='l')) = 0,
    'M removed the place';
  insert into public.member_list_items (list_id, entity_type, entity_id, note)
  values ((select v from ids where k='l'), 'restaurant', '00000000-0000-0000-0000-0000000000b1', 'M pick');
  update public.member_list_items set note = 'M pick, edited' where list_id = (select v from ids where k='l');
  j := public.get_group_list((select v from ids where k='l'));
  assert j->'items'->0->>'added_by_name' = 'Member', 'added by Member';
  assert j->'items'->0->>'note' = 'M pick, edited', 'own note edited';
  assert (j->'items'->0->>'can_edit_note')::boolean, 'own note editable';
  update public.member_lists set title = 'Hijack' where id = (select v from ids where k='l');
  delete from public.member_lists where id = (select v from ids where k='l');
  assert (select title from public.member_lists where id = (select v from ids where k='l')) = 'Lisbon',
    'M cannot rename or delete';
end $$;
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a4');
do $$ begin
  assert (select count(*) from public.member_lists where group_id is not null) = 0, 'F no lists';
  assert (select count(*) from public.member_list_items) = 0, 'F no items';
  assert public.get_group_list((select v from ids where k='l')) is null, 'F null';
  assert (select count(*) from public.get_group_lists((select v from ids where k='g'))) = 0, 'F none';
end $$;
select pg_temp.must_fail($q$insert into public.member_list_items (list_id, entity_type, entity_id)
  values ((select v from ids where k='l'), 'restaurant', '00000000-0000-0000-0000-0000000000b1')$q$, 'row-level security');
select pg_temp.must_fail($q$select public.create_group_list((select v from ids where k='g'), 'x')$q$, 'no longer available');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a3');
do $$ begin
  assert public.get_group_list((select v from ids where k='l')) is null, 'invitee null';
end $$;
select pg_temp.must_fail($q$insert into public.member_list_items (list_id, entity_type, entity_id)
  values ((select v from ids where k='l'), 'restaurant', '00000000-0000-0000-0000-0000000000b1')$q$, 'row-level security');
-- personal lists still work as before
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a4');
insert into public.member_lists (title) values ('Mine');
insert into public.member_list_items (list_id, entity_type, entity_id)
select id, 'restaurant', '00000000-0000-0000-0000-0000000000b1' from public.member_lists where title = 'Mine';
do $$ begin
  assert (select count(*) from public.get_my_member_lists()) = 1, 'personal list fine';
  assert (select added_by from public.member_list_items limit 1) = '00000000-0000-0000-0000-0000000000a4',
    'added_by set';
  assert (public.get_member_list((select id from public.member_lists where title = 'Mine'))->>'access') = 'owner',
    'get_member_list unchanged for own list';
end $$;

-- ---------------------------------------------------------------
-- 5. A block made later between two members (I joins, then I blocks M)
-- ---------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a3');
select public.respond_to_group_invite((select v from ids where k='g'), true);
select pg_temp.as_admin();
insert into public.friendships (requester_id, addressee_id, status, blocked_by)
values ('00000000-0000-0000-0000-0000000000a3', '00000000-0000-0000-0000-0000000000a2', 'blocked',
        '00000000-0000-0000-0000-0000000000a3');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a3');
do $$ begin
  assert (select count(*) from public.get_group_feed((select v from ids where k='g')) f
           where f.author_id = '00000000-0000-0000-0000-0000000000a2') = 0, 'blocked: M''s posts hidden';
  assert (select count(*) from public.group_posts
           where author_id = '00000000-0000-0000-0000-0000000000a2') = 0, 'and through RLS';
  assert (select count(*) from public.get_group_feed((select v from ids where k='g'))) = 1, 'O''s post shown';
  assert jsonb_array_length(public.get_group((select v from ids where k='g'))->'members') = 2, 'M not listed';
  assert jsonb_array_length(public.get_group_list((select v from ids where k='l'))->'items') = 0,
    'M''s entry hidden';
  assert (select count(*) from storage.objects
           where name = '00000000-0000-0000-0000-0000000000a2/one.jpg') = 0, 'M''s photo hidden';
end $$;
select pg_temp.must_fail($q$select public.give_chapeau('group_post', (select v from ids where k='p_r'))$q$,
  'no longer available');

-- ---------------------------------------------------------------
-- 6. Deleting a post, a photo, a wine; leaving; removing; succession
-- ---------------------------------------------------------------
select pg_temp.must_fail($q$select public.delete_group_post((select v from ids where k='p_e'))$q$, 'could not be found');
select pg_temp.as_admin();
delete from public.photos where id = '00000000-0000-0000-0000-0000000000d1';
do $$ begin
  assert (select photo_paths from public.group_posts where id = (select v from ids where k='p_v')) = '{}',
    'deleted photo leaves the post';
end $$;
delete from public.cellar_wines where id = '00000000-0000-0000-0000-0000000000e1';
do $$ begin
  assert not exists (select 1 from public.group_posts where id = (select v from ids where k='p_w')),
    'deleted wine takes the post';
  assert not exists (select 1 from public.notifications where subject_id = (select v from ids where k='p_w')),
    'and its notifications';
end $$;
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
select public.delete_group_post((select v from ids where k='p_e'));
do $$ begin
  assert not exists (select 1 from public.chapeaus where subject_id = (select v from ids where k='p_e')),
    'post Chapeaus gone';
end $$;
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a2');
select public.leave_group((select v from ids where k='g'));
do $$ begin
  assert (select count(*) from public.get_my_groups()) = 0, 'M left';
  assert (select count(*) from public.notifications where subject_type in ('group_post','member_list')) = 0,
    'M''s group notifications gone';
end $$;
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
do $$
declare j jsonb;
begin
  assert (select count(*) from public.group_posts where author_id = '00000000-0000-0000-0000-0000000000a2') = 0,
    'M''s posts left with M';
  j := public.get_group_list((select v from ids where k='l'));
  assert jsonb_array_length(j->'items') = 1, 'M''s place stays';
  assert j->'items'->0->'added_by_name' = 'null'::jsonb, 'shown as a former member';
end $$;
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a3');
insert into ids values ('l2', public.create_group_list((select v from ids where k='g'), 'Wines'));
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
select public.remove_group_member((select v from ids where k='g'), '00000000-0000-0000-0000-0000000000a3');
do $$ begin
  assert (select owner_id from public.member_lists where id = (select v from ids where k='l2'))
         = '00000000-0000-0000-0000-0000000000a1', 'removed member''s list passes to creator';
end $$;
select public.invite_to_group((select v from ids where k='g'), array['00000000-0000-0000-0000-0000000000a4']::uuid[]);
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a4');
select public.respond_to_group_invite((select v from ids where k='g'), true);
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
select public.leave_group((select v from ids where k='g'));
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a4');
do $$ begin
  assert (select is_owner from public.get_my_groups()), 'F is the creator now';
  assert (select owner_id from public.member_lists where id = (select v from ids where k='l'))
         = '00000000-0000-0000-0000-0000000000a4', 'lists pass on';
end $$;
select public.leave_group((select v from ids where k='g'));
select pg_temp.as_admin();
do $$ begin
  assert not exists (select 1 from public.groups where id = (select v from ids where k='g')), 'empty group deleted';
  assert not exists (select 1 from public.member_lists where group_id is not null), 'its lists too';
  assert not exists (select 1 from public.notifications where subject_type in ('group_post','member_list')),
    'no orphan notifications';
end $$;

-- ---------------------------------------------------------------
-- 7. delete_group by the creator
-- ---------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a4');
insert into ids values ('g4', public.create_group('Short lived'));
select public.share_to_group((select v from ids where k='g4'), 'restaurant', '00000000-0000-0000-0000-0000000000b1');
select public.delete_group((select v from ids where k='g4'));
do $$ begin
  assert (select count(*) from public.get_my_groups()) = 0, 'deleted';
end $$;

-- ---------------------------------------------------------------
-- 8. Deleting an account that owns groups with posts, lists, Chapeaus
-- ---------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
insert into ids values ('g2', public.create_group('Second'));
select public.invite_to_group((select v from ids where k='g2'), array['00000000-0000-0000-0000-0000000000a2']::uuid[]);
insert into ids values ('g3', public.create_group('Alone'));
select public.share_to_group((select v from ids where k='g3'), 'restaurant', '00000000-0000-0000-0000-0000000000b1');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a2');
select public.respond_to_group_invite((select v from ids where k='g2'), true);
insert into ids values ('l3', public.create_group_list((select v from ids where k='g2'), 'M list'));
insert into public.member_list_items (list_id, entity_type, entity_id)
values ((select v from ids where k='l3'), 'restaurant', '00000000-0000-0000-0000-0000000000b1');
select public.share_to_group((select v from ids where k='g2'), 'restaurant', '00000000-0000-0000-0000-0000000000b1');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
insert into ids values ('l4', public.create_group_list((select v from ids where k='g2'), 'O list'));
insert into public.member_list_items (list_id, entity_type, entity_id)
values ((select v from ids where k='l4'), 'restaurant', '00000000-0000-0000-0000-0000000000b1');
select public.share_to_group((select v from ids where k='g2'), 'restaurant', '00000000-0000-0000-0000-0000000000b1');
select public.give_chapeau('group_post', (select gp.id from public.group_posts gp
  where gp.group_id = (select v from ids where k='g2') and gp.author_id = '00000000-0000-0000-0000-0000000000a2'));
select pg_temp.as_admin();
delete from auth.users where id = '00000000-0000-0000-0000-0000000000a1';
do $$ begin
  assert not exists (select 1 from public.groups where id = (select v from ids where k='g3')), 'sole group gone';
  assert (select role from public.group_members where group_id = (select v from ids where k='g2')
           and user_id = '00000000-0000-0000-0000-0000000000a2') = 'owner', 'M took over';
  assert (select count(*) from public.group_posts where group_id = (select v from ids where k='g2')) = 1,
    'only M''s post left';
  assert not exists (select 1 from public.chapeaus where subject_type = 'group_post'), 'O''s Chapeau gone';
  assert exists (select 1 from public.member_lists where id = (select v from ids where k='l3')), 'M list stays';
  assert (select owner_id from public.member_lists where id = (select v from ids where k='l4'))
         = '00000000-0000-0000-0000-0000000000a2', 'O''s group list passes to M, not deleted';
  assert (select count(*) from public.member_list_items where list_id = (select v from ids where k='l4')
           and added_by is null) = 1, 'O''s place stays, nameless';
  assert not exists (select 1 from public.groups where id = (select v from ids where k='g3')), 'sole group gone';
end $$;

select 'ALL PASSED';

rollback;
