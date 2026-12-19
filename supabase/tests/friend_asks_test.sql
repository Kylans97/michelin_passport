-- Ask your friends (20261102500000): RLS and RPCs under impersonation, on a
-- local replay (scratch stack only, never production): psql -f this file.
-- One transaction, rolled back. Every check raises on failure; ends ALL
-- PASSED.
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

create or replace function pg_temp.check(ok boolean, what text) returns void
language plpgsql as $$
begin
  if not coalesce(ok, false) then raise exception 'FAILED: %', what; end if;
end $$;

-- ---------------------------------------------------------------
-- Fixtures (as postgres)
--   E asks. A and B are E's friends and each other's. C is E's friend
--   only. X is E's friend and has blocked A. S is a stranger.
-- ---------------------------------------------------------------
insert into auth.users (instance_id, id, aud, role, email, raw_user_meta_data, created_at, updated_at)
select '00000000-0000-0000-0000-000000000000', u.id, 'authenticated', 'authenticated',
       u.n || '@test.local', jsonb_build_object('username', u.n, 'display_name', initcap(u.n)), now(), now()
  from (values
    ('00000000-0000-0000-0000-0000000000e1'::uuid, 'eva'),
    ('00000000-0000-0000-0000-0000000000a1'::uuid, 'anna'),
    ('00000000-0000-0000-0000-0000000000b1'::uuid, 'bram'),
    ('00000000-0000-0000-0000-0000000000c1'::uuid, 'cas'),
    ('00000000-0000-0000-0000-0000000000f1'::uuid, 'xander'),
    ('00000000-0000-0000-0000-0000000000d1'::uuid, 'sam')
  ) u(id, n);

insert into public.friendships (requester_id, addressee_id, status, blocked_by) values
  ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-0000000000a1', 'accepted', null),
  ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-0000000000b1', 'accepted', null),
  ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-0000000000c1', 'accepted', null),
  ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-0000000000f1', 'accepted', null),
  ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000b1', 'accepted', null),
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a1', 'blocked', '00000000-0000-0000-0000-0000000000f1');

insert into public.restaurants (id, restaurant_code, name, city_id, country_code, address, location, michelin_stars)
select ('00000000-0000-0000-0000-00000000010' || g)::uuid, 'TEST-ASK-R' || g, 'Ask Test ' || g,
       (select id from public.cities where country_code = 'NL' order by name limit 1), 'NL', 'Street ' || g,
       'SRID=4326;POINT(4.9 52.37)', null
  from generate_series(1, 7) g;
insert into public.hotels (id, hotel_code, name, city_id, country_code, address, location, michelin_keys)
values ('00000000-0000-0000-0000-000000000201', 'TEST-ASK-H1', 'Ask Test Hotel',
        (select id from public.cities where country_code = 'NL' order by name limit 1), 'NL', 'Hotel Street 1',
        'SRID=4326;POINT(4.9 52.37)', 1);

-- ---------------------------------------------------------------
-- 0. Privileges
-- ---------------------------------------------------------------
do $$
declare f text;
begin
  for f in
    select p.oid::regprocedure::text from pg_proc p
     where p.pronamespace = 'public'::regnamespace
       and p.proname in ('can_see_friend_ask', 'friend_ask_are_friends', 'can_see_friend_ask_answer',
         'create_friend_ask', 'answer_friend_ask', 'pass_friend_ask', 'remove_friend_ask_answer',
         'close_friend_ask', 'delete_friend_ask', 'friend_asks_after_delete', 'get_friend_asks',
         'get_friend_ask_answers', 'get_notifications_v14', 'get_unread_notification_count_v14')
  loop
    if has_function_privilege('anon', f, 'EXECUTE') then
      raise exception 'anon can execute %', f;
    end if;
  end loop;
  if has_function_privilege('authenticated', 'public.friend_ask_are_friends(uuid,uuid)', 'EXECUTE') then
    raise exception 'members can ask whether two others are friends';
  end if;
  if has_table_privilege('anon', 'public.friend_asks', 'SELECT')
     or has_table_privilege('authenticated', 'public.friend_asks', 'INSERT')
     or has_table_privilege('authenticated', 'public.friend_ask_answers', 'INSERT')
     or has_table_privilege('authenticated', 'public.friend_ask_recipients', 'UPDATE') then
    raise exception 'a table is writable or anon can read';
  end if;
end $$;

-- ---------------------------------------------------------------
-- 1. Asking
-- ---------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000e1');
select pg_temp.must_fail($q$select public.create_friend_ask('   ')$q$, '1 to 200');
select pg_temp.must_fail($q$select public.create_friend_ask('Dinner?', null, null, 'restaurant', array['00000000-0000-0000-0000-0000000000d1']::uuid[])$q$, 'at least one friend');
create temp table t_ask as
  select public.create_friend_ask('A special dinner for two', null, null, 'restaurant', null, true) as id;
grant select on t_ask to authenticated;

select pg_temp.as_admin();
select pg_temp.check((select count(*) from public.friend_ask_recipients where ask_id = (select id from t_ask)) = 4, 'four friends asked');
select pg_temp.check((select count(*) from public.notifications where type = 'friend_ask_received' and subject_id = (select id from t_ask)) = 4, 'four notifications');
select pg_temp.check(not exists (select 1 from public.friend_ask_recipients where user_id = '00000000-0000-0000-0000-0000000000d1'), 'stranger not asked');

-- The stranger sees nothing and cannot answer.
select pg_temp.as_user('00000000-0000-0000-0000-0000000000d1');
select pg_temp.check((select count(*) from public.friend_asks) = 0, 'stranger reads no ask');
select pg_temp.check((select count(*) from public.get_friend_asks()) = 0, 'stranger lists no ask');
select pg_temp.must_fail(format($q$select public.answer_friend_ask(%L, 'restaurant', '00000000-0000-0000-0000-000000000101')$q$, (select id from t_ask)), 'no longer available');

-- A recipient sees the ask and only their own recipient row.
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
select pg_temp.check((select count(*) from public.get_friend_asks()) = 1, 'anna lists the ask');
select pg_temp.check((select count(*) from public.friend_ask_recipients) = 1, 'anna sees only her own recipient row');
select pg_temp.check((select is_mine from public.get_friend_asks()) = false, 'not mine for anna');

-- ---------------------------------------------------------------
-- 2. Answering
-- ---------------------------------------------------------------
create temp table t_ans as
  select public.answer_friend_ask((select id from t_ask), 'restaurant', '00000000-0000-0000-0000-000000000101', 'Ask for the counter seats') as id;
select pg_temp.check(
  public.answer_friend_ask((select id from t_ask), 'restaurant', '00000000-0000-0000-0000-000000000101') = (select id from t_ans),
  'the same place twice returns the first answer');
select pg_temp.must_fail(format($q$select public.answer_friend_ask(%L, 'hotel', '00000000-0000-0000-0000-000000000201')$q$, (select id from t_ask)), 'asks for restaurants');
select public.answer_friend_ask((select id from t_ask), 'restaurant', ('00000000-0000-0000-0000-00000000010' || g)::uuid)
  from generate_series(2, 5) g;
select pg_temp.must_fail(format($q$select public.answer_friend_ask(%L, 'restaurant', '00000000-0000-0000-0000-000000000106')$q$, (select id from t_ask)), 'up to 5 places');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000b1');
select public.answer_friend_ask((select id from t_ask), 'restaurant', '00000000-0000-0000-0000-000000000107', 'Lovely wine list');

select pg_temp.as_admin();
-- One transaction gives every answer the same now(): make Bram's the latest.
update public.friend_ask_answers set created_at = now() + interval '1 minute'
 where author_id = '00000000-0000-0000-0000-0000000000b1';
select pg_temp.check((select count(*) from public.notifications where type = 'friend_ask_answered'
                       and recipient_id = '00000000-0000-0000-0000-0000000000e1') = 1, 'one answered notification per ask while unread');

-- ---------------------------------------------------------------
-- 3. Who sees which answers and names
-- ---------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000e1');
select pg_temp.check((select count(*) from public.get_friend_ask_answers((select id from t_ask))) = 6, 'eva sees all six answers');
select pg_temp.check((select count(*) from public.get_friend_ask_answers((select id from t_ask)) where author_id is null) = 0, 'eva sees every name');
select pg_temp.check((select answer_count from public.get_friend_asks()) = 6, 'answer count six');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000b1');
select pg_temp.check((select count(*) from public.get_friend_ask_answers((select id from t_ask))
                       where author_id = '00000000-0000-0000-0000-0000000000a1') = 5, 'bram sees anna by name');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000c1');
select pg_temp.check((select count(*) from public.get_friend_ask_answers((select id from t_ask))) = 6, 'cas sees all answers');
select pg_temp.check((select count(*) from public.get_friend_ask_answers((select id from t_ask)) where author_id is null) = 6, 'cas sees no names: not friends with anna or bram');
select pg_temp.check((select count(*) from public.friend_ask_answers) = 6, 'cas reads the rows too');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000f1');
select pg_temp.check((select count(*) from public.get_friend_ask_answers((select id from t_ask))) = 1, 'xander sees only bram''s answer: anna is blocked');
select pg_temp.check((select count(*) from public.friend_ask_answers) = 1, 'xander reads one row');

-- ---------------------------------------------------------------
-- 4. No idea
-- ---------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000c1');
select public.pass_friend_ask((select id from t_ask));
select pg_temp.check((select passed from public.get_friend_asks()), 'cas passed');
select pg_temp.check((select is_read from public.notifications where recipient_id = auth.uid() and type = 'friend_ask_received'), 'cas notification read');

-- ---------------------------------------------------------------
-- 5. Notification readers
-- ---------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000e1');
select pg_temp.check((select count(*) from public.get_notifications_v14() where type = 'friend_ask_answered') = 1, 'v14 shows the answer');
select pg_temp.check((select other_user_id from public.get_notifications_v14() where type = 'friend_ask_answered') = '00000000-0000-0000-0000-0000000000b1', 'latest answerer named');
select pg_temp.check((select ask_question from public.get_notifications_v14() where type = 'friend_ask_answered') = 'A special dinner for two', 'question carried');
select pg_temp.check((select ask_answer_count from public.get_notifications_v14() where type = 'friend_ask_answered') = 6, 'count carried');
select pg_temp.check((select count(*) from public.get_notifications_v13() where type like 'friend_ask%') = 0, 'v13 hides it');
select pg_temp.check((select count(*) from public.get_notifications_v12() where type like 'friend_ask%') = 0, 'v12 hides it');
select pg_temp.check((select count(*) from public.get_notifications_v3() where type like 'friend_ask%') = 0, 'v3 hides it');
select pg_temp.check((select count(*) from public.get_notifications() where type like 'friend_ask%') = 0, 'v1 hides it');
select pg_temp.check(public.get_unread_notification_count_v14() = public.get_unread_notification_count_v13() + 1, 'counts differ by the new one');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
select pg_temp.check((select other_user_id from public.get_notifications_v14() where type = 'friend_ask_received') = '00000000-0000-0000-0000-0000000000e1', 'asker named on the question');
select pg_temp.check((select count(*) from public.get_notifications_v13() where type like 'friend_ask%') = 0, 'v13 hides the question');

-- ---------------------------------------------------------------
-- 6. Removing, closing, unfriending, deleting
-- ---------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000c1');
select public.remove_friend_ask_answer((select id from t_ans));
select pg_temp.as_admin();
select pg_temp.check(exists (select 1 from public.friend_ask_answers where id = (select id from t_ans)), 'cas cannot remove anna''s answer');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
select public.remove_friend_ask_answer((select id from t_ans));
select pg_temp.as_admin();
select pg_temp.check(not exists (select 1 from public.friend_ask_answers where id = (select id from t_ans)), 'anna removes her answer');

select pg_temp.as_user('00000000-0000-0000-0000-0000000000e1');
select public.close_friend_ask((select id from t_ask));
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
select pg_temp.must_fail(format($q$select public.answer_friend_ask(%L, 'restaurant', '00000000-0000-0000-0000-000000000106')$q$, (select id from t_ask)), 'closed');
select pg_temp.check((select is_open from public.get_friend_asks()) = false, 'closed for anna');

-- Bram stops being Eva's friend: the ask and his answer go from both sides.
select pg_temp.as_admin();
delete from public.friendships
 where requester_id = '00000000-0000-0000-0000-0000000000e1' and addressee_id = '00000000-0000-0000-0000-0000000000b1';
select pg_temp.as_user('00000000-0000-0000-0000-0000000000b1');
select pg_temp.check((select count(*) from public.get_friend_asks()) = 0, 'bram no longer sees it');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000e1');
select pg_temp.check((select count(*) from public.get_friend_ask_answers((select id from t_ask))) = 4, 'bram''s answer hidden from eva');
select pg_temp.check((select count(*) from public.get_notifications_v14() where type = 'friend_ask_answered') = 1, 'answered notification stays while answers remain');

-- Only the author deletes; notifications go with it.
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
select public.delete_friend_ask((select id from t_ask));
select pg_temp.as_admin();
select pg_temp.check(exists (select 1 from public.friend_asks where id = (select id from t_ask)), 'anna cannot delete eva''s ask');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000e1');
select public.delete_friend_ask((select id from t_ask));
select pg_temp.as_admin();
select pg_temp.check(not exists (select 1 from public.friend_asks where id = (select id from t_ask)), 'eva deletes her ask');
select pg_temp.check(not exists (select 1 from public.notifications where subject_type = 'friend_ask'), 'its notifications are gone');

-- ---------------------------------------------------------------
-- 7. Five open asks at most; hotels; a city sets the country
-- ---------------------------------------------------------------
select pg_temp.as_user('00000000-0000-0000-0000-0000000000e1');
select public.create_friend_ask('Ask ' || g, null, null, 'both', array['00000000-0000-0000-0000-0000000000a1']::uuid[]) from generate_series(1, 4) g;
create temp table t_city as
  select public.create_friend_ask('Where to stay', (select id from public.cities where country_code = 'NL' order by name limit 1), 'FR', 'hotel',
                                  array['00000000-0000-0000-0000-0000000000a1']::uuid[]) as id;
select pg_temp.must_fail($q$select public.create_friend_ask('One too many', null, null, 'both', array['00000000-0000-0000-0000-0000000000a1']::uuid[])$q$, 'up to 5 open');
select pg_temp.check((select country_code from public.friend_asks where id = (select id from t_city)) = 'NL', 'the city decides the country');
select pg_temp.check((select country_name from public.get_friend_asks() where id = (select id from t_city)) is not null, 'the country is named');
select pg_temp.as_user('00000000-0000-0000-0000-0000000000a1');
select pg_temp.check(public.answer_friend_ask((select id from t_city), 'hotel', '00000000-0000-0000-0000-000000000201') is not null, 'a hotel for a hotel question');
select pg_temp.must_fail(format($q$select public.answer_friend_ask(%L, 'restaurant', '00000000-0000-0000-0000-000000000101')$q$, (select id from t_city)), 'asks for hotels');

-- ---------------------------------------------------------------
-- 8. Checks widened
-- ---------------------------------------------------------------
select pg_temp.as_admin();
select pg_temp.check(pg_get_constraintdef((select oid from pg_constraint where conname = 'content_reports_content_type_check')) like '%friend_ask_answer%', 'reports accept an answer');
select pg_temp.check(pg_get_constraintdef((select oid from pg_constraint where conname = 'app_usage_events_event_name_check')) like '%friend_ask_answer_saved%', 'usage events widened');

select 'ALL PASSED';

rollback;
