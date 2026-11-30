-- Security check fixes, written 2026-11-30.
--
-- Closes the database findings of the read-only security check of
-- 2026-11-30. Each part is independent; none removes a column, table or
-- RPC, and every client write the shipped app (1.11.0) and the website make
-- keeps working (checked against lib/ and site-next/src):
--
-- 1. A pending friend request counted in either direction as access to a
--    hidden (non-discoverable) member's About, Instagram and mutual
--    friends, and send_friend_request(uuid) accepts any id. So anyone who
--    knew a member's id could send a request and read those at once. Now a
--    pending request counts only when the member being looked at sent it.
--    The same rule in search_profiles/get_profile_identity is left as it
--    is: it shows only username, name and avatar.
-- 2. venue_recommendations had a table-wide UPDATE grant and an update
--    policy that checks only the owner, so a recommendation inserted for a
--    visited venue could be moved to any venue. A trigger now refuses a
--    change of user_id/entity_type/entity_id. (Not a column grant: the
--    app's upsert writes those columns back unchanged, and ON CONFLICT DO
--    UPDATE would need UPDATE on them.)
-- 3. member_lists' share_token was readable by every friend or follower
--    who can see the row; get_member_list returns it to the owner only.
--    SELECT becomes a column grant without share_token. No client reads
--    the column from the table (the app selects only id after insert).
--    A column added to member_lists later needs its own grant.
-- 4. The member_list_items and group_members select policies returned rows
--    of a member the caller has blocked (or who blocked them), which
--    get_group_list/get_group already hide. Both policies now apply the
--    same block rule, through is_blocked_with_me(uuid).
-- 5. invite_to_group re-invited a friend who had just declined, with a new
--    push each time. A declined invite now can't be repeated for 7 days.
-- 6. app_usage_events took a client-chosen occurred_at and id. INSERT is
--    now granted only on the columns the app sends; the unused UPDATE
--    grant (no policy ever allowed it) is revoked.
-- 7. website_sign_ins had no limit per member, so the Studio count could
--    be inflated by one member. A second row within 10 minutes of the
--    member's previous one is now skipped.
--
-- Every new SECURITY DEFINER function revokes execute from public, anon
-- in this migration (CLAUDE.md).

begin;

-- 1. Hidden members: a pending request counts only when they sent it -------

create or replace function public.get_member_about(p_user_id uuid)
 returns table(user_id uuid, bio text, occupation text, here_for text[], interests text[])
 language sql
 stable security definer
 set search_path to 'public'
as $function$
  select p.id, p.bio, p.occupation, p.here_for, p.interests
    from public.profiles p
    left join public.friendships f
      on (f.requester_id = auth.uid() and f.addressee_id = p.id)
      or (f.addressee_id = auth.uid() and f.requester_id = p.id)
   where auth.uid() is not null
     and p.id = p_user_id
     and (p.id = auth.uid()
          or ((f.status is null or f.status <> 'blocked')
              and (p.is_discoverable
                   or f.status = 'accepted'
                   or (f.status = 'pending' and f.requester_id = p.id))));
$function$;

create or replace function public.get_member_instagram(p_user_ids uuid[])
 returns table(user_id uuid, instagram_handle text)
 language sql
 stable security definer
 set search_path to 'public'
as $function$
  select p.id, p.instagram_handle
    from public.profiles p
    left join public.friendships f
      on (f.requester_id = auth.uid() and f.addressee_id = p.id)
      or (f.addressee_id = auth.uid() and f.requester_id = p.id)
   where auth.uid() is not null
     and p.id = any (coalesce(p_user_ids, '{}'))
     and p.instagram_handle is not null
     and (p.id = auth.uid()
          or ((f.status is null or f.status <> 'blocked')
              and (p.is_discoverable
                   or f.status = 'accepted'
                   or (f.status = 'pending' and f.requester_id = p.id))));
$function$;

create or replace function public.get_mutual_friends(p_user_id uuid)
 returns table(id uuid, username text, display_name text, avatar_url text, relationship_status text)
 language sql
 stable security definer
 set search_path to 'public'
as $function$
  select p.id, p.username, p.display_name, p.avatar_url, 'accepted'::text
    from public.profiles p
   where auth.uid() is not null
     and p_user_id <> auth.uid()
     -- p is the caller's friend
     and exists (
       select 1 from public.friendships a
        where a.status = 'accepted'
          and ((a.requester_id = auth.uid() and a.addressee_id = p.id)
            or (a.addressee_id = auth.uid() and a.requester_id = p.id))
     )
     -- and p_user_id's friend
     and exists (
       select 1 from public.friendships b
        where b.status = 'accepted'
          and ((b.requester_id = p_user_id and b.addressee_id = p.id)
            or (b.addressee_id = p_user_id and b.requester_id = p.id))
     )
     -- and the caller may see p_user_id: discoverable, a friend, or they
     -- asked the caller to be friends (never the caller's own request)
     and exists (
       select 1 from public.profiles t
         left join public.friendships g
           on (g.requester_id = auth.uid() and g.addressee_id = t.id)
           or (g.addressee_id = auth.uid() and g.requester_id = t.id)
        where t.id = p_user_id
          and (g.status is null or g.status <> 'blocked')
          and (t.is_discoverable
               or g.status = 'accepted'
               or (g.status = 'pending' and g.requester_id = t.id))
     )
   order by lower(coalesce(p.display_name, p.username))
$function$;

-- create or replace keeps the existing grants (authenticated only).

-- 2. A recommendation stays on the venue it was written for ----------------

create function public.venue_recommendations_keep_subject()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.user_id is distinct from old.user_id
     or new.entity_type is distinct from old.entity_type
     or new.entity_id is distinct from old.entity_id then
    raise exception 'A recommendation cannot be moved to another venue.'
      using errcode = '42501';
  end if;
  return new;
end;
$$;

revoke execute on function public.venue_recommendations_keep_subject() from public, anon, authenticated;

create trigger venue_recommendations_keep_subject
  before update on public.venue_recommendations
  for each row execute function public.venue_recommendations_keep_subject();

-- 3. share_token is the owner's, read through get_member_list --------------

revoke select on public.member_lists from authenticated;
grant select (id, owner_id, title, description, visibility, created_at, updated_at, group_id)
  on public.member_lists to authenticated;

-- 4. Blocked members stay hidden in direct reads too -----------------------

-- member_list_blocked(a, b) answers for any pair and so stays closed to
-- clients; this one answers only for a pair that includes the caller,
-- which the caller already knows.
create function public.is_blocked_with_me(p_other uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select p_other is not null
     and p_other <> auth.uid()
     and public.member_list_blocked(p_other, auth.uid());
$$;

revoke execute on function public.is_blocked_with_me(uuid) from public, anon;
grant execute on function public.is_blocked_with_me(uuid) to authenticated;

drop policy member_list_items_select on public.member_list_items;
create policy member_list_items_select on public.member_list_items
  for select to authenticated
  using (public.can_view_member_list(list_id)
         and (added_by is null
              or added_by = auth.uid()
              or not public.is_blocked_with_me(added_by)));

drop policy group_members_select on public.group_members;
create policy group_members_select on public.group_members
  for select to authenticated
  using (user_id = auth.uid()
         or (public.is_group_member(group_id)
             and not public.is_blocked_with_me(user_id)));

-- 5. No repeat invite within 7 days of a decline ---------------------------

create or replace function public.invite_to_group(p_group_id uuid, p_user_ids uuid[])
 returns integer
 language plpgsql
 security definer
 set search_path to 'public'
as $function$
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
    -- Declined lately: no new invite, and so no new push, for 7 days.
    if exists (select 1 from public.group_members
                where group_id = p_group_id and user_id = v_user
                  and status = 'declined'
                  and invited_at > now() - interval '7 days') then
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
$function$;

-- 6. Usage rows: the server sets id and occurred_at ------------------------

revoke insert, update on public.app_usage_events from authenticated;
grant insert (user_id, event_name, screen, event_id, source)
  on public.app_usage_events to authenticated;

-- 7. One website sign-in row per member per 10 minutes ---------------------

create function public.website_sign_ins_skip_repeat()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if exists (select 1 from public.website_sign_ins
              where user_id = new.user_id
                and signed_in_at > now() - interval '10 minutes') then
    return null;
  end if;
  return new;
end;
$$;

revoke execute on function public.website_sign_ins_skip_repeat() from public, anon, authenticated;

create trigger website_sign_ins_skip_repeat
  before insert on public.website_sign_ins
  for each row execute function public.website_sign_ins_skip_repeat();

commit;
