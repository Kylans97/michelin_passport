-- Studio: friends, groups, lists, Chapeau, profile channels, suggested
-- venues, and the links members share and arrive through. Asked for by
-- the product owner on 2026-11-30: "kunnen we dan meer datapunten
-- toevoegen, zoals ... hoeveel chapeaus er worden gegeven, ... hoeveel
-- lijsten er worden aangemaakt, hoeveel groepen er zijn en worden
-- aangemaakt, Hoe vaak mensen vrienden toevoegen, hoe vaak er insta,
-- youtube en tiktok zijn gelinkt, Hoeveel restaurants er worden
-- aangedragen en door hoeveel users dit gebeurt, hoevaak mensen links
-- maken om te delen buiten de app. Hoeveel users er via links naar de app
-- komen." Written 2026-11-30 on claude/studio-more-data; the number is
-- sort order, the next after 20261102180000, the highest on any branch.
--
-- admin_studio_social_report(p_days) returns totals plus, for each count
-- that has a date, the period [now - p_days, now) as "current" and the
-- same number of days before it as "previous", like admin_studio_compare
-- (20261102170000):
--   chapeaus      Chapeaus given, and the members who gave them
--   lists         member lists made, by setting (private, friends, link),
--                 entries added, members following a list through its link
--   groups        groups made, members in them, invites, posts shared
--   friends       friend requests sent, friendships accepted, members who
--                 sent one
--   channels      members with Instagram, YouTube, TikTok on their profile
--                 (today; a handle has no date, so no period), and how
--                 often a profile's channels were saved in the period
--   suggestions   "Missing a venue" reports by kind, and the members who
--                 sent them
--   links         invite links made by kind (friend, visit, trip, venue),
--                 lists shared (the app's member_list_shared event), and
--                 group invites sent
--   arrivals      people who accepted an invite link, how many became
--                 friends, and how many were new: an account made at most
--                 24 hours before they accepted. That is the definition,
--                 stated in Studio beside the number; the app records no
--                 install source, so nothing finer is claimed.
--
-- Not here, because the app does not record it yet: how many members see
-- Hottest Places and open a venue from it (venue opens from Community are
-- recorded as 'community', all blocks together), and opens of the
-- Challenges screen. Both need an app change first; see the changelog.
--
-- Counts only, never a person. Same guard as the other Studio reports:
-- aal2 first, so a password-only session gets 'mfa_required', then
-- is_admin(). Revoked from public and anon below, in this file.
--
-- No new table, no new tracking: it reads what the app already records.

create function public.admin_studio_social_report(p_days integer default 30)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_days   integer := least(greatest(coalesce(p_days, 30), 1), 365);
  v_now    timestamptz := now();
  v_since  timestamptz;
  v_prev   timestamptz;
  v_result jsonb;
begin
  if coalesce(auth.jwt() ->> 'aal', 'aal1') <> 'aal2' then
    raise exception 'mfa_required' using errcode = '42501';
  end if;
  if not public.is_admin() then
    raise exception 'not_admin' using errcode = '42501';
  end if;

  v_since := v_now - make_interval(days => v_days);
  v_prev  := v_since - make_interval(days => v_days);

  with
  windows as (
    select 'current'::text as name, v_since as lo, v_now as hi
    union all
    select 'previous', v_prev, v_since
  ),
  redemptions as (
    select r.redeemed_by, r.redeemed_at, r.became_friends,
           (p.created_at > r.redeemed_at - interval '24 hours') as new_member
    from public.invite_link_redemptions r
    join public.profiles p on p.id = r.redeemed_by
  ),
  counted as (
    select w.name, jsonb_build_object(
      'chapeaus',          (select count(*) from public.chapeaus c
                             where c.created_at >= w.lo and c.created_at < w.hi),
      'chapeau_givers',    (select count(distinct c.user_id) from public.chapeaus c
                             where c.created_at >= w.lo and c.created_at < w.hi),
      'lists_made',        (select count(*) from public.member_lists l
                             where l.created_at >= w.lo and l.created_at < w.hi),
      'list_makers',       (select count(distinct l.owner_id) from public.member_lists l
                             where l.created_at >= w.lo and l.created_at < w.hi),
      'list_entries',      (select count(*) from public.member_list_items i
                             where i.added_at >= w.lo and i.added_at < w.hi),
      'list_link_follows', (select count(*) from public.member_list_follows f
                             where f.via_token is not null
                               and f.followed_at >= w.lo and f.followed_at < w.hi),
      'groups_made',       (select count(*) from public.groups g
                             where g.created_at >= w.lo and g.created_at < w.hi),
      'group_invites',     (select count(*) from public.group_members m
                             where m.role = 'member' and m.invited_by is not null
                               and m.invited_at >= w.lo and m.invited_at < w.hi),
      'group_joins',       (select count(*) from public.group_members m
                             where m.role = 'member' and m.status = 'member'
                               and m.joined_at >= w.lo and m.joined_at < w.hi),
      'group_posts',       (select count(*) from public.group_posts gp
                             where gp.created_at >= w.lo and gp.created_at < w.hi),
      'friend_requests',   (select count(*) from public.friendships f
                             where f.created_at >= w.lo and f.created_at < w.hi),
      'friend_requesters', (select count(distinct f.requester_id) from public.friendships f
                             where f.created_at >= w.lo and f.created_at < w.hi),
      'friendships',       (select count(*) from public.friendships f
                             where f.status = 'accepted'
                               and f.responded_at >= w.lo and f.responded_at < w.hi),
      'channels_saved',    (select count(*) from public.app_usage_events u
                             where u.event_name in ('profile_channels_saved', 'profile_instagram_saved')
                               and u.occurred_at >= w.lo and u.occurred_at < w.hi),
      'suggestions',       (select count(*) from public.missing_listing_reports s
                             where s.created_at >= w.lo and s.created_at < w.hi),
      'suggested_restaurants', (select count(*) from public.missing_listing_reports s
                             where s.subject_type = 'restaurant'
                               and s.created_at >= w.lo and s.created_at < w.hi),
      'suggesters',        (select count(distinct s.reporter_id) from public.missing_listing_reports s
                             where s.created_at >= w.lo and s.created_at < w.hi),
      'links_made',        (select count(*) from public.invite_links l
                             where l.created_at >= w.lo and l.created_at < w.hi),
      'link_makers',       (select count(distinct l.created_by) from public.invite_links l
                             where l.created_at >= w.lo and l.created_at < w.hi),
      'lists_shared',      (select count(*) from public.app_usage_events u
                             where u.event_name = 'member_list_shared'
                               and u.occurred_at >= w.lo and u.occurred_at < w.hi),
      'arrivals',          (select count(*) from redemptions r
                             where r.redeemed_at >= w.lo and r.redeemed_at < w.hi),
      'arrival_members',   (select count(distinct r.redeemed_by) from redemptions r
                             where r.redeemed_at >= w.lo and r.redeemed_at < w.hi),
      'arrivals_friends',  (select count(*) from redemptions r
                             where r.became_friends
                               and r.redeemed_at >= w.lo and r.redeemed_at < w.hi),
      'arrivals_new',      (select count(distinct r.redeemed_by) from redemptions r
                             where r.new_member
                               and r.redeemed_at >= w.lo and r.redeemed_at < w.hi)
    ) as doc
    from windows w
  ),
  totals as (
    select jsonb_build_object(
      'chapeaus',        (select count(*) from public.chapeaus),
      'chapeau_givers',  (select count(distinct user_id) from public.chapeaus),
      'lists',           (select count(*) from public.member_lists),
      'lists_private',   (select count(*) from public.member_lists where visibility = 'private'),
      'lists_friends',   (select count(*) from public.member_lists where visibility = 'friends'),
      'lists_link',      (select count(*) from public.member_lists where visibility = 'link'),
      'list_makers',     (select count(distinct owner_id) from public.member_lists),
      'groups',          (select count(*) from public.groups),
      'group_members',   (select count(distinct user_id) from public.group_members where status = 'member'),
      'group_posts',     (select count(*) from public.group_posts),
      'friendships',     (select count(*) from public.friendships where status = 'accepted'),
      'pending',         (select count(*) from public.friendships where status = 'pending'),
      'instagram',       (select count(*) from public.profiles where instagram_handle is not null),
      'youtube',         (select count(*) from public.profiles where youtube_handle is not null),
      'tiktok',          (select count(*) from public.profiles where tiktok_handle is not null),
      'any_channel',     (select count(*) from public.profiles
                           where coalesce(instagram_handle, youtube_handle, tiktok_handle) is not null),
      'suggestions',     (select count(*) from public.missing_listing_reports),
      'suggesters',      (select count(distinct reporter_id) from public.missing_listing_reports),
      'links',           (select count(*) from public.invite_links),
      'arrivals',        (select count(*) from public.invite_link_redemptions)
    ) as doc
  ),
  suggestion_kinds as (
    select coalesce(jsonb_object_agg(subject_type, n), '{}'::jsonb) as doc
    from (select subject_type, count(*) as n from public.missing_listing_reports
           where created_at >= v_since group by subject_type) k
  ),
  link_kinds as (
    select coalesce(jsonb_object_agg(kind, n), '{}'::jsonb) as doc
    from (select kind, count(*) as n from public.invite_links
           where created_at >= v_since group by kind) k
  ),
  arrival_kinds as (
    select coalesce(jsonb_object_agg(kind, n), '{}'::jsonb) as doc
    from (select l.kind, count(*) as n
            from public.invite_link_redemptions r
            join public.invite_links l on l.id = r.invite_id
           where r.redeemed_at >= v_since group by l.kind) k
  )
  select jsonb_build_object(
    'days',             v_days,
    'generated_at',     v_now,
    'current',          (select doc from counted where name = 'current'),
    'previous',         (select doc from counted where name = 'previous'),
    'totals',           (select doc from totals),
    'suggestion_kinds', (select doc from suggestion_kinds),
    'link_kinds',       (select doc from link_kinds),
    'arrival_kinds',    (select doc from arrival_kinds)
  ) into v_result;

  return v_result;
end;
$$;

-- CLAUDE.md: every new SECURITY DEFINER function revokes from public and
-- anon in the migration that creates it. The function checks is_admin()
-- and aal2 itself; authenticated keeps execute so an admin can call it.
revoke execute on function public.admin_studio_social_report(integer) from public, anon;
grant execute on function public.admin_studio_social_report(integer) to authenticated;
