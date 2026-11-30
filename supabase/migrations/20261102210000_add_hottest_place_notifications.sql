-- Hottest place notifications.
--
-- Written 2026-11-30. The product owner asked: "Can we also automatically
-- notify when we added a new hottest place? users can turn this off in
-- notification settings", and chose, the same day, every member with the
-- push on by default.
--
-- 1. notification_preferences.push_hottest_places, default true. Builds
--    that upsert their own column list leave it untouched.
-- 2. A new notification type, hottest_place_added (subject_type
--    hottest_place, subject_id = hottest_places.id), pushed.
-- 3. An AFTER INSERT trigger on hottest_places writes one notification per
--    member when a restaurant becomes a hottest place for the first time
--    and is open. Re-marking a restaurant that was a hottest place before
--    says nothing again.
-- 4. Old builds never see the type. Each older list and unread count hides
--    it: get_notifications_v5..v9 (v1..v4 read through v5) and _v10, and
--    every get_unread_notification_count up to _v10. Each is production's
--    own definition (pg_get_functiondef, read 2026-11-30) with only the new
--    type added. get_notifications_v11 and get_unread_notification_count_v11
--    are the next build's pair: v10's rows plus the hottest place's
--    restaurant id, name and city.
--
-- Every SECURITY DEFINER function created here has its execute revoked
-- from public and anon in this file (CLAUDE.md).

begin;

-- ── 1. Preference ──────────────────────────────────────────────────────

alter table public.notification_preferences
  add column push_hottest_places boolean not null default true;

-- ── 2. Type ────────────────────────────────────────────────────────────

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
      -- to every member (pushed): we marked a new hottest place
      'hottest_place_added'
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
      'hottest_place'
    ));

-- One notice per member per hottest place, whatever happens to the trigger.
create unique index notifications_hottest_place_uidx
  on public.notifications (recipient_id, subject_id)
  where type = 'hottest_place_added';

-- ── 3. The fan-out ─────────────────────────────────────────────────────

create function public.notify_hottest_place_added()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  -- Only an open restaurant, and only the first time it is ever marked.
  if not exists (select 1 from public.restaurants r
                  where r.id = new.restaurant_id and r.status = 'open') then
    return null;
  end if;
  if exists (select 1 from public.hottest_places h
              where h.restaurant_id = new.restaurant_id and h.id <> new.id) then
    return null;
  end if;

  insert into public.notifications (recipient_id, type, subject_type, subject_id)
  select p.id, 'hottest_place_added', 'hottest_place', new.id
    from public.profiles p
  on conflict do nothing;
  return null;
end;
$$;

revoke execute on function public.notify_hottest_place_added() from public, anon, authenticated;

create trigger hottest_places_notify_members
  after insert on public.hottest_places
  for each row execute function public.notify_hottest_place_added();

-- ── 3b. Push it ────────────────────────────────────────────────────────
-- Production's definition with the new type added to the push list.

CREATE OR REPLACE FUNCTION public.notify_push_for_notifications()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'vault'
AS $function$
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
                  'group_invite_received',
                  'hottest_place_added');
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
$function$;


-- ── 4. Older lists and counts hide the new type ──────────────────────

CREATE OR REPLACE FUNCTION public.get_notifications_v5()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select *
    from public.get_notifications_v6_rows()
   where type not in ('hottest_place_added', 'booking_window_opening',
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
   where type not in ('hottest_place_added', 'invite_link_accepted', 'invite_link_join_request',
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
   where type not in ('hottest_place_added', 'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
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
   where type not in ('hottest_place_added', 'chapeau_received',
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
   where type not in ('hottest_place_added', 'group_invite_received', 'group_post_added',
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
    and n.type <> 'hottest_place_added';
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in ('hottest_place_added', 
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
     and type not in ('hottest_place_added', 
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
     and type not in ('hottest_place_added', 'followed_venue_event', 'birthday', 'booking_window_opening',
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
     and type not in ('hottest_place_added', 'birthday', 'booking_window_opening',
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
     and type not in ('hottest_place_added', 'booking_window_opening',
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
     and type not in ('hottest_place_added', 'invite_link_accepted', 'invite_link_join_request',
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
     and type not in ('hottest_place_added', 'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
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
     and type not in ('hottest_place_added', 'chapeau_received',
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
    and type not in ('hottest_place_added', 'group_invite_received', 'group_post_added',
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
    and type <> 'hottest_place_added';
$function$;


-- ── 5. The next build's pair ─────────────────────────────────────────

CREATE FUNCTION public.get_notifications_v11()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time without time zone, booking_timezone text, link_kind text, link_venue_name text, link_visited_on date, link_trip_id uuid, link_trip_title text, link_redemption_status text, link_became_friends boolean, link_visit_id uuid, tag_status text, tag_visit_id uuid, tag_entity_type text, tag_entity_id uuid, tag_venue_name text, tag_visited_on date, tag_copy_visit_id uuid, chapeau_count integer, chapeau_subject_name text, chapeau_entity_type text, group_id uuid, group_name text, group_member_status text, group_post_kind text, group_subject_name text, group_list_title text, hottest_restaurant_id uuid, hottest_restaurant_name text, hottest_restaurant_city text)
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
    gl.title,
    hr.id,
    hr.name,
    hc.name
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
  left join public.hottest_places hp
    on n.subject_type = 'hottest_place' and hp.id = n.subject_id
  left join public.restaurants hr on hr.id = hp.restaurant_id
  left join public.cities hc on hc.id = hr.city_id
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
    -- A hottest place whose restaurant has gone says nothing.
    and (n.type <> 'hottest_place_added' or hr.id is not null);
$function$;

revoke execute on function public.get_notifications_v11() from public, anon;
grant execute on function public.get_notifications_v11() to authenticated;

CREATE FUNCTION public.get_unread_notification_count_v11()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer
  from public.notifications
  where recipient_id = auth.uid() and is_read = false;
$function$;

revoke execute on function public.get_unread_notification_count_v11() from public, anon;
grant execute on function public.get_unread_notification_count_v11() to authenticated;

commit;
