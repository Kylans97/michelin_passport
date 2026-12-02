-- Tell friends when a member completes a challenge.
--
-- Written 2026-12-02. The product owner asked: "Krijgen vrienden een
-- melding als iemand een bepaalde challenge heeft gehaald?" and, after the
-- proposal (bundled, in the app only, no push), "beide, begin met de
-- meldingen".
--
-- Until now a challenge's progress was only computed on read
-- (20261101870000), so nothing ever recorded the moment someone completed
-- one. This migration:
--
-- 1. challenge_completions: one row per member, challenge and period, the
--    first time the target is reached. Nobody reads or writes it directly
--    (no client grants); only the functions below do. A visit deleted
--    afterwards leaves the row: the notification already said it, while
--    the ranking (still computed on read) drops the tick.
-- 2. challenge_progress_of(user, challenge): get_challenge_ranking's own
--    counting, for one member in the current period, without auth.uid().
--    Counts what the ranking counts: dated visits shared with friends
--    (visibility 'friends'). A private visit never completes anything.
-- 3. record_challenge_completions(user): records any challenge the member
--    has just completed and tells their accepted friends. Bundled: one
--    notification per friend, challenge and period. When a second friend
--    completes the same challenge in the same period, that notification
--    moves to the newest completion, comes back unread and the reader
--    says "and 1 other".
-- 4. An AFTER trigger on visits calls it for a dated visit shared with
--    friends. Best effort: it can never fail the visit it follows.
-- 5. A new notification type, friend_challenge_completed (subject_type
--    challenge_completion), in the app only: deliberately not added to the
--    push list in notify_push_for_notifications().
-- 6. Completions that already happened in the current period are recorded
--    here without telling anyone, so nobody hears today about last week.
-- 7. Old builds never see it: get_notifications_v5..v11 and every
--    get_unread_notification_count up to _v11 hide it (each is the
--    definition 20261102270000 left, read back from a full local replay,
--    with only the new type added). get_notifications_v12 and
--    get_unread_notification_count_v12, which the shipped 1.14.0 reads, now
--    hide it too. get_notifications_v13 and get_unread_notification_count_v13
--    are the next build's pair: v12's rows plus the challenge, its title,
--    the friend who completed it and how many friends have.
--
-- Filename: after the highest migration in production and on any branch
-- at writing time (20261102300000). Not yet applied.
--
-- Every SECURITY DEFINER function created here has its execute revoked
-- from public and anon in this file (CLAUDE.md).

begin;

-- ── 1. Completions ─────────────────────────────────────────────────────

create table public.challenge_completions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  challenge_id uuid not null references public.challenges(id) on delete cascade,
  period_start date not null,
  completed_on date not null,
  created_at timestamptz not null default now(),
  unique (user_id, challenge_id, period_start)
);

alter table public.challenge_completions enable row level security;
revoke all on public.challenge_completions from anon, authenticated;

create index challenge_completions_challenge_period_idx
  on public.challenge_completions (challenge_id, period_start);

-- ── 2. One member's progress ───────────────────────────────────────────

create function public.challenge_progress_of(p_user_id uuid, p_challenge_id uuid)
returns table (period_start date, progress integer, target integer, completed_on date)
language sql
stable
security definer
set search_path = public
as $$
  with ch as (
    select c.*, p.period_start, p.period_end
      from public.challenges c
      cross join lateral public.challenge_period(c.cadence, c.starts_on) p
     where c.id = p_challenge_id and c.active and c.starts_on <= current_date
  ),
  goal as (
    select case when ch.metric = 'all_of' then (
             select count(*)::integer from public.restaurants r
              where r.michelin_stars >= ch.current_min_stars
                and (ch.country_codes is null or r.country_code = any (ch.country_codes))
                and coalesce(r.status, 'open') = 'open'
           ) else ch.target end as target
      from ch
  ),
  visits as (
    select v.visited_on, v.entity_type, v.entity_id,
           coalesce(r.country_code, h.country_code) as country_code,
           v.stars_at_visit::smallint as stars_at_visit,
           r.michelin_stars::smallint as current_stars
      from public.visits v
      left join public.restaurants r on v.entity_type = 'restaurant' and r.id = v.entity_id
      left join public.hotels h on v.entity_type = 'hotel' and h.id = v.entity_id
     where v.user_id = p_user_id and v.visibility = 'friends'
  ),
  hits as (
    select case when ch.metric = 'countries' then v.country_code
                else v.entity_type || ':' || v.entity_id end as item,
           min(v.visited_on) as first_on
      from visits v, ch
     where v.visited_on >= ch.period_start
       and (ch.period_end is null or v.visited_on <= ch.period_end)
       and (ch.venue_kind = 'any' or v.entity_type = ch.venue_kind)
       and (ch.min_stars_at_visit is null or coalesce(v.stars_at_visit, 0) >= ch.min_stars_at_visit)
       and (ch.current_min_stars is null or coalesce(v.current_stars, 0) >= ch.current_min_stars)
       and (ch.country_codes is null or v.country_code = any (ch.country_codes))
       and (ch.metric <> 'countries' or v.country_code is not null)
     group by 1
  ),
  ordered as (
    select h.first_on, row_number() over (order by h.first_on, h.item) as n
      from hits h
  )
  select ch.period_start,
         least(coalesce(max(o.n), 0), g.target)::integer,
         g.target,
         min(o.first_on) filter (where o.n = g.target)
    from ch
    cross join goal g
    left join ordered o on true
   where g.target > 0
   group by ch.period_start, g.target;
$$;

revoke execute on function public.challenge_progress_of(uuid, uuid) from public, anon, authenticated;

-- ── 3. Record and tell friends ─────────────────────────────────────────

create function public.record_challenge_completions(p_user_id uuid, p_notify boolean default true)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  c record;
  p record;
  v_id uuid;
begin
  for c in
    select ch.id from public.challenges ch
     where ch.active and ch.starts_on <= current_date
  loop
    select * into p from public.challenge_progress_of(p_user_id, c.id);
    if p is null or p.completed_on is null then
      continue;
    end if;

    v_id := null;
    insert into public.challenge_completions (user_id, challenge_id, period_start, completed_on)
    values (p_user_id, c.id, p.period_start, p.completed_on)
    on conflict (user_id, challenge_id, period_start) do nothing
    returning id into v_id;

    if v_id is null or not p_notify then
      continue;
    end if;

    -- The member's accepted friends; a blocked or pending one hears nothing.
    with friends as (
      select case when f.requester_id = p_user_id then f.addressee_id
                  else f.requester_id end as friend_id
        from public.friendships f
       where f.status = 'accepted'
         and p_user_id in (f.requester_id, f.addressee_id)
    ),
    moved as (
      -- A friend already told about this challenge and period: move that
      -- one notification to the newest completion.
      update public.notifications n
         set subject_id = v_id, is_read = false, created_at = now()
        from public.challenge_completions old, friends fr
       where n.type = 'friend_challenge_completed'
         and n.recipient_id = fr.friend_id
         and old.id = n.subject_id
         and old.challenge_id = c.id
         and old.period_start = p.period_start
      returning n.recipient_id
    )
    insert into public.notifications (recipient_id, type, subject_type, subject_id)
    select fr.friend_id, 'friend_challenge_completed', 'challenge_completion', v_id
      from friends fr
     where fr.friend_id not in (select recipient_id from moved);
  end loop;
end;
$$;

revoke execute on function public.record_challenge_completions(uuid, boolean) from public, anon, authenticated;

-- ── 4. After a visit ───────────────────────────────────────────────────

create function public.visits_record_challenge_completions()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if new.visibility = 'friends' and new.visited_on is not null then
    begin
      perform public.record_challenge_completions(new.user_id);
    exception when others then
      -- Best effort: never take the visit down with it.
      raise warning 'visits_record_challenge_completions: %', sqlerrm;
    end;
  end if;
  return null;
end;
$$;

revoke execute on function public.visits_record_challenge_completions() from public, anon, authenticated;

create trigger visits_record_challenge_completions
  after insert or update of visited_on, visibility, entity_id on public.visits
  for each row execute function public.visits_record_challenge_completions();

-- ── 5. Type ────────────────────────────────────────────────────────────

alter table public.notifications
  drop constraint notifications_type_check,
  add constraint notifications_type_check
    check (type in (
      'friend_request_received', 'friend_request_accepted',
      'missing_listing_added',
      'venue_invite_received', 'venue_invite_accepted', 'venue_invite_declined',
      'venue_claim_received', 'venue_claim_approved', 'venue_claim_rejected',
      'venue_about_approved', 'venue_about_rejected',
      'venue_photo_approved', 'venue_photo_rejected',
      'event_approved', 'event_rejected',
      'trip_invite_received', 'trip_invite_accepted',
      'followed_venue_event', 'birthday', 'booking_window_opening',
      'invite_link_accepted', 'invite_link_join_request',
      'invite_link_join_approved', 'invite_link_join_declined',
      'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
      'group_invite_received', 'group_post_added', 'group_list_added',
      'group_post_chapeau',
      'hottest_place_added', 'trip_tip_received',
      -- to each accepted friend, in the app only: a friend completed a
      -- challenge (bundled per challenge and period)
      'friend_challenge_completed'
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
      'group_member', 'group_post', 'member_list',
      'hottest_place', 'trip_tip',
      'challenge_completion'
    ));

-- ── 6. What already happened this period, silently ─────────────────────

do $$
declare
  m record;
begin
  for m in select distinct v.user_id from public.visits v
            where v.visibility = 'friends' and v.visited_on is not null
  loop
    perform public.record_challenge_completions(m.user_id, false);
  end loop;
end;
$$;

-- ── 7. Older lists and counts hide the new type (20261102270000's
--    definitions, friend_challenge_completed added) ─────────────────────

CREATE OR REPLACE FUNCTION public.get_notifications_v5()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select *
    from public.get_notifications_v6_rows()
   where type not in ('hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'booking_window_opening',
                      'invite_link_accepted', 'invite_link_join_request',
                      'invite_link_join_approved', 'invite_link_join_declined',
                      'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_notifications_v6()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time without time zone, booking_timezone text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select *
    from public.get_notifications_v7_base()
   where type not in ('hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'invite_link_accepted', 'invite_link_join_request',
                      'invite_link_join_approved', 'invite_link_join_declined',
                      'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_notifications_v7()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time without time zone, booking_timezone text, link_kind text, link_venue_name text, link_visited_on date, link_trip_id uuid, link_trip_title text, link_redemption_status text, link_became_friends boolean, link_visit_id uuid)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select *
    from public.get_notifications_v8_base()
   where type not in ('hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_notifications_v8()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time without time zone, booking_timezone text, link_kind text, link_venue_name text, link_visited_on date, link_trip_id uuid, link_trip_title text, link_redemption_status text, link_became_friends boolean, link_visit_id uuid, tag_status text, tag_visit_id uuid, tag_entity_type text, tag_entity_id uuid, tag_venue_name text, tag_visited_on date, tag_copy_visit_id uuid)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select *
    from public.get_notifications_v9_base()
   where type not in ('hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_notifications_v9()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time without time zone, booking_timezone text, link_kind text, link_venue_name text, link_visited_on date, link_trip_id uuid, link_trip_title text, link_redemption_status text, link_became_friends boolean, link_visit_id uuid, tag_status text, tag_visit_id uuid, tag_entity_type text, tag_entity_id uuid, tag_venue_name text, tag_visited_on date, tag_copy_visit_id uuid, chapeau_count integer, chapeau_subject_name text, chapeau_entity_type text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select *
    from public.get_notifications_v10_base()
   where type not in ('hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_notifications_v10()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time without time zone, booking_timezone text, link_kind text, link_venue_name text, link_visited_on date, link_trip_id uuid, link_trip_title text, link_redemption_status text, link_became_friends boolean, link_visit_id uuid, tag_status text, tag_visit_id uuid, tag_entity_type text, tag_entity_id uuid, tag_venue_name text, tag_visited_on date, tag_copy_visit_id uuid, chapeau_count integer, chapeau_subject_name text, chapeau_entity_type text, group_id uuid, group_name text, group_member_status text, group_post_kind text, group_subject_name text, group_list_title text)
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
    and (n.type <> 'group_post_chapeau' or coalesce(gch.cnt, 0) > 0)
    and n.type not in ('hottest_place_added', 'trip_tip_received', 'friend_challenge_completed');
$function$;

CREATE OR REPLACE FUNCTION public.get_notifications_v11()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time without time zone, booking_timezone text, link_kind text, link_venue_name text, link_visited_on date, link_trip_id uuid, link_trip_title text, link_redemption_status text, link_became_friends boolean, link_visit_id uuid, tag_status text, tag_visit_id uuid, tag_entity_type text, tag_entity_id uuid, tag_venue_name text, tag_visited_on date, tag_copy_visit_id uuid, chapeau_count integer, chapeau_subject_name text, chapeau_entity_type text, group_id uuid, group_name text, group_member_status text, group_post_kind text, group_subject_name text, group_list_title text, hottest_restaurant_id uuid, hottest_restaurant_name text, hottest_restaurant_city text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select *
    from public.get_notifications_v12_base()
   where type not in ('trip_tip_received', 'friend_challenge_completed');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in ('hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 
       'event_approved', 'event_rejected',
       'trip_invite_received', 'trip_invite_accepted',
       'followed_venue_event', 'birthday', 'booking_window_opening',
       'invite_link_accepted', 'invite_link_join_request',
       'invite_link_join_approved', 'invite_link_join_declined',
       'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
       'group_invite_received', 'group_post_added',
       'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count_v2()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in ('hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 
       'trip_invite_received', 'trip_invite_accepted',
       'followed_venue_event', 'birthday', 'booking_window_opening',
       'invite_link_accepted', 'invite_link_join_request',
       'invite_link_join_approved', 'invite_link_join_declined',
       'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
       'group_invite_received', 'group_post_added',
       'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count_v3()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in ('hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'followed_venue_event', 'birthday', 'booking_window_opening',
                      'invite_link_accepted', 'invite_link_join_request',
                      'invite_link_join_approved', 'invite_link_join_declined',
                      'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count_v4()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in ('hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'birthday', 'booking_window_opening',
                      'invite_link_accepted', 'invite_link_join_request',
                      'invite_link_join_approved', 'invite_link_join_declined',
                      'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count_v5()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in ('hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'booking_window_opening',
                      'invite_link_accepted', 'invite_link_join_request',
                      'invite_link_join_approved', 'invite_link_join_declined',
                      'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count_v6()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in ('hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'invite_link_accepted', 'invite_link_join_request',
                      'invite_link_join_approved', 'invite_link_join_declined',
                      'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count_v7()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in ('hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count_v8()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in ('hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count_v9()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer
  from public.notifications
  where recipient_id = auth.uid() and is_read = false
    and type not in ('hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'group_invite_received', 'group_post_added',
                     'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count_v10()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer
  from public.notifications
  where recipient_id = auth.uid() and is_read = false
    and type not in ('hottest_place_added', 'trip_tip_received', 'friend_challenge_completed');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count_v11()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer
  from public.notifications
  where recipient_id = auth.uid() and is_read = false
    and type not in ('trip_tip_received', 'friend_challenge_completed');
$function$;

-- ── 8. The next build's pair ─────────────────────────────────────────
-- v12 becomes v13's base; v12 is then v13's base without the new type.

alter function public.get_notifications_v12() rename to get_notifications_v13_base;
revoke execute on function public.get_notifications_v13_base() from public, anon, authenticated;

create function public.get_notifications_v13()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time without time zone, booking_timezone text, link_kind text, link_venue_name text, link_visited_on date, link_trip_id uuid, link_trip_title text, link_redemption_status text, link_became_friends boolean, link_visit_id uuid, tag_status text, tag_visit_id uuid, tag_entity_type text, tag_entity_id uuid, tag_venue_name text, tag_visited_on date, tag_copy_visit_id uuid, chapeau_count integer, chapeau_subject_name text, chapeau_entity_type text, group_id uuid, group_name text, group_member_status text, group_post_kind text, group_subject_name text, group_list_title text, hottest_restaurant_id uuid, hottest_restaurant_name text, hottest_restaurant_city text, tip_id uuid, tip_entity_type text, tip_entity_id uuid, tip_venue_name text, tip_venue_city text, tip_trip_id uuid, tip_trip_title text, challenge_id uuid, challenge_title text, challenge_friend_count integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select
    b.id,
    b.type,
    b.subject_type,
    b.subject_id,
    b.is_read,
    b.created_at,
    coalesce(b.other_user_id, cp.id),
    coalesce(b.other_username, cp.username),
    coalesce(b.other_display_name, cp.display_name),
    coalesce(b.other_avatar_url, cp.avatar_url),
    b.listing_subject_type,
    b.listing_name,
    b.listing_city,
    b.invite_venue_type,
    b.invite_venue_id,
    b.invite_venue_name,
    b.invite_venue_city,
    b.invite_note,
    b.invite_status,
    b.invite_expires_at,
    b.claim_venue_type,
    b.claim_venue_id,
    b.claim_venue_name,
    b.claim_venue_city,
    b.claim_review_note,
    b.submission_venue_type,
    b.submission_venue_id,
    b.submission_venue_name,
    b.submission_venue_city,
    b.submission_review_note,
    b.friendship_status,
    b.event_name,
    b.event_start_date,
    b.event_review_note,
    b.event_venue_type,
    b.event_venue_id,
    b.event_venue_name,
    b.trip_id,
    b.trip_title,
    b.trip_start_date,
    b.trip_end_date,
    b.trip_member_status,
    b.booking_restaurant_id,
    b.booking_restaurant_name,
    b.booking_planned_month,
    b.booking_opens_on,
    b.booking_opens_time,
    b.booking_timezone,
    b.link_kind,
    b.link_venue_name,
    b.link_visited_on,
    b.link_trip_id,
    b.link_trip_title,
    b.link_redemption_status,
    b.link_became_friends,
    b.link_visit_id,
    b.tag_status,
    b.tag_visit_id,
    b.tag_entity_type,
    b.tag_entity_id,
    b.tag_venue_name,
    b.tag_visited_on,
    b.tag_copy_visit_id,
    b.chapeau_count,
    b.chapeau_subject_name,
    b.chapeau_entity_type,
    b.group_id,
    b.group_name,
    b.group_member_status,
    b.group_post_kind,
    b.group_subject_name,
    b.group_list_title,
    b.hottest_restaurant_id,
    b.hottest_restaurant_name,
    b.hottest_restaurant_city,
    b.tip_id,
    b.tip_entity_type,
    b.tip_entity_id,
    b.tip_venue_name,
    b.tip_venue_city,
    b.tip_trip_id,
    b.tip_trip_title,
    cc.challenge_id,
    ch.title,
    case when cc.id is null then null else (
      select count(*)::integer
        from public.challenge_completions c2
        join public.friendships f
          on f.status = 'accepted'
         and ((f.requester_id = auth.uid() and f.addressee_id = c2.user_id)
           or (f.addressee_id = auth.uid() and f.requester_id = c2.user_id))
       where c2.challenge_id = cc.challenge_id
         and c2.period_start = cc.period_start
    ) end
  from public.get_notifications_v13_base() b
  left join public.challenge_completions cc
    on b.type = 'friend_challenge_completed' and cc.id = b.subject_id
  left join public.challenges ch on ch.id = cc.challenge_id
  left join public.profiles cp on cp.id = cc.user_id
  -- A completion whose friend or challenge is gone says nothing.
  where b.type <> 'friend_challenge_completed' or (cc.id is not null and ch.id is not null);
$function$;

revoke execute on function public.get_notifications_v13() from public, anon;
grant execute on function public.get_notifications_v13() to authenticated;

create function public.get_notifications_v12()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time without time zone, booking_timezone text, link_kind text, link_venue_name text, link_visited_on date, link_trip_id uuid, link_trip_title text, link_redemption_status text, link_became_friends boolean, link_visit_id uuid, tag_status text, tag_visit_id uuid, tag_entity_type text, tag_entity_id uuid, tag_venue_name text, tag_visited_on date, tag_copy_visit_id uuid, chapeau_count integer, chapeau_subject_name text, chapeau_entity_type text, group_id uuid, group_name text, group_member_status text, group_post_kind text, group_subject_name text, group_list_title text, hottest_restaurant_id uuid, hottest_restaurant_name text, hottest_restaurant_city text, tip_id uuid, tip_entity_type text, tip_entity_id uuid, tip_venue_name text, tip_venue_city text, tip_trip_id uuid, tip_trip_title text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select *
    from public.get_notifications_v13_base()
   where type <> 'friend_challenge_completed';
$function$;

revoke execute on function public.get_notifications_v12() from public, anon;
grant execute on function public.get_notifications_v12() to authenticated;

alter function public.get_unread_notification_count_v12() rename to get_unread_notification_count_v13;

create function public.get_unread_notification_count_v12()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer
  from public.notifications
  where recipient_id = auth.uid() and is_read = false
    and type <> 'friend_challenge_completed';
$function$;

revoke execute on function public.get_unread_notification_count_v12() from public, anon;
grant execute on function public.get_unread_notification_count_v12() to authenticated;

commit;
