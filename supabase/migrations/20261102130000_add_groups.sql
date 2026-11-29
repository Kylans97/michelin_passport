-- Groups: small circles of friends who share venues, events, visits and
-- wines on purpose, answer with Chapeau, and keep lists together.
--
-- Product owner, 2026-11-29: "I want to be able to make groups and invite
-- friends to the group. Here I want to share venues, events, wines I had
-- and respond with Chapeau's." and "In those groups I also want to make
-- shared lists with the people in the group".
--
-- Decided by the product owner the same day:
--   1. Shared on purpose. Nothing enters a group by itself: a member
--      shares a venue, an event, one of their own visits or stays, or one
--      of their own wines (Cellar or visit wine), with an optional note.
--      A shared visit is visible to the group's members only, never to
--      anyone else, even when the visit itself is private.
--   2. Any member invites their own accepted friends; you can only be
--      invited by a friend; you accept or decline; members can leave; the
--      creator removes members and renames or deletes the group. Never
--      across a block.
--   3. Chapeau on a group post, one per person per post, through the
--      existing chapeaus table (new subject_type 'group_post').
--   4. Shared lists in a group: every member adds and removes places and
--      notes, and the list shows who added what. Reuses member_lists with
--      a nullable group_id.
--   5. An invite is pushed; new posts, new lists and Chapeaus on your post
--      appear in Notifications without a push. Each member can mute a
--      group. Notification readers move on to v10; v9 and older filter
--      the new types out, so shipped builds never see a type they cannot
--      render.
--
-- Decided in the session that wrote this (to confirm with the product
-- owner, see docs/Plannnig/CHANGELOG.md):
--   * A shared visit or wine is a snapshot: the post carries what the
--     poster saw when sharing (venue, date, rating, and their note and
--     the photos they ticked). Editing the visit later does not change
--     the post; deleting the visit, the wine or a photo removes it from
--     the post too (foreign keys cascade; a deleted photo's path is taken
--     out by a trigger). Photos are readable by members through one more
--     storage policy that only looks at paths a post holds.
--   * The creator role passes on: when the creator leaves (or deletes
--     their account) the longest-standing member becomes the one who can
--     rename, remove and delete. A group with no members left is deleted.
--   * Leaving takes your posts and your Chapeaus in that group with you.
--     Lists you started stay with the group (they pass to the creator, or
--     on deleting your account to the creator or the longest-standing
--     member); places you added stay, shown as added by a former member.
--   * A block made later between two members keeps both in the group but
--     hides each one's posts, list entries and Chapeau names from the
--     other; an invite or a join is refused when it would put two blocked
--     members in one group (the inviter is not told why).
--   * Limits: 50 people per group (members and open invites), 30 groups
--     created per member, names 60 characters, descriptions 200, notes
--     280, 6 photos per shared visit.
--
-- Written 2026-11-29 on claude/groups. The number is sort order, not a
-- date: it follows 20261102120000, the highest migration on any branch
-- that day.
--
-- PREPARED, NOT APPLIED until the product owner says yes. Purely
-- additive for shipped builds: get_my_member_lists only leaves out group
-- lists (which no shipped build can make), get_chapeaus keeps its shape,
-- and every notification reader a shipped build calls (v9 and older)
-- filters the four new types out.
--
-- Every SECURITY DEFINER function below has its own
-- `revoke execute ... from public, anon` in this file (CLAUDE.md).
-- Tested on a local replay of every migration (200, up clean) with
-- supabase/tests/groups_test.sql, impersonating creator, member, invitee,
-- friend outside the group, stranger, a blocked pair and anon; and
-- supabase/tests/member_lists_test.sql rerun unchanged. Details in
-- docs/Plannnig/CHANGELOG.md.

begin;

-- ============================================================
-- 1. Tables
-- ============================================================

create table public.groups (
  id           uuid primary key default gen_random_uuid(),
  name         text not null check (char_length(btrim(name)) between 1 and 60),
  description  text check (description is null or char_length(description) <= 200),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

-- One row per person per group. The creator role lives here (role
-- 'owner'), not as a column on groups, so deleting an account never has
-- two foreign keys fighting over the same group row.
create table public.group_members (
  id          uuid primary key default gen_random_uuid(),
  group_id    uuid not null references public.groups(id) on delete cascade,
  user_id     uuid not null references public.profiles(id) on delete cascade,
  status      text not null check (status in ('invited', 'member', 'declined')),
  role        text not null default 'member' check (role in ('owner', 'member')),
  invited_by  uuid references public.profiles(id) on delete set null,
  invited_at  timestamptz not null default now(),
  joined_at   timestamptz,
  muted       boolean not null default false,
  unique (group_id, user_id),
  constraint group_members_owner_is_member check (role = 'member' or status = 'member')
);

create index group_members_user_idx on public.group_members (user_id, status);
create unique index group_members_one_owner on public.group_members (group_id) where role = 'owner';

create table public.group_posts (
  id             uuid primary key default gen_random_uuid(),
  group_id       uuid not null references public.groups(id) on delete cascade,
  author_id      uuid not null references public.profiles(id) on delete cascade,
  kind           text not null check (kind in ('restaurant', 'hotel', 'event', 'visit', 'wine')),
  restaurant_id  uuid references public.restaurants(id) on delete cascade,
  hotel_id       uuid references public.hotels(id) on delete cascade,
  event_id       uuid references public.events(id) on delete cascade,
  visit_id       uuid references public.visits(id) on delete cascade,
  visit_wine_id  uuid references public.visit_wines(id) on delete cascade,
  cellar_wine_id uuid references public.cellar_wines(id) on delete cascade,
  note           text check (note is null or char_length(note) <= 280),
  -- A visit or a wine as the poster saw it when sharing. Null for a
  -- venue or an event, which are always read live.
  snapshot       jsonb,
  -- visit-photos storage paths the poster chose to include.
  photo_paths    text[] not null default '{}',
  created_at     timestamptz not null default now(),
  constraint group_posts_one_subject check (
    num_nonnulls(restaurant_id, hotel_id, event_id, visit_id, visit_wine_id, cellar_wine_id) = 1
    and (kind <> 'restaurant' or restaurant_id is not null)
    and (kind <> 'hotel' or hotel_id is not null)
    and (kind <> 'event' or event_id is not null)
    and (kind <> 'visit' or visit_id is not null)
    and (kind <> 'wine' or visit_wine_id is not null or cellar_wine_id is not null)
  ),
  constraint group_posts_photos check (cardinality(photo_paths) <= 6)
);

create index group_posts_feed_idx on public.group_posts (group_id, created_at desc);
create index group_posts_author_idx on public.group_posts (author_id);
create index group_posts_photo_paths_idx on public.group_posts using gin (photo_paths);

-- Shared lists are member_lists with a group (section 11).
alter table public.member_lists
  add column group_id uuid references public.groups(id) on delete cascade,
  add constraint member_lists_group_private check (group_id is null or visibility = 'private');

create index member_lists_group_idx on public.member_lists (group_id, updated_at desc)
  where group_id is not null;

-- Who put a place on a list. Null on entries made before this migration
-- (their list's owner, who was the only one who could add).
alter table public.member_list_items
  add column added_by uuid references public.profiles(id) on delete set null;

alter table public.groups enable row level security;
alter table public.group_members enable row level security;
alter table public.group_posts enable row level security;

-- ============================================================
-- 2. Access helpers
-- ============================================================

-- The caller's status in a group: 'member', 'invited', or null.
create function public.group_status(p_group_id uuid)
returns text
language sql
stable
security definer
set search_path = public
as $$
  select gm.status
    from public.group_members gm
   where gm.group_id = p_group_id
     and gm.user_id = auth.uid()
     and gm.status in ('member', 'invited');
$$;

revoke execute on function public.group_status(uuid) from public, anon;
grant execute on function public.group_status(uuid) to authenticated;

create function public.is_group_member(p_group_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.group_members gm
     where gm.group_id = p_group_id
       and gm.user_id = auth.uid()
       and gm.status = 'member'
  );
$$;

revoke execute on function public.is_group_member(uuid) from public, anon;
grant execute on function public.is_group_member(uuid) to authenticated;

-- A post (or anything else by [p_author]) in a group the caller belongs
-- to, unless the two have blocked each other.
create function public.group_post_visible(p_group_id uuid, p_author uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.is_group_member(p_group_id)
     and (p_author is null
          or p_author = auth.uid()
          or not public.member_list_blocked(p_author, auth.uid()));
$$;

revoke execute on function public.group_post_visible(uuid, uuid) from public, anon;
grant execute on function public.group_post_visible(uuid, uuid) to authenticated;

-- Whether [p_user] has a block with anyone who is a member of the group.
create function public.group_has_block_with(p_group_id uuid, p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.group_members gm
     where gm.group_id = p_group_id
       and gm.status = 'member'
       and gm.user_id <> p_user
       and public.member_list_blocked(gm.user_id, p_user)
  );
$$;

revoke execute on function public.group_has_block_with(uuid, uuid) from public, anon, authenticated;

-- A member's name as the app shows it: display name, else @username.
create function public.group_member_name(p_user uuid)
returns text
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(nullif(btrim(p.display_name), ''), '@' || p.username)
    from public.profiles p
   where p.id = p_user;
$$;

revoke execute on function public.group_member_name(uuid) from public, anon, authenticated;

-- In-app notification to every member but [p_actor]: not muted, not
-- blocked with the actor. Never pushed (none of these types is in
-- notify_push_for_notifications' list).
create function public.group_notify_members(
  p_group_id uuid,
  p_actor uuid,
  p_type text,
  p_subject_type text,
  p_subject_id uuid
)
returns void
language sql
security definer
set search_path = public
as $$
  insert into public.notifications (recipient_id, type, subject_type, subject_id)
  select gm.user_id, p_type, p_subject_type, p_subject_id
    from public.group_members gm
   where gm.group_id = p_group_id
     and gm.status = 'member'
     and gm.user_id <> p_actor
     and not gm.muted
     and not public.member_list_blocked(gm.user_id, p_actor);
$$;

revoke execute on function public.group_notify_members(uuid, uuid, text, text, uuid) from public, anon, authenticated;

-- ============================================================
-- 3. Policies and grants: reads only. Every write is an RPC below.
-- ============================================================

create policy groups_select on public.groups
  for select to authenticated
  using (public.group_status(id) is not null);

create policy group_members_select on public.group_members
  for select to authenticated
  using (user_id = auth.uid() or public.is_group_member(group_id));

create policy group_posts_select on public.group_posts
  for select to authenticated
  using (public.group_post_visible(group_id, author_id));

revoke all on public.groups from anon, authenticated;
revoke all on public.group_members from anon, authenticated;
revoke all on public.group_posts from anon, authenticated;
grant select on public.groups to authenticated;
grant select on public.group_members to authenticated;
grant select on public.group_posts to authenticated;

-- ============================================================
-- 4. Notifications: types and subjects
-- ============================================================

alter table public.notifications
  drop constraint notifications_type_check,
  add constraint notifications_type_check
    check (type in (
      'friend_request_received',
      'friend_request_accepted',
      'missing_listing_added',
      'venue_invite_received',
      'venue_invite_accepted',
      'venue_invite_declined',
      'venue_claim_received',
      'venue_claim_approved',
      'venue_claim_rejected',
      'venue_about_approved',
      'venue_about_rejected',
      'venue_photo_approved',
      'venue_photo_rejected',
      'event_approved',
      'event_rejected',
      'trip_invite_received',
      'trip_invite_accepted',
      'followed_venue_event',
      'birthday',
      'booking_window_opening',
      'invite_link_accepted',
      'invite_link_join_request',
      'invite_link_join_approved',
      'invite_link_join_declined',
      'visit_tag_received',
      'visit_tag_accepted',
      'chapeau_received',
      -- to the invitee (pushed): a friend invited you to a group
      'group_invite_received',
      -- to the other members: something was shared in the group
      'group_post_added',
      -- to the other members: a list was started in the group
      'group_list_added',
      -- to the poster: members gave a Chapeau (one row per post while unread)
      'group_post_chapeau'
    ));

alter table public.notifications
  drop constraint notifications_subject_type_check,
  add constraint notifications_subject_type_check
    check (subject_type in (
      'friendship', 'missing_listing_report', 'venue_invite', 'venue_claim',
      'venue_about_submission', 'venue_photo_submission', 'event',
      'planned_trip_member', 'profile', 'booking_reminder',
      'invite_link_redemption', 'visit_companion',
      'visit', 'event_stamp',
      'group_member', 'group_post', 'member_list'
    ));

-- 20261101850000's function, unchanged apart from the type list.
create or replace function public.notify_push_for_notifications()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, vault
as $$
declare
  v_secret text;
  v_ids uuid[];
  v_chunk uuid[];
  v_offset int := 0;
begin
  select array_agg(id) into v_ids
    from new_rows
   where type in ('friend_request_received', 'followed_venue_event', 'birthday',
                  'booking_window_opening', 'invite_link_accepted',
                  'invite_link_join_request', 'visit_tag_received',
                  'group_invite_received');
  if v_ids is null then
    return null;
  end if;

  begin
    select decrypted_secret into v_secret
      from vault.decrypted_secrets
     where name = 'send_push_webhook_secret';

    if v_secret is null then
      raise warning 'notify_push_for_notifications: webhook secret not found in vault — '
        'skipping push for % notification(s)', cardinality(v_ids);
      return null;
    end if;

    while v_offset < cardinality(v_ids) loop
      v_chunk := v_ids[v_offset + 1 : v_offset + 500];
      perform net.http_post(
        url := 'https://wcmxugunvwsrulcpeyrc.supabase.co/functions/v1/send-push',
        body := jsonb_build_object('notification_ids', to_jsonb(v_chunk)),
        headers := jsonb_build_object(
          'Content-Type', 'application/json',
          'x-webhook-secret', v_secret
        ),
        timeout_milliseconds := 10000
      );
      v_offset := v_offset + 500;
    end loop;
  exception when others then
    -- Best-effort: never take the notification insert down with it.
    raise warning 'notify_push_for_notifications: failed to queue push — %', sqlerrm;
  end;
  return null;
end;
$$;

-- ============================================================
-- 5. Housekeeping triggers
-- ============================================================

-- A post goes: its Chapeaus and every notification about it go too.
create function public.group_posts_after_delete()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  delete from public.chapeaus
   where subject_type = 'group_post' and subject_id = old.id;
  delete from public.notifications
   where subject_type = 'group_post' and subject_id = old.id;
  return null;
end;
$$;

revoke execute on function public.group_posts_after_delete() from public, anon, authenticated;

create trigger group_posts_after_delete
  after delete on public.group_posts
  for each row execute function public.group_posts_after_delete();

-- A photo deleted from a visit leaves every post that carried it.
create function public.photos_leave_group_posts()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.group_posts
     set photo_paths = array_remove(photo_paths, old.storage_path)
   where photo_paths @> array[old.storage_path];
  return null;
end;
$$;

revoke execute on function public.photos_leave_group_posts() from public, anon, authenticated;

create trigger photos_leave_group_posts
  after delete on public.photos
  for each row execute function public.photos_leave_group_posts();

-- Someone leaves, is removed, declines or deletes their account. Their
-- posts and Chapeaus in the group go with them, as do their own
-- notifications about it; the creator role passes to the longest-standing
-- member; a group without members is deleted.
create function public.group_members_after_delete()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_next uuid;
begin
  -- The whole group is being deleted: nothing to tidy.
  if not exists (select 1 from public.groups where id = old.group_id) then
    return null;
  end if;

  delete from public.notifications
   where recipient_id = old.user_id
     and ((subject_type = 'group_member' and subject_id = old.id)
       or (subject_type = 'group_post' and subject_id in (
             select id from public.group_posts where group_id = old.group_id))
       or (subject_type = 'member_list' and subject_id in (
             select id from public.member_lists where group_id = old.group_id)));

  delete from public.group_posts
   where group_id = old.group_id and author_id = old.user_id;

  delete from public.chapeaus c
   using public.group_posts gp
   where c.subject_type = 'group_post'
     and c.subject_id = gp.id
     and gp.group_id = old.group_id
     and c.user_id = old.user_id;
  -- A Chapeau notification with no Chapeau left says nothing.
  delete from public.notifications n
   using public.group_posts gp
   where n.type = 'group_post_chapeau'
     and n.subject_id = gp.id
     and gp.group_id = old.group_id
     and not exists (select 1 from public.chapeaus c
                      where c.subject_type = 'group_post' and c.subject_id = gp.id);

  if old.role = 'owner' then
    select gm.user_id into v_next
      from public.group_members gm
     where gm.group_id = old.group_id and gm.status = 'member'
     order by gm.joined_at nulls last, gm.invited_at, gm.id
     limit 1;
    if v_next is null then
      delete from public.groups where id = old.group_id;
      return null;
    end if;
    update public.group_members
       set role = 'owner'
     where group_id = old.group_id and user_id = v_next;
  elsif not exists (select 1 from public.group_members gm
                     where gm.group_id = old.group_id and gm.status = 'member') then
    delete from public.groups where id = old.group_id;
  end if;
  return null;
end;
$$;

revoke execute on function public.group_members_after_delete() from public, anon, authenticated;

create trigger group_members_after_delete
  after delete on public.group_members
  for each row execute function public.group_members_after_delete();

-- ============================================================
-- 6. Making and running a group
-- ============================================================

create function public.create_group(p_name text, p_description text default null)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_id uuid;
begin
  if v_uid is null then
    raise exception 'Not authenticated' using errcode = '42501';
  end if;
  if (select count(*) from public.group_members
       where user_id = v_uid and role = 'owner') >= 30 then
    raise exception 'You have started 30 groups already.' using errcode = '54000';
  end if;
  insert into public.groups (name, description)
  values (btrim(p_name), nullif(btrim(p_description), ''))
  returning id into v_id;
  insert into public.group_members (group_id, user_id, status, role, joined_at)
  values (v_id, v_uid, 'member', 'owner', now());
  return v_id;
end;
$$;

revoke execute on function public.create_group(text, text) from public, anon;
grant execute on function public.create_group(text, text) to authenticated;

-- The creator renames the group or changes its description.
create function public.update_group(p_group_id uuid, p_name text, p_description text default null)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not exists (select 1 from public.group_members
                  where group_id = p_group_id and user_id = auth.uid() and role = 'owner') then
    raise exception 'Only the group''s creator can change this.' using errcode = '42501';
  end if;
  update public.groups
     set name = btrim(p_name),
         description = nullif(btrim(p_description), ''),
         updated_at = now()
   where id = p_group_id;
end;
$$;

revoke execute on function public.update_group(uuid, text, text) from public, anon;
grant execute on function public.update_group(uuid, text, text) to authenticated;

create function public.delete_group(p_group_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not exists (select 1 from public.group_members
                  where group_id = p_group_id and user_id = auth.uid() and role = 'owner') then
    raise exception 'Only the group''s creator can delete it.' using errcode = '42501';
  end if;
  -- Notifications about the group's posts, lists and invites, for everyone.
  delete from public.notifications
   where (subject_type = 'group_member' and subject_id in (
            select id from public.group_members where group_id = p_group_id))
      or (subject_type = 'group_post' and subject_id in (
            select id from public.group_posts where group_id = p_group_id))
      or (subject_type = 'member_list' and subject_id in (
            select id from public.member_lists where group_id = p_group_id));
  delete from public.groups where id = p_group_id;
end;
$$;

revoke execute on function public.delete_group(uuid) from public, anon;
grant execute on function public.delete_group(uuid) to authenticated;

-- Any member invites their own accepted friends. Returns how many were
-- invited: someone already in the group, or who has a block with a
-- member, is passed over without saying why.
create function public.invite_to_group(p_group_id uuid, p_user_ids uuid[])
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_user uuid;
  v_row uuid;
  v_count integer := 0;
begin
  if v_uid is null then
    raise exception 'Not authenticated' using errcode = '42501';
  end if;
  if not public.is_group_member(p_group_id) then
    raise exception 'This group is no longer available.' using errcode = 'P0002';
  end if;
  foreach v_user in array coalesce(p_user_ids, '{}') loop
    if v_user = v_uid then
      continue;
    end if;
    if not public.member_list_are_friends(v_uid, v_user) then
      raise exception 'You can invite only your friends.' using errcode = '42501';
    end if;
    if exists (select 1 from public.group_members
                where group_id = p_group_id and user_id = v_user
                  and status in ('member', 'invited')) then
      continue;
    end if;
    if public.group_has_block_with(p_group_id, v_user) then
      continue;
    end if;
    if (select count(*) from public.group_members
         where group_id = p_group_id and status in ('member', 'invited')) >= 50 then
      raise exception 'A group holds up to 50 people.' using errcode = '54000';
    end if;
    insert into public.group_members (group_id, user_id, status, invited_by, invited_at)
    values (p_group_id, v_user, 'invited', v_uid, now())
    on conflict (group_id, user_id) do update
      set status = 'invited', invited_by = v_uid, invited_at = now(), joined_at = null
    returning id into v_row;
    -- A declined invite's old row says nothing any more.
    delete from public.notifications
     where subject_type = 'group_member' and subject_id = v_row;
    insert into public.notifications (recipient_id, type, subject_type, subject_id)
    values (v_user, 'group_invite_received', 'group_member', v_row);
    v_count := v_count + 1;
  end loop;
  return v_count;
end;
$$;

revoke execute on function public.invite_to_group(uuid, uuid[]) from public, anon;
grant execute on function public.invite_to_group(uuid, uuid[]) to authenticated;

create function public.respond_to_group_invite(p_group_id uuid, p_accept boolean)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
begin
  if not exists (select 1 from public.group_members
                  where group_id = p_group_id and user_id = v_uid and status = 'invited') then
    raise exception 'This invitation is no longer open.' using errcode = 'P0002';
  end if;
  if p_accept then
    if public.group_has_block_with(p_group_id, v_uid) then
      raise exception 'You can''t join this group.' using errcode = '42501';
    end if;
    update public.group_members
       set status = 'member', joined_at = now()
     where group_id = p_group_id and user_id = v_uid;
  else
    update public.group_members
       set status = 'declined'
     where group_id = p_group_id and user_id = v_uid;
  end if;
  update public.notifications
     set is_read = true
   where recipient_id = v_uid
     and type = 'group_invite_received'
     and subject_id in (select id from public.group_members
                         where group_id = p_group_id and user_id = v_uid);
end;
$$;

revoke execute on function public.respond_to_group_invite(uuid, boolean) from public, anon;
grant execute on function public.respond_to_group_invite(uuid, boolean) to authenticated;

-- Lists a departing member started pass to the group's creator.
create function public.group_keep_lists(p_group_id uuid, p_user uuid)
returns void
language sql
security definer
set search_path = public
as $$
  update public.member_lists l
     set owner_id = gm.user_id
    from public.group_members gm
   where l.group_id = p_group_id
     and l.owner_id = p_user
     and gm.group_id = p_group_id
     and gm.role = 'owner';
$$;

revoke execute on function public.group_keep_lists(uuid, uuid) from public, anon, authenticated;

-- Leave a group (or withdraw from an open invite).
create function public.leave_group(p_group_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
begin
  delete from public.group_members
   where group_id = p_group_id and user_id = v_uid;
  if not found then
    raise exception 'You are not in this group.' using errcode = 'P0002';
  end if;
  perform public.group_keep_lists(p_group_id, v_uid);
end;
$$;

revoke execute on function public.leave_group(uuid) from public, anon;
grant execute on function public.leave_group(uuid) to authenticated;

-- The creator removes a member, or withdraws an open invite.
create function public.remove_group_member(p_group_id uuid, p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not exists (select 1 from public.group_members
                  where group_id = p_group_id and user_id = auth.uid() and role = 'owner') then
    raise exception 'Only the group''s creator can remove members.' using errcode = '42501';
  end if;
  if p_user_id = auth.uid() then
    raise exception 'Leave the group instead.' using errcode = '22023';
  end if;
  delete from public.group_members
   where group_id = p_group_id and user_id = p_user_id;
  perform public.group_keep_lists(p_group_id, p_user_id);
end;
$$;

revoke execute on function public.remove_group_member(uuid, uuid) from public, anon;
grant execute on function public.remove_group_member(uuid, uuid) to authenticated;

create function public.set_group_muted(p_group_id uuid, p_muted boolean)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.group_members
     set muted = coalesce(p_muted, false)
   where group_id = p_group_id and user_id = auth.uid() and status = 'member';
  if not found then
    raise exception 'You are not in this group.' using errcode = 'P0002';
  end if;
end;
$$;

revoke execute on function public.set_group_muted(uuid, boolean) from public, anon;
grant execute on function public.set_group_muted(uuid, boolean) to authenticated;

-- ============================================================
-- 7. Sharing
-- ============================================================

-- p_kind: 'restaurant', 'hotel', 'event', 'visit' (a visit or a stay),
-- 'visit_wine' or 'cellar_wine'. A visit or wine must be the caller's
-- own. For a visit, p_photo_ids are the visit's own photos to include
-- (at most 6) and p_include_visit_note whether its note goes along.
create function public.share_to_group(
  p_group_id uuid,
  p_kind text,
  p_subject_id uuid,
  p_note text default null,
  p_photo_ids uuid[] default null,
  p_include_visit_note boolean default true
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_id uuid;
  v_snapshot jsonb;
  v_paths text[] := '{}';
  v_visit public.visits;
  v_note text := nullif(btrim(p_note), '');
begin
  if v_uid is null then
    raise exception 'Not authenticated' using errcode = '42501';
  end if;
  if not public.is_group_member(p_group_id) then
    raise exception 'This group is no longer available.' using errcode = 'P0002';
  end if;

  if p_kind = 'restaurant' then
    if not exists (select 1 from public.restaurants where id = p_subject_id) then
      raise exception 'That restaurant could not be found.' using errcode = 'P0002';
    end if;
    insert into public.group_posts (group_id, author_id, kind, restaurant_id, note)
    values (p_group_id, v_uid, 'restaurant', p_subject_id, v_note)
    returning id into v_id;

  elsif p_kind = 'hotel' then
    if not exists (select 1 from public.hotels where id = p_subject_id) then
      raise exception 'That hotel could not be found.' using errcode = 'P0002';
    end if;
    insert into public.group_posts (group_id, author_id, kind, hotel_id, note)
    values (p_group_id, v_uid, 'hotel', p_subject_id, v_note)
    returning id into v_id;

  elsif p_kind = 'event' then
    if not exists (select 1 from public.events
                    where id = p_subject_id and moderation_status = 'published') then
      raise exception 'That event could not be found.' using errcode = 'P0002';
    end if;
    insert into public.group_posts (group_id, author_id, kind, event_id, note)
    values (p_group_id, v_uid, 'event', p_subject_id, v_note)
    returning id into v_id;

  elsif p_kind = 'visit' then
    select * into v_visit from public.visits
     where id = p_subject_id and user_id = v_uid;
    if v_visit.id is null then
      raise exception 'You can share only your own visits.' using errcode = '42501';
    end if;
    select coalesce(array_agg(p.storage_path order by p.taken_at nulls last, p.id), '{}')
      into v_paths
      from (select * from public.photos
             where visit_id = v_visit.id and user_id = v_uid
               and id = any (coalesce(p_photo_ids, '{}'))
             limit 6) p;
    v_snapshot := jsonb_build_object(
      'entity_type', v_visit.entity_type,
      'entity_id', v_visit.entity_id,
      'venue_name', case v_visit.entity_type
        when 'restaurant' then (select name from public.restaurants where id = v_visit.entity_id)
        else (select name from public.hotels where id = v_visit.entity_id) end,
      'visited_on', v_visit.visited_on,
      'rating', v_visit.rating,
      'visit_note', case when coalesce(p_include_visit_note, true)
                         then nullif(btrim(v_visit.notes), '') end
    );
    insert into public.group_posts (group_id, author_id, kind, visit_id, note, snapshot, photo_paths)
    values (p_group_id, v_uid, 'visit', v_visit.id, v_note, v_snapshot, v_paths)
    returning id into v_id;

  elsif p_kind = 'visit_wine' then
    select jsonb_build_object(
             'source', 'visit',
             'producer', w.producer, 'wine_name', w.wine_name,
             'vintage', w.vintage, 'non_vintage', w.non_vintage,
             'bottle_size', w.bottle_size, 'verdict', w.verdict,
             'tasting_note', w.tasting_note,
             'vineyard_id', w.vineyard_id,
             'vineyard_name', (select name from public.vineyards where id = w.vineyard_id),
             'entity_type', v.entity_type, 'entity_id', v.entity_id,
             'venue_name', case v.entity_type
               when 'restaurant' then (select name from public.restaurants where id = v.entity_id)
               else (select name from public.hotels where id = v.entity_id) end,
             'drunk_on', v.visited_on)
      into v_snapshot
      from public.visit_wines w
      join public.visits v on v.id = w.visit_id
     where w.id = p_subject_id and w.user_id = v_uid;
    if v_snapshot is null then
      raise exception 'You can share only your own wines.' using errcode = '42501';
    end if;
    insert into public.group_posts (group_id, author_id, kind, visit_wine_id, note, snapshot)
    values (p_group_id, v_uid, 'wine', p_subject_id, v_note, v_snapshot)
    returning id into v_id;

  elsif p_kind = 'cellar_wine' then
    select jsonb_build_object(
             'source', 'cellar',
             'producer', w.producer, 'wine_name', w.wine_name,
             'vintage', w.vintage, 'non_vintage', w.non_vintage,
             'bottle_size', w.bottle_size, 'verdict', w.verdict,
             'tasting_note', w.tasting_note,
             'vineyard_id', w.vineyard_id,
             'vineyard_name', (select name from public.vineyards where id = w.vineyard_id),
             'setting', w.setting, 'place', w.place, 'drunk_on', w.drunk_on)
      into v_snapshot
      from public.cellar_wines w
     where w.id = p_subject_id and w.user_id = v_uid;
    if v_snapshot is null then
      raise exception 'You can share only your own wines.' using errcode = '42501';
    end if;
    insert into public.group_posts (group_id, author_id, kind, cellar_wine_id, note, snapshot)
    values (p_group_id, v_uid, 'wine', p_subject_id, v_note, v_snapshot)
    returning id into v_id;

  else
    raise exception 'Unknown item' using errcode = '22023';
  end if;

  update public.groups set updated_at = now() where id = p_group_id;
  perform public.group_notify_members(p_group_id, v_uid, 'group_post_added', 'group_post', v_id);
  return v_id;
end;
$$;

revoke execute on function public.share_to_group(uuid, text, uuid, text, uuid[], boolean) from public, anon;
grant execute on function public.share_to_group(uuid, text, uuid, text, uuid[], boolean) to authenticated;

-- The poster, or the group's creator, takes a post down.
create function public.delete_group_post(p_post_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  delete from public.group_posts gp
   where gp.id = p_post_id
     and public.is_group_member(gp.group_id)
     and (gp.author_id = auth.uid()
          or exists (select 1 from public.group_members gm
                      where gm.group_id = gp.group_id and gm.user_id = auth.uid()
                        and gm.role = 'owner'));
  if not found then
    raise exception 'That post could not be found.' using errcode = 'P0002';
  end if;
end;
$$;

revoke execute on function public.delete_group_post(uuid) from public, anon;
grant execute on function public.delete_group_post(uuid) to authenticated;

-- ============================================================
-- 8. Reading
-- ============================================================

-- The caller's groups and open invites: invites first, then the group
-- with the newest activity.
create function public.get_my_groups()
returns table (
  id uuid,
  name text,
  description text,
  status text,
  is_owner boolean,
  muted boolean,
  member_count integer,
  updated_at timestamptz,
  invited_by uuid,
  invited_by_name text
)
language sql
stable
security definer
set search_path = public
as $$
  select g.id, g.name, g.description, me.status, me.role = 'owner', me.muted,
         (select count(*)::int from public.group_members m
           where m.group_id = g.id and m.status = 'member'),
         greatest(g.updated_at,
                  coalesce((select max(gp.created_at) from public.group_posts gp
                             where gp.group_id = g.id), g.updated_at)),
         case when me.status = 'invited' then me.invited_by end,
         case when me.status = 'invited' then public.group_member_name(me.invited_by) end
    from public.group_members me
    join public.groups g on g.id = me.group_id
   where me.user_id = auth.uid()
     and me.status in ('member', 'invited')
   order by me.status = 'invited' desc, 8 desc;
$$;

revoke execute on function public.get_my_groups() from public, anon;
grant execute on function public.get_my_groups() to authenticated;

-- One group for a member or an invitee: its name, the caller's place in
-- it and its people. Members see open invites too; an invitee sees only
-- members. Nobody blocked with the caller is listed. Null when the
-- caller has no place in it.
create function public.get_group(p_group_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_me public.group_members;
  v_group public.groups;
begin
  select * into v_me from public.group_members
   where group_id = p_group_id and user_id = v_uid and status in ('member', 'invited');
  if v_me.id is null then
    return null;
  end if;
  select * into v_group from public.groups where id = p_group_id;
  return jsonb_build_object(
    'id', v_group.id,
    'name', v_group.name,
    'description', v_group.description,
    'status', v_me.status,
    'is_owner', v_me.role = 'owner',
    'muted', v_me.muted,
    'invited_by_name', case when v_me.status = 'invited'
                            then public.group_member_name(v_me.invited_by) end,
    'members', (
      select coalesce(jsonb_agg(jsonb_build_object(
               'user_id', gm.user_id,
               'name', public.group_member_name(gm.user_id),
               'username', p.username,
               'status', gm.status,
               'is_owner', gm.role = 'owner',
               'joined_at', gm.joined_at)
             order by gm.role = 'owner' desc, gm.status = 'member' desc,
                      gm.joined_at nulls last, gm.invited_at), '[]'::jsonb)
        from public.group_members gm
        join public.profiles p on p.id = gm.user_id
       where gm.group_id = p_group_id
         and (gm.status = 'member' or (gm.status = 'invited' and v_me.status = 'member'))
         and (gm.user_id = v_uid or not public.member_list_blocked(gm.user_id, v_uid))
    )
  );
end;
$$;

revoke execute on function public.get_group(uuid) from public, anon;
grant execute on function public.get_group(uuid) to authenticated;

-- What a post's card needs about the thing shared, read live for a venue
-- or an event, from the snapshot for a visit or a wine.
create function public.group_post_subject(p public.group_posts)
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select case p.kind
    when 'restaurant' then (
      select jsonb_build_object(
               'entity_type', 'restaurant', 'entity_id', r.id, 'name', r.name,
               'city', c.name, 'country_code', c.country_code,
               'michelin_stars', r.michelin_stars,
               'card_photo_url', r.card_photo_url, 'card_focus_x', r.card_focus_x,
               'card_focus_y', r.card_focus_y, 'card_zoom', r.card_zoom)
        from public.restaurants_full r
        left join public.cities c on c.id = r.city_id
       where r.id = p.restaurant_id)
    when 'hotel' then (
      select jsonb_build_object(
               'entity_type', 'hotel', 'entity_id', h.id, 'name', h.name,
               'city', c.name, 'country_code', c.country_code,
               'michelin_keys', h.michelin_keys,
               'card_photo_url', h.card_photo_url, 'card_focus_x', h.card_focus_x,
               'card_focus_y', h.card_focus_y, 'card_zoom', h.card_zoom)
        from public.hotels_full h
        left join public.cities c on c.id = h.city_id
       where h.id = p.hotel_id)
    when 'event' then (
      select jsonb_build_object(
               'event_id', e.id, 'name', e.name, 'city', e.city,
               'country_code', e.country_code, 'start_date', e.start_date,
               'end_date', e.end_date, 'venue_name', e.venue_name,
               'image_url', e.image_url, 'cancelled', e.cancelled_at is not null)
        from public.events e
       where e.id = p.event_id and e.moderation_status = 'published')
    when 'visit' then p.snapshot || jsonb_build_object(
      -- Whether the caller may open the visit itself: their own, or a
      -- friend's visit shared with friends. Anyone else sees the post.
      'can_open_visit', exists (
        select 1 from public.visits v
         where v.id = p.visit_id
           and (v.user_id = auth.uid()
                or (v.visibility = 'friends' and public.is_friend(v.user_id)))))
    else p.snapshot
  end;
$$;

revoke execute on function public.group_post_subject(public.group_posts) from public, anon, authenticated;

-- A group's feed, newest first, a page at a time: [p_before] is the
-- created_at of the last post already shown.
create function public.get_group_feed(
  p_group_id uuid,
  p_before timestamptz default null,
  p_limit integer default 30
)
returns table (
  id uuid,
  author_id uuid,
  author_name text,
  kind text,
  subject_id uuid,
  note text,
  created_at timestamptz,
  subject jsonb,
  photo_paths text[],
  can_delete boolean
)
language sql
stable
security definer
set search_path = public
as $$
  select gp.id, gp.author_id, public.group_member_name(gp.author_id), gp.kind,
         coalesce(gp.restaurant_id, gp.hotel_id, gp.event_id, gp.visit_id,
                  gp.visit_wine_id, gp.cellar_wine_id),
         gp.note, gp.created_at,
         public.group_post_subject(gp),
         gp.photo_paths,
         gp.author_id = auth.uid()
           or exists (select 1 from public.group_members gm
                       where gm.group_id = gp.group_id and gm.user_id = auth.uid()
                         and gm.role = 'owner')
    from public.group_posts gp
   where gp.group_id = p_group_id
     and public.group_post_visible(gp.group_id, gp.author_id)
     and (p_before is null or gp.created_at < p_before)
   order by gp.created_at desc, gp.id desc
   limit least(greatest(coalesce(p_limit, 30), 1), 100);
$$;

revoke execute on function public.get_group_feed(uuid, timestamptz, integer) from public, anon;
grant execute on function public.get_group_feed(uuid, timestamptz, integer) to authenticated;

-- One post, for a notification.
create function public.get_group_post(p_post_id uuid)
returns table (
  id uuid,
  group_id uuid,
  author_id uuid,
  author_name text,
  kind text,
  subject_id uuid,
  note text,
  created_at timestamptz,
  subject jsonb,
  photo_paths text[],
  can_delete boolean
)
language sql
stable
security definer
set search_path = public
as $$
  select gp.id, gp.group_id, gp.author_id, public.group_member_name(gp.author_id), gp.kind,
         coalesce(gp.restaurant_id, gp.hotel_id, gp.event_id, gp.visit_id,
                  gp.visit_wine_id, gp.cellar_wine_id),
         gp.note, gp.created_at,
         public.group_post_subject(gp),
         gp.photo_paths,
         gp.author_id = auth.uid()
           or exists (select 1 from public.group_members gm
                       where gm.group_id = gp.group_id and gm.user_id = auth.uid()
                         and gm.role = 'owner')
    from public.group_posts gp
   where gp.id = p_post_id
     and public.group_post_visible(gp.group_id, gp.author_id);
$$;

revoke execute on function public.get_group_post(uuid) from public, anon;
grant execute on function public.get_group_post(uuid) to authenticated;

-- ============================================================
-- 9. Shared photos: members read the paths a post in their group holds
-- ============================================================

create policy visit_photos_read_group on storage.objects
  for select to authenticated
  using (
    bucket_id = 'visit-photos'
    and exists (
      select 1 from public.group_posts gp
       where gp.photo_paths @> array[name]
         and public.group_post_visible(gp.group_id, gp.author_id)
    )
  );

-- ============================================================
-- 10. Chapeau on a group post
-- ============================================================

alter table public.chapeaus
  drop constraint chapeaus_subject_type_check,
  add constraint chapeaus_subject_type_check
    check (subject_type in ('visit', 'event_stamp', 'group_post'));

-- 20261101860000's function plus group posts: the poster, when the
-- caller is a member of the post's group and not blocked with the poster.
create or replace function public.chapeau_subject_owner(p_subject_type text, p_subject_id uuid)
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select owner from (
    select s.owner from (
      select v.user_id as owner, v.visibility
        from public.visits v
       where p_subject_type = 'visit' and v.id = p_subject_id
      union all
      select e.user_id, e.visibility
        from public.event_confirmed_attendance e
       where p_subject_type = 'event_stamp' and e.id = p_subject_id
    ) s
    where auth.uid() is not null
      and (s.owner = auth.uid()
           or (s.visibility = 'friends' and public.is_friend(s.owner)))
    union all
    select gp.author_id
      from public.group_posts gp
     where p_subject_type = 'group_post' and gp.id = p_subject_id
       and auth.uid() is not null
       and public.group_post_visible(gp.group_id, gp.author_id)
  ) o
  limit 1;
$$;

create or replace function public.give_chapeau(p_subject_type text, p_subject_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_owner uuid;
  v_type text := case when p_subject_type = 'group_post'
                      then 'group_post_chapeau' else 'chapeau_received' end;
begin
  if v_uid is null then
    raise exception 'Not authenticated' using errcode = '42501';
  end if;
  if p_subject_type not in ('visit', 'event_stamp', 'group_post') then
    raise exception 'Unknown item' using errcode = '22023';
  end if;
  v_owner := public.chapeau_subject_owner(p_subject_type, p_subject_id);
  if v_owner is null then
    raise exception 'This is no longer available.' using errcode = 'P0002';
  end if;
  if v_owner = v_uid then
    raise exception 'Chapeau is for your friends.' using errcode = '22023';
  end if;

  insert into public.chapeaus (user_id, subject_type, subject_id)
  values (v_uid, p_subject_type, p_subject_id)
  on conflict (user_id, subject_type, subject_id) do nothing;
  if not found then
    return;
  end if;

  -- A poster who muted the group hears nothing about it.
  if p_subject_type = 'group_post' and exists (
    select 1 from public.group_posts gp
      join public.group_members gm on gm.group_id = gp.group_id and gm.user_id = gp.author_id
     where gp.id = p_subject_id and gm.muted
  ) then
    return;
  end if;

  -- One unread row per item: a new Chapeau moves it to the top.
  update public.notifications
     set created_at = now()
   where recipient_id = v_owner
     and type = v_type
     and subject_type = p_subject_type
     and subject_id = p_subject_id
     and is_read = false;
  if not found then
    insert into public.notifications (recipient_id, type, subject_type, subject_id)
    values (v_owner, v_type, p_subject_type, p_subject_id);
  end if;
end;
$$;

create or replace function public.take_back_chapeau(p_subject_type text, p_subject_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  delete from public.chapeaus
   where user_id = auth.uid()
     and subject_type = p_subject_type
     and subject_id = p_subject_id;
  -- The last one taken back: the owner's row goes too, so the badge
  -- never counts a notification that says nothing.
  if not exists (
    select 1 from public.chapeaus c
     where c.subject_type = p_subject_type and c.subject_id = p_subject_id
  ) then
    delete from public.notifications
     where type in ('chapeau_received', 'group_post_chapeau')
       and subject_type = p_subject_type
       and subject_id = p_subject_id;
  end if;
end;
$$;

-- Same shape as 20261101860000. On a group post, a Chapeau from someone
-- blocked with the caller is neither counted nor named.
create or replace function public.get_chapeaus(p_subject_type text, p_subject_ids uuid[])
returns table (
  subject_id uuid,
  chapeau_count integer,
  given_by_me boolean,
  recent_names text[]
)
language sql
stable
security definer
set search_path = public
as $$
  select s.id,
         count(c.id)::integer,
         coalesce(bool_or(c.user_id = auth.uid()), false),
         coalesce(
           (array_agg(coalesce(nullif(trim(p.display_name), ''), '@' || p.username)
                      order by c.created_at desc)
              filter (where c.id is not null))[1:3],
           '{}')
    from unnest(coalesce(p_subject_ids, '{}')) as s(id)
    left join public.chapeaus c
      on c.subject_type = p_subject_type and c.subject_id = s.id
     and (p_subject_type <> 'group_post'
          or c.user_id = auth.uid()
          or not public.member_list_blocked(c.user_id, auth.uid()))
    left join public.profiles p on p.id = c.user_id
   where public.chapeau_subject_owner(p_subject_type, s.id) is not null
   group by s.id;
$$;

-- create or replace keeps the earlier grants; restated so this file says
-- what it leaves behind.
revoke execute on function public.chapeau_subject_owner(text, uuid) from public, anon, authenticated;
revoke execute on function public.give_chapeau(text, uuid) from public, anon;
grant execute on function public.give_chapeau(text, uuid) to authenticated;
revoke execute on function public.take_back_chapeau(text, uuid) from public, anon;
grant execute on function public.take_back_chapeau(text, uuid) to authenticated;
revoke execute on function public.get_chapeaus(text, uuid[]) from public, anon;
grant execute on function public.get_chapeaus(text, uuid[]) to authenticated;

-- ============================================================
-- 11. Shared lists: member_lists with a group
-- ============================================================

-- 20261102100000's trigger plus added_by, always the caller.
create or replace function public.member_list_items_before_insert()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.entity_type = 'restaurant'
     and not exists (select 1 from public.restaurants where id = new.entity_id) then
    raise exception 'That restaurant could not be found' using errcode = '23503';
  end if;
  if new.entity_type = 'hotel'
     and not exists (select 1 from public.hotels where id = new.entity_id) then
    raise exception 'That hotel could not be found' using errcode = '23503';
  end if;
  if (select count(*) from public.member_list_items where list_id = new.list_id) >= 200 then
    raise exception 'A list holds up to 200 places.' using errcode = '54000';
  end if;
  if new.position is null or new.position = 0 then
    new.position := coalesce(
      (select max(position) from public.member_list_items where list_id = new.list_id), 0
    ) + 1;
  end if;
  new.note := nullif(btrim(new.note), '');
  new.added_at := now();
  new.added_by := auth.uid();
  return new;
end;
$$;

revoke execute on function public.member_list_items_before_insert() from public, anon, authenticated;

-- A group list is the group's: personal-list access (owner, friend, link,
-- follower) never applies to it, so get_member_list, following, copying
-- and every overview pass it by.
create or replace function public.member_list_access(
  p_list public.member_lists,
  p_viewer uuid,
  p_token text default null
)
returns text
language sql
stable
security definer
set search_path = public
as $$
  select case
    when p_list.id is null then null
    when p_list.group_id is not null then null
    when p_viewer is not null and p_list.owner_id = p_viewer then 'owner'
    when p_viewer is not null
         and public.member_list_blocked(p_list.owner_id, p_viewer) then null
    when p_viewer is not null
         and p_list.visibility in ('friends', 'link')
         and public.member_list_are_friends(p_list.owner_id, p_viewer) then 'friend'
    when p_list.visibility = 'link'
         and p_token is not null and p_token = p_list.share_token then 'link'
    when p_viewer is not null
         and p_list.visibility = 'link'
         and exists (
           select 1 from public.member_list_follows f
           where f.list_id = p_list.id and f.user_id = p_viewer
             and f.via_token = p_list.share_token
         ) then 'follower'
    else null
  end;
$$;

revoke execute on function public.member_list_access(public.member_lists, uuid, text) from public, anon, authenticated;

-- Policies: a group list is seen by the group's members (not across a
-- block with whoever started it).
create or replace function public.can_view_member_list(p_list_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select case
           when l.group_id is not null
             then public.group_post_visible(l.group_id, l.owner_id)
           else public.member_list_access(l, auth.uid()) is not null
         end
    from public.member_lists l
   where l.id = p_list_id;
$$;

revoke execute on function public.can_view_member_list(uuid) from public, anon;
grant execute on function public.can_view_member_list(uuid) to authenticated;

-- The owner policies of 20261102100000 now cover personal lists only: a
-- member who left a group never writes to its lists. Group lists get
-- their own policies.
drop policy member_lists_select on public.member_lists;
create policy member_lists_select on public.member_lists
  for select to authenticated
  using ((owner_id = auth.uid() and group_id is null) or public.can_view_member_list(id));

drop policy member_lists_update on public.member_lists;
create policy member_lists_update on public.member_lists
  for update to authenticated
  using (owner_id = auth.uid() and group_id is null)
  with check (owner_id = auth.uid() and group_id is null);

drop policy member_lists_delete on public.member_lists;
create policy member_lists_delete on public.member_lists
  for delete to authenticated
  using (owner_id = auth.uid() and group_id is null);

-- A group list is renamed or deleted by whoever started it, or by the
-- group's creator, while they are members.
create function public.can_manage_group_list(p_list_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.member_lists l
     where l.id = p_list_id
       and l.group_id is not null
       and public.is_group_member(l.group_id)
       and (l.owner_id = auth.uid()
            or exists (select 1 from public.group_members gm
                        where gm.group_id = l.group_id and gm.user_id = auth.uid()
                          and gm.role = 'owner'))
  );
$$;

revoke execute on function public.can_manage_group_list(uuid) from public, anon;
grant execute on function public.can_manage_group_list(uuid) to authenticated;

create policy member_lists_group_update on public.member_lists
  for update to authenticated
  using (group_id is not null and public.can_manage_group_list(id))
  with check (group_id is not null and public.can_manage_group_list(id));

create policy member_lists_group_delete on public.member_lists
  for delete to authenticated
  using (group_id is not null and public.can_manage_group_list(id));

drop policy member_list_items_insert on public.member_list_items;
create policy member_list_items_insert on public.member_list_items
  for insert to authenticated
  with check (exists (
    select 1 from public.member_lists l
    where l.id = list_id and l.owner_id = auth.uid() and l.group_id is null
  ));

drop policy member_list_items_update on public.member_list_items;
create policy member_list_items_update on public.member_list_items
  for update to authenticated
  using (exists (
    select 1 from public.member_lists l
    where l.id = list_id and l.owner_id = auth.uid() and l.group_id is null
  ))
  with check (exists (
    select 1 from public.member_lists l
    where l.id = list_id and l.owner_id = auth.uid() and l.group_id is null
  ));

drop policy member_list_items_delete on public.member_list_items;
create policy member_list_items_delete on public.member_list_items
  for delete to authenticated
  using (exists (
    select 1 from public.member_lists l
    where l.id = list_id and l.owner_id = auth.uid() and l.group_id is null
  ));

-- Whether the caller is a member of the group a list belongs to.
create function public.is_group_list_member(p_list_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.member_lists l
     where l.id = p_list_id
       and l.group_id is not null
       and public.is_group_member(l.group_id)
  );
$$;

revoke execute on function public.is_group_list_member(uuid) from public, anon;
grant execute on function public.is_group_list_member(uuid) to authenticated;

-- Every member adds and removes places; a note is changed by whoever
-- added the place.
create policy member_list_items_group_insert on public.member_list_items
  for insert to authenticated
  with check (public.is_group_list_member(list_id));

create policy member_list_items_group_delete on public.member_list_items
  for delete to authenticated
  using (public.is_group_list_member(list_id));

create policy member_list_items_group_update on public.member_list_items
  for update to authenticated
  using (added_by = auth.uid() and public.is_group_list_member(list_id))
  with check (added_by = auth.uid() and public.is_group_list_member(list_id));

-- Owner actions of 20261102100000 on personal lists only.
create or replace function public.reset_member_list_link(p_list_id uuid)
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  v_token text;
begin
  update public.member_lists
     set share_token = public.member_list_new_token()
   where id = p_list_id and owner_id = auth.uid() and group_id is null
  returning share_token into v_token;
  if v_token is null then
    raise exception 'That list could not be found' using errcode = 'P0002';
  end if;
  return v_token;
end;
$$;

revoke execute on function public.reset_member_list_link(uuid) from public, anon;
grant execute on function public.reset_member_list_link(uuid) to authenticated;

create or replace function public.reorder_member_list_items(p_list_id uuid, p_item_ids uuid[])
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not exists (
    select 1 from public.member_lists
     where id = p_list_id and owner_id = auth.uid() and group_id is null
  ) then
    raise exception 'That list could not be found' using errcode = 'P0002';
  end if;
  update public.member_list_items i
     set position = o.ord
    from unnest(p_item_ids) with ordinality as o(item_id, ord)
   where i.id = o.item_id and i.list_id = p_list_id;
  update public.member_list_items i
     set position = coalesce(array_length(p_item_ids, 1), 0) + r.rn
    from (
      select id, row_number() over (order by position, added_at) as rn
        from public.member_list_items
       where list_id = p_list_id and not (id = any (coalesce(p_item_ids, '{}')))
    ) r
   where i.id = r.id;
end;
$$;

revoke execute on function public.reorder_member_list_items(uuid, uuid[]) from public, anon;
grant execute on function public.reorder_member_list_items(uuid, uuid[]) to authenticated;

-- The caller's own lists, group lists left out (they live in the group).
create or replace function public.get_my_member_lists()
returns table (
  id uuid,
  title text,
  description text,
  visibility text,
  share_token text,
  item_count integer,
  follower_count integer,
  updated_at timestamptz,
  cover jsonb
)
language sql
stable
security definer
set search_path = public
as $$
  select l.id, l.title, l.description, l.visibility, l.share_token,
         (select count(*)::int from public.member_list_items i where i.list_id = l.id),
         (select count(*)::int from public.member_list_follows f where f.list_id = l.id),
         l.updated_at,
         public.member_list_cover(l.id)
    from public.member_lists l
   where l.owner_id = auth.uid()
     and l.group_id is null
   order by l.updated_at desc;
$$;

revoke execute on function public.get_my_member_lists() from public, anon;
grant execute on function public.get_my_member_lists() to authenticated;

-- A member starts a list in the group.
create function public.create_group_list(p_group_id uuid, p_title text, p_description text default null)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_id uuid;
begin
  if v_uid is null then
    raise exception 'Not authenticated' using errcode = '42501';
  end if;
  if not public.is_group_member(p_group_id) then
    raise exception 'This group is no longer available.' using errcode = 'P0002';
  end if;
  if (select count(*) from public.member_lists where group_id = p_group_id) >= 50 then
    raise exception 'A group holds up to 50 lists.' using errcode = '54000';
  end if;
  insert into public.member_lists (owner_id, title, description, visibility, group_id)
  values (v_uid, p_title, nullif(btrim(p_description), ''), 'private', p_group_id)
  returning id into v_id;
  update public.groups set updated_at = now() where id = p_group_id;
  perform public.group_notify_members(p_group_id, v_uid, 'group_list_added', 'member_list', v_id);
  return v_id;
end;
$$;

revoke execute on function public.create_group_list(uuid, text, text) from public, anon;
grant execute on function public.create_group_list(uuid, text, text) to authenticated;

-- A group's lists, newest change first.
create function public.get_group_lists(p_group_id uuid)
returns table (
  id uuid,
  title text,
  description text,
  item_count integer,
  updated_at timestamptz,
  owner_name text,
  cover jsonb
)
language sql
stable
security definer
set search_path = public
as $$
  select l.id, l.title, l.description,
         (select count(*)::int from public.member_list_items i
           where i.list_id = l.id
             and (i.added_by is null or i.added_by = auth.uid()
                  or not public.member_list_blocked(i.added_by, auth.uid()))),
         l.updated_at,
         public.group_member_name(l.owner_id),
         public.member_list_cover(l.id)
    from public.member_lists l
   where l.group_id = p_group_id
     and public.group_post_visible(l.group_id, l.owner_id)
   order by l.updated_at desc;
$$;

revoke execute on function public.get_group_lists(uuid) from public, anon;
grant execute on function public.get_group_lists(uuid) to authenticated;

-- One group list with its entries and who added each. Entries added by
-- someone blocked with the caller are left out. Null when the caller is
-- not a member.
create function public.get_group_list(p_list_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_list public.member_lists;
begin
  select * into v_list from public.member_lists where id = p_list_id and group_id is not null;
  if v_list.id is null or not public.group_post_visible(v_list.group_id, v_list.owner_id) then
    return null;
  end if;
  return jsonb_build_object(
    'id', v_list.id,
    'group_id', v_list.group_id,
    'title', v_list.title,
    'description', v_list.description,
    'updated_at', v_list.updated_at,
    'owner_name', public.group_member_name(v_list.owner_id),
    'can_manage', public.can_manage_group_list(v_list.id),
    'items', (
      select coalesce(jsonb_agg(
               e.value || jsonb_build_object(
                 'added_by', i.added_by,
                 'added_by_name', case
                   when exists (select 1 from public.group_members gm
                                 where gm.group_id = v_list.group_id
                                   and gm.user_id = i.added_by and gm.status = 'member')
                     then public.group_member_name(i.added_by)
                 end,
                 'can_edit_note', i.added_by = v_uid)
               order by (e.value ->> 'position')::int, e.value ->> 'added_at'), '[]'::jsonb)
        from jsonb_array_elements(public.member_list_entries(v_list.id)) e
        join public.member_list_items i on i.id = (e.value ->> 'id')::uuid
       where i.added_by is null or i.added_by = v_uid
          or not public.member_list_blocked(i.added_by, v_uid)
    )
  );
end;
$$;

revoke execute on function public.get_group_list(uuid) from public, anon;
grant execute on function public.get_group_list(uuid) to authenticated;

-- Deleting an account: the group lists that member started stay with
-- their groups, passed to the group's creator, else the member there
-- longest. Runs before the cascade that would delete them with the
-- profile; a group with nobody else in it goes anyway.
create function public.profiles_keep_group_lists()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.member_lists l
     set owner_id = (
       select gm.user_id
         from public.group_members gm
        where gm.group_id = l.group_id
          and gm.status = 'member'
          and gm.user_id <> old.id
        order by gm.role = 'owner' desc, gm.joined_at nulls last, gm.invited_at, gm.id
        limit 1)
   where l.owner_id = old.id
     and l.group_id is not null
     and exists (select 1 from public.group_members gm
                  where gm.group_id = l.group_id
                    and gm.status = 'member'
                    and gm.user_id <> old.id);
  return old;
end;
$$;

revoke execute on function public.profiles_keep_group_lists() from public, anon, authenticated;

create trigger profiles_keep_group_lists
  before delete on public.profiles
  for each row execute function public.profiles_keep_group_lists();

-- A list deleted from a group takes its notifications with it.
create function public.member_lists_after_delete()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if old.group_id is not null then
    delete from public.notifications
     where subject_type = 'member_list' and subject_id = old.id;
  end if;
  return null;
end;
$$;

revoke execute on function public.member_lists_after_delete() from public, anon, authenticated;

create trigger member_lists_after_delete
  after delete on public.member_lists
  for each row execute function public.member_lists_after_delete();

-- ============================================================
-- 12. Readers: v10; v9 and older without the new types
-- ============================================================

alter function public.get_notifications_v9() rename to get_notifications_v10_base;
revoke execute on function public.get_notifications_v10_base() from public, anon, authenticated;

create function public.get_notifications_v10()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time, booking_timezone text, link_kind text, link_venue_name text, link_visited_on date, link_trip_id uuid, link_trip_title text, link_redemption_status text, link_became_friends boolean, link_visit_id uuid, tag_status text, tag_visit_id uuid, tag_entity_type text, tag_entity_id uuid, tag_venue_name text, tag_visited_on date, tag_copy_visit_id uuid, chapeau_count integer, chapeau_subject_name text, chapeau_entity_type text, group_id uuid, group_name text, group_member_status text, group_post_kind text, group_subject_name text, group_list_title text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select
    n.id, n.type, n.subject_type, n.subject_id, n.is_read, n.created_at,
    coalesce(n.other_user_id, ga.id),
    coalesce(n.other_username, ga.username),
    coalesce(n.other_display_name, ga.display_name),
    coalesce(n.other_avatar_url, ga.avatar_url),
    n.listing_subject_type, n.listing_name, n.listing_city,
    n.invite_venue_type, n.invite_venue_id, n.invite_venue_name, n.invite_venue_city,
    n.invite_note, n.invite_status, n.invite_expires_at,
    n.claim_venue_type, n.claim_venue_id, n.claim_venue_name, n.claim_venue_city,
    n.claim_review_note,
    n.submission_venue_type, n.submission_venue_id, n.submission_venue_name,
    n.submission_venue_city, n.submission_review_note,
    n.friendship_status,
    n.event_name, n.event_start_date, n.event_review_note, n.event_venue_type,
    n.event_venue_id, n.event_venue_name,
    n.trip_id, n.trip_title, n.trip_start_date, n.trip_end_date, n.trip_member_status,
    n.booking_restaurant_id, n.booking_restaurant_name, n.booking_planned_month,
    n.booking_opens_on, n.booking_opens_time, n.booking_timezone,
    n.link_kind, n.link_venue_name, n.link_visited_on, n.link_trip_id,
    n.link_trip_title, n.link_redemption_status, n.link_became_friends, n.link_visit_id,
    n.tag_status, n.tag_visit_id, n.tag_entity_type, n.tag_entity_id,
    n.tag_venue_name, n.tag_visited_on, n.tag_copy_visit_id,
    case when n.type = 'group_post_chapeau' then gch.cnt else n.chapeau_count end,
    n.chapeau_subject_name,
    n.chapeau_entity_type,
    g.id,
    g.name,
    gm.status,
    gp.kind,
    case gp.kind
      when 'restaurant' then gr.name
      when 'hotel' then gh.name
      when 'event' then ge.name
      when 'visit' then gp.snapshot ->> 'venue_name'
      when 'wine' then coalesce(gp.snapshot ->> 'wine_name', gp.snapshot ->> 'producer')
    end,
    gl.title
  from public.get_notifications_v10_base() n
  left join public.group_members gm
    on n.subject_type = 'group_member' and gm.id = n.subject_id
  left join public.group_posts gp
    on n.subject_type = 'group_post' and gp.id = n.subject_id
  left join public.member_lists gl
    on n.subject_type = 'member_list' and gl.id = n.subject_id
  left join lateral (
    select count(*)::integer as cnt,
           (array_agg(c.user_id order by c.created_at desc))[1] as latest
      from public.chapeaus c
     where c.subject_type = 'group_post' and c.subject_id = n.subject_id
       and not public.member_list_blocked(c.user_id, auth.uid())
  ) gch on n.type = 'group_post_chapeau'
  left join public.groups g on g.id = coalesce(gm.group_id, gp.group_id, gl.group_id)
  left join public.restaurants gr on gr.id = gp.restaurant_id
  left join public.hotels gh on gh.id = gp.hotel_id
  left join public.events ge on ge.id = gp.event_id
  left join public.profiles ga on ga.id = case n.type
      when 'group_invite_received' then gm.invited_by
      when 'group_post_added' then gp.author_id
      when 'group_list_added' then gl.owner_id
      when 'group_post_chapeau' then gch.latest
    end
  -- A post, list or Chapeau the member can no longer reach says nothing;
  -- an invite stays, showing it is no longer open.
  where (n.type not in ('group_post_added', 'group_list_added', 'group_post_chapeau')
         or (g.id is not null and public.is_group_member(g.id)))
    and (n.type <> 'group_post_chapeau' or coalesce(gch.cnt, 0) > 0);
$function$;

revoke execute on function public.get_notifications_v10() from public, anon;
grant execute on function public.get_notifications_v10() to authenticated;

create function public.get_notifications_v9()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time, booking_timezone text, link_kind text, link_venue_name text, link_visited_on date, link_trip_id uuid, link_trip_title text, link_redemption_status text, link_became_friends boolean, link_visit_id uuid, tag_status text, tag_visit_id uuid, tag_entity_type text, tag_entity_id uuid, tag_venue_name text, tag_visited_on date, tag_copy_visit_id uuid, chapeau_count integer, chapeau_subject_name text, chapeau_entity_type text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select *
    from public.get_notifications_v10_base()
   where type not in ('group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

revoke execute on function public.get_notifications_v9() from public, anon;
grant execute on function public.get_notifications_v9() to authenticated;

create or replace function public.get_notifications_v8()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time, booking_timezone text, link_kind text, link_venue_name text, link_visited_on date, link_trip_id uuid, link_trip_title text, link_redemption_status text, link_became_friends boolean, link_visit_id uuid, tag_status text, tag_visit_id uuid, tag_entity_type text, tag_entity_id uuid, tag_venue_name text, tag_visited_on date, tag_copy_visit_id uuid)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select *
    from public.get_notifications_v9_base()
   where type not in ('chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

create or replace function public.get_notifications_v7()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time, booking_timezone text, link_kind text, link_venue_name text, link_visited_on date, link_trip_id uuid, link_trip_title text, link_redemption_status text, link_became_friends boolean, link_visit_id uuid)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select *
    from public.get_notifications_v8_base()
   where type not in ('visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

create or replace function public.get_notifications_v6()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time, booking_timezone text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select *
    from public.get_notifications_v7_base()
   where type not in ('invite_link_accepted', 'invite_link_join_request',
                      'invite_link_join_approved', 'invite_link_join_declined',
                      'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

create or replace function public.get_notifications_v5()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select *
    from public.get_notifications_v6_rows()
   where type not in ('booking_window_opening',
                      'invite_link_accepted', 'invite_link_join_request',
                      'invite_link_join_approved', 'invite_link_join_declined',
                      'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

alter function public.get_unread_notification_count_v9() rename to get_unread_notification_count_v10;

create function public.get_unread_notification_count_v9()
returns integer
language sql
stable
security definer
set search_path = public
as $$
  select count(*)::integer
  from public.notifications
  where recipient_id = auth.uid() and is_read = false
    and type not in ('group_invite_received', 'group_post_added',
                     'group_list_added', 'group_post_chapeau');
$$;

revoke execute on function public.get_unread_notification_count_v9() from public, anon;
grant execute on function public.get_unread_notification_count_v9() to authenticated;

create or replace function public.get_unread_notification_count_v8()
returns integer language sql stable security definer set search_path = public as $$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in ('chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$$;

create or replace function public.get_unread_notification_count_v7()
returns integer language sql stable security definer set search_path = public as $$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in ('visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$$;

create or replace function public.get_unread_notification_count_v6()
returns integer language sql stable security definer set search_path = public as $$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in ('invite_link_accepted', 'invite_link_join_request',
                      'invite_link_join_approved', 'invite_link_join_declined',
                      'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$$;

create or replace function public.get_unread_notification_count_v5()
returns integer language sql stable security definer set search_path = public as $$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in ('booking_window_opening',
                      'invite_link_accepted', 'invite_link_join_request',
                      'invite_link_join_approved', 'invite_link_join_declined',
                      'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$$;

create or replace function public.get_unread_notification_count_v4()
returns integer language sql stable security definer set search_path = public as $$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in ('birthday', 'booking_window_opening',
                      'invite_link_accepted', 'invite_link_join_request',
                      'invite_link_join_approved', 'invite_link_join_declined',
                      'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$$;

create or replace function public.get_unread_notification_count_v3()
returns integer language sql stable security definer set search_path = public as $$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in ('followed_venue_event', 'birthday', 'booking_window_opening',
                      'invite_link_accepted', 'invite_link_join_request',
                      'invite_link_join_approved', 'invite_link_join_declined',
                      'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$$;

create or replace function public.get_unread_notification_count_v2()
returns integer language sql stable security definer set search_path = public as $$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in (
       'trip_invite_received', 'trip_invite_accepted',
       'followed_venue_event', 'birthday', 'booking_window_opening',
       'invite_link_accepted', 'invite_link_join_request',
       'invite_link_join_approved', 'invite_link_join_declined',
       'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
       'group_invite_received', 'group_post_added',
       'group_list_added', 'group_post_chapeau');
$$;

create or replace function public.get_unread_notification_count()
returns integer language sql stable security definer set search_path = public as $$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in (
       'event_approved', 'event_rejected',
       'trip_invite_received', 'trip_invite_accepted',
       'followed_venue_event', 'birthday', 'booking_window_opening',
       'invite_link_accepted', 'invite_link_join_request',
       'invite_link_join_approved', 'invite_link_join_declined',
       'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
       'group_invite_received', 'group_post_added',
       'group_list_added', 'group_post_chapeau');
$$;

-- ============================================================
-- 13. Usage tracking: the group events and screens
-- ============================================================
-- Every name 20261102120000 allows, plus the group ones. Each a name
-- only, sent by the app after the action succeeded: no ids, no text.

alter table public.app_usage_events
  drop constraint app_usage_events_event_name_check,
  add constraint app_usage_events_event_name_check check (event_name in (
    'screen_opened',
    'explore_search_performed',
    'explore_filter_applied',
    'event_opened',
    'ticket_link_opened',
    'event_website_opened',
    'explore_friends_visit_opened',
    'explore_friends_favourite_opened',
    'explore_taste_friend_opened',
    'explore_popular_opened',
    'explore_most_saved_opened',
    'friend_photo_opened',
    'friend_suggestion_added',
    'member_instagram_opened',
    'profile_about_saved',
    'profile_instagram_saved',
    'visit_saved_without_stamp',
    'member_list_created',
    'member_list_entry_added',
    'member_list_shared',
    'venue_recommendation_saved',
    'my_wines_globe_opened',
    'group_created',
    'group_invite_sent',
    'group_invite_accepted',
    'group_post_shared',
    'group_list_created',
    'group_list_entry_added'
  ));

alter table public.app_usage_events
  drop constraint app_usage_events_screen_check,
  add constraint app_usage_events_screen_check check (screen in (
    'explore', 'passport', 'news', 'community', 'profile', 'events',
    'guides', 'map', 'friends', 'friend_profile', 'notifications',
    'trip_detail',
    'visited', 'member_friends', 'find_friends', 'member_lists', 'member_list',
    'groups', 'group'
  ));

commit;
