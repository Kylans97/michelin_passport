-- Travel plans on member profiles, and restaurant tips for them.
--
-- Written 2026-11-30. The product owner, 2026-11-30: "En evt travelplans -
-- vakanties die geboekt zijn zodat je ziet waar iemand heen gaat en iemand
-- bv tips kan geven qua restaurants". Decided the same day:
--   * friends only: an accepted friend sees a member's travel plans, never
--     across a block. Not the About fields' wider rule (discoverable
--     members too): future dates and places say when someone is away from
--     home.
--   * opt in per trip: nothing shows until the member switches a trip on
--     ("Show on my profile"), and Edit profile has one on/off for all of
--     them (profiles.show_travel_plans, on by default, since every trip is
--     off until chosen).
--   * upcoming and ongoing trips: end date today or later. Only the dates
--     and the destinations (country, catalogue city) show. Never the
--     title, notes, plans or who else is on the trip.
--   * a friend can suggest a restaurant or hotel for a shown trip; the
--     member gets a notification (in-app and pushed, under the friends
--     push toggle) and sees the tips on the trip.
--
-- The same day, product owner: "En dat we op basis daarvan ook weer
-- betere tips geven van venues? Dat ons algoritme dat op kan pakken?"
-- Chosen: a friend's tip for one of your upcoming trips ranks first in
-- Explore "For you" (section 8).
--
-- Sharing is per person, not per trip: each traveller on a shared trip
-- (the owner, or an accepted member) decides for their own profile, in
-- planned_trip_profile_shares. planned_trips and planned_trip_members are
-- left unchanged, so the shipped build's reads and writes are untouched.
-- A share whose person has left the trip shows nothing (the read checks
-- membership every time); the row goes with the trip (on delete cascade).
--
-- Filename: after the highest migration in production and on any branch
-- at writing time (20261102260000, claude/editor-note-writers). First
-- written as 20261102230000, then 20261102250000, renamed each time
-- before any apply as siblings took numbers. It REQUIRES
-- 20261102240000_add_hottest_place_notifications.sql (applied to
-- production 2026-11-30): its notification readers are that migration's
-- definitions with trip_tip_received added, and get_notifications_v11
-- becomes the base of v12 here.
--
-- Old builds never see the new type: get_notifications_v5..v11 and every
-- get_unread_notification_count up to _v11 hide it. get_notifications_v12
-- and get_unread_notification_count_v12 are the next build's pair.
--
-- Every SECURITY DEFINER function created here has its execute revoked
-- from public and anon in this file (CLAUDE.md).

begin;

-- ── 1. The switch in Edit profile ───────────────────────────────────────

alter table public.profiles
  add column show_travel_plans boolean not null default true;

-- profiles carries column-level grants (20260918130000); RLS keeps this
-- to the member's own row.
grant select (show_travel_plans), update (show_travel_plans)
   on public.profiles to authenticated;

-- ── 2. Which trips a member shows ───────────────────────────────────────

create table public.planned_trip_profile_shares (
  trip_id    uuid not null references public.planned_trips(id) on delete cascade,
  user_id    uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (trip_id, user_id)
);

create index planned_trip_profile_shares_user_idx
  on public.planned_trip_profile_shares (user_id);

alter table public.planned_trip_profile_shares enable row level security;
revoke all on public.planned_trip_profile_shares from anon, authenticated;
grant select on public.planned_trip_profile_shares to authenticated;

-- Your own choices only; friends read through get_member_travel_plans.
create policy planned_trip_profile_shares_select
  on public.planned_trip_profile_shares
  for select to authenticated
  using (user_id = auth.uid());

-- Switch a trip on or off for your own profile. Only a traveller on the
-- trip (owner or accepted member) may switch it on.
create function public.set_trip_on_profile(p_trip_id uuid, p_show boolean)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Not authenticated' using errcode = '42501';
  end if;
  if p_show then
    if not public.is_trip_member(p_trip_id) then
      raise exception 'This trip is no longer available.' using errcode = 'P0002';
    end if;
    insert into public.planned_trip_profile_shares (trip_id, user_id)
    values (p_trip_id, v_uid)
    on conflict do nothing;
  else
    delete from public.planned_trip_profile_shares
     where trip_id = p_trip_id and user_id = v_uid;
  end if;
end;
$$;

revoke execute on function public.set_trip_on_profile(uuid, boolean) from public, anon;
grant execute on function public.set_trip_on_profile(uuid, boolean) to authenticated;

-- ── 3. Tips ─────────────────────────────────────────────────────────────

-- A friend's suggestion of a restaurant or hotel for one member's trip.
-- recipient_id is the member whose profile showed the trip: on a shared
-- trip, a tip goes to the traveller it was given to, not to everyone.
create table public.trip_tips (
  id           uuid primary key default gen_random_uuid(),
  trip_id      uuid not null references public.planned_trips(id) on delete cascade,
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  author_id    uuid not null references public.profiles(id) on delete cascade,
  entity_type  text not null check (entity_type in ('restaurant', 'hotel')),
  -- No foreign key, as everywhere entity_id is used (DATABASE_ARCHITECTURE
  -- section 4); suggest_trip_tip checks the venue exists.
  entity_id    uuid not null,
  note         text
    constraint trip_tips_note_length
    check (note is null or char_length(note) between 1 and 280),
  created_at   timestamptz not null default now(),
  constraint trip_tips_not_self check (author_id <> recipient_id),
  unique (trip_id, recipient_id, author_id, entity_type, entity_id)
);

create index trip_tips_recipient_idx on public.trip_tips (recipient_id, trip_id);
create index trip_tips_author_idx on public.trip_tips (author_id);

alter table public.trip_tips enable row level security;
revoke all on public.trip_tips from anon, authenticated;
grant select, delete on public.trip_tips to authenticated;

-- The member it was given to, and the friend who gave it. Writes go
-- through suggest_trip_tip; either side may remove it.
create policy trip_tips_select on public.trip_tips
  for select to authenticated
  using (recipient_id = auth.uid() or author_id = auth.uid());

create policy trip_tips_delete on public.trip_tips
  for delete to authenticated
  using (recipient_id = auth.uid() or author_id = auth.uid());

-- Reading a member's travel plans (needs trip_tips, so after it).

-- A member's shown trips that end today or later, soonest first, for the
-- member themselves and their accepted friends; nothing for anyone else.
-- "Today" is one day earlier than the server's date, so a trip ending
-- today somewhere behind UTC still comes back; the app drops what has
-- ended in the viewer's own calendar.
-- Destinations: [{country_code, country_name, city_id, city_name, start_date,
-- end_date}] in itinerary order; leg dates are null on a one-leg trip.
-- tips_from_me: how many tips the caller has already suggested for it.
create function public.get_member_travel_plans(p_user_id uuid)
returns table (
  trip_id uuid,
  start_date date,
  end_date date,
  destinations jsonb,
  tips_from_me integer
)
language sql
stable
security definer
set search_path = public
as $$
  select t.id, t.start_date, t.end_date,
         coalesce((
           select jsonb_agg(jsonb_build_object(
                    'country_code', d.country_code,
                    'country_name', co.name,
                    'city_id', d.city_id,
                    'city_name', c.name,
                    'start_date', d.start_date,
                    'end_date', d.end_date)
                  order by d.position)
             from public.planned_trip_destinations d
             left join public.countries co on co.country_code = d.country_code
             left join public.cities c on c.id = d.city_id
            where d.trip_id = t.id
         ), '[]'::jsonb),
         (select count(*)::integer from public.trip_tips tt
           where tt.trip_id = t.id and tt.recipient_id = p_user_id
             and tt.author_id = auth.uid())
    from public.planned_trip_profile_shares s
    join public.planned_trips t on t.id = s.trip_id
    join public.profiles p on p.id = s.user_id
   where auth.uid() is not null
     and s.user_id = p_user_id
     and p.show_travel_plans
     and t.end_date >= current_date - 1
     -- still on the trip
     and (t.user_id = s.user_id
          or exists (select 1 from public.planned_trip_members m
                      where m.trip_id = t.id and m.user_id = s.user_id
                        and m.status = 'accepted'))
     -- the member, or an accepted friend
     and (p_user_id = auth.uid()
          or (public.member_list_are_friends(p_user_id, auth.uid())
              and not public.member_list_blocked(p_user_id, auth.uid())))
   order by t.start_date, t.end_date, t.id;
$$;

-- Suggest a venue for a trip a friend shows on their profile. Returns the
-- tip's id; suggesting the same venue twice returns the first one and
-- notifies once.
create function public.suggest_trip_tip(
  p_trip_id uuid,
  p_member_id uuid,
  p_entity_type text,
  p_entity_id uuid,
  p_note text default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_note text := nullif(btrim(p_note), '');
  v_id uuid;
begin
  if v_uid is null then
    raise exception 'Not authenticated' using errcode = '42501';
  end if;
  if p_member_id = v_uid then
    raise exception 'You cannot suggest a place for your own trip.' using errcode = '42501';
  end if;
  -- The trip must be one get_member_travel_plans shows the caller.
  if not exists (select 1 from public.get_member_travel_plans(p_member_id) t
                  where t.trip_id = p_trip_id) then
    raise exception 'This trip is no longer shared.' using errcode = 'P0002';
  end if;
  if p_entity_type = 'restaurant' then
    if not exists (select 1 from public.restaurants where id = p_entity_id) then
      raise exception 'Unknown restaurant.' using errcode = 'P0002';
    end if;
  elsif p_entity_type = 'hotel' then
    if not exists (select 1 from public.hotels where id = p_entity_id) then
      raise exception 'Unknown hotel.' using errcode = 'P0002';
    end if;
  else
    raise exception 'A tip is a restaurant or a hotel.' using errcode = '22023';
  end if;

  select id into v_id from public.trip_tips
   where trip_id = p_trip_id and recipient_id = p_member_id
     and author_id = v_uid
     and entity_type = p_entity_type and entity_id = p_entity_id;
  if v_id is not null then
    return v_id;
  end if;

  if (select count(*) from public.trip_tips
       where trip_id = p_trip_id and recipient_id = p_member_id
         and author_id = v_uid) >= 10 then
    raise exception 'You can suggest up to 10 places for one trip.' using errcode = '54000';
  end if;

  insert into public.trip_tips
    (trip_id, recipient_id, author_id, entity_type, entity_id, note)
  values (p_trip_id, p_member_id, v_uid, p_entity_type, p_entity_id, v_note)
  returning id into v_id;

  insert into public.notifications (recipient_id, type, subject_type, subject_id)
  values (p_member_id, 'trip_tip_received', 'trip_tip', v_id);

  return v_id;
end;
$$;

revoke execute on function public.suggest_trip_tip(uuid, uuid, text, uuid, text) from public, anon;
grant execute on function public.suggest_trip_tip(uuid, uuid, text, uuid, text) to authenticated;

-- The tips you were given for one of your trips, newest first, with who
-- gave them. Never a blocked member's.
create function public.get_trip_tips(p_trip_id uuid)
returns table (
  id uuid,
  entity_type text,
  entity_id uuid,
  note text,
  created_at timestamptz,
  author_id uuid,
  author_username text,
  author_display_name text,
  author_avatar_url text
)
language sql
stable
security definer
set search_path = public
as $$
  select tt.id, tt.entity_type, tt.entity_id, tt.note, tt.created_at,
         a.id, a.username, a.display_name, a.avatar_url
    from public.trip_tips tt
    join public.profiles a on a.id = tt.author_id
   where auth.uid() is not null
     and tt.trip_id = p_trip_id
     and tt.recipient_id = auth.uid()
     and not public.member_list_blocked(tt.author_id, auth.uid())
   order by tt.created_at desc;
$$;

revoke execute on function public.get_trip_tips(uuid) from public, anon;
grant execute on function public.get_trip_tips(uuid) to authenticated;

-- A removed tip takes its notification with it.
create function public.trip_tips_drop_notification()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  delete from public.notifications
   where subject_type = 'trip_tip' and subject_id = old.id;
  return null;
end;
$$;

revoke execute on function public.trip_tips_drop_notification() from public, anon, authenticated;

create trigger trip_tips_drop_notification
  after delete on public.trip_tips
  for each row execute function public.trip_tips_drop_notification();

-- Created after trip_tips, which its body reads.
revoke execute on function public.get_member_travel_plans(uuid) from public, anon;
grant execute on function public.get_member_travel_plans(uuid) to authenticated;

-- ── 4. Type ────────────────────────────────────────────────────────────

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
      'hottest_place_added',
      -- to a member (pushed): a friend suggested a place for their trip
      'trip_tip_received'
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
      'hottest_place',
      'trip_tip'
    ));

-- ── 5. Push it ────────────────────────────────────────────────────────
-- Production's definition as 20261102240000 left it, with trip_tip_received added to the push list.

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
                  'hottest_place_added', 'trip_tip_received');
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

-- ── 6. Older lists and counts hide the new type (20261102240000's
--    definitions, trip_tip_received added) ──────────────────────

CREATE OR REPLACE FUNCTION public.get_notifications_v5()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select *
    from public.get_notifications_v6_rows()
   where type not in ('hottest_place_added', 'trip_tip_received', 'booking_window_opening',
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
   where type not in ('hottest_place_added', 'trip_tip_received', 'invite_link_accepted', 'invite_link_join_request',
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
   where type not in ('hottest_place_added', 'trip_tip_received', 'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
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
   where type not in ('hottest_place_added', 'trip_tip_received', 'chapeau_received',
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
   where type not in ('hottest_place_added', 'trip_tip_received', 'group_invite_received', 'group_post_added',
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
    and n.type not in ('hottest_place_added', 'trip_tip_received');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in ('hottest_place_added', 'trip_tip_received', 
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
     and type not in ('hottest_place_added', 'trip_tip_received', 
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
     and type not in ('hottest_place_added', 'trip_tip_received', 'followed_venue_event', 'birthday', 'booking_window_opening',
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
     and type not in ('hottest_place_added', 'trip_tip_received', 'birthday', 'booking_window_opening',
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
     and type not in ('hottest_place_added', 'trip_tip_received', 'booking_window_opening',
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
     and type not in ('hottest_place_added', 'trip_tip_received', 'invite_link_accepted', 'invite_link_join_request',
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
     and type not in ('hottest_place_added', 'trip_tip_received', 'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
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
     and type not in ('hottest_place_added', 'trip_tip_received', 'chapeau_received',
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
    and type not in ('hottest_place_added', 'trip_tip_received', 'group_invite_received', 'group_post_added',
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
    and type not in ('hottest_place_added', 'trip_tip_received');
$function$;

-- ── 7. The next build's pair ─────────────────────────────────────────
-- v11 becomes v12's base; v11 is then v12's base without the new type.

alter function public.get_notifications_v11() rename to get_notifications_v12_base;
revoke execute on function public.get_notifications_v12_base() from public, anon, authenticated;

create function public.get_notifications_v12()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time without time zone, booking_timezone text, link_kind text, link_venue_name text, link_visited_on date, link_trip_id uuid, link_trip_title text, link_redemption_status text, link_became_friends boolean, link_visit_id uuid, tag_status text, tag_visit_id uuid, tag_entity_type text, tag_entity_id uuid, tag_venue_name text, tag_visited_on date, tag_copy_visit_id uuid, chapeau_count integer, chapeau_subject_name text, chapeau_entity_type text, group_id uuid, group_name text, group_member_status text, group_post_kind text, group_subject_name text, group_list_title text, hottest_restaurant_id uuid, hottest_restaurant_name text, hottest_restaurant_city text, tip_id uuid, tip_entity_type text, tip_entity_id uuid, tip_venue_name text, tip_venue_city text, tip_trip_id uuid, tip_trip_title text)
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
    coalesce(b.other_user_id, ta.id),
    coalesce(b.other_username, ta.username),
    coalesce(b.other_display_name, ta.display_name),
    coalesce(b.other_avatar_url, ta.avatar_url),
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
    tt.id,
    tt.entity_type,
    tt.entity_id,
    coalesce(tr.name, th.name),
    coalesce(trc.name, thc.name),
    tt.trip_id,
    tp.title
  from public.get_notifications_v12_base() b
  left join public.trip_tips tt
    on b.subject_type = 'trip_tip' and tt.id = b.subject_id
  left join public.profiles ta
    on b.type = 'trip_tip_received' and ta.id = tt.author_id
  left join public.planned_trips tp on tp.id = tt.trip_id
  left join public.restaurants tr
    on tt.entity_type = 'restaurant' and tr.id = tt.entity_id
  left join public.cities trc on trc.id = tr.city_id
  left join public.hotels th
    on tt.entity_type = 'hotel' and th.id = tt.entity_id
  left join public.cities thc on thc.id = th.city_id
  -- A tip that was removed, or is from a member now blocked, says nothing.
  where b.type <> 'trip_tip_received'
     or (tt.id is not null
         and not public.member_list_blocked(tt.author_id, auth.uid()));
$function$;

revoke execute on function public.get_notifications_v12() from public, anon;
grant execute on function public.get_notifications_v12() to authenticated;

create function public.get_notifications_v11()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time without time zone, booking_timezone text, link_kind text, link_venue_name text, link_visited_on date, link_trip_id uuid, link_trip_title text, link_redemption_status text, link_became_friends boolean, link_visit_id uuid, tag_status text, tag_visit_id uuid, tag_entity_type text, tag_entity_id uuid, tag_venue_name text, tag_visited_on date, tag_copy_visit_id uuid, chapeau_count integer, chapeau_subject_name text, chapeau_entity_type text, group_id uuid, group_name text, group_member_status text, group_post_kind text, group_subject_name text, group_list_title text, hottest_restaurant_id uuid, hottest_restaurant_name text, hottest_restaurant_city text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select *
    from public.get_notifications_v12_base()
   where type <> 'trip_tip_received';
$function$;

revoke execute on function public.get_notifications_v11() from public, anon;
grant execute on function public.get_notifications_v11() to authenticated;

alter function public.get_unread_notification_count_v11() rename to get_unread_notification_count_v12;

create function public.get_unread_notification_count_v11()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer
  from public.notifications
  where recipient_id = auth.uid() and is_read = false
    and type <> 'trip_tip_received';
$function$;

revoke execute on function public.get_unread_notification_count_v11() from public, anon;
grant execute on function public.get_unread_notification_count_v11() to authenticated;

-- ── 8. Explore "For you": friends' tips first ─────────────────────────
-- Product owner, 2026-11-30: "En dat we op basis daarvan ook weer betere
-- tips geven van venues? Dat ons algoritme dat op kan pakken?" Explore
-- already ranks the member's own upcoming trip destinations first
-- (20261101950000). Chosen the same day: a place a friend suggested for
-- one of the member's upcoming trips ranks above everything else, with
-- the reason 'trip_tip' and the friend's name as reason_ref (shipped
-- builds show no line for a reason they don't know). Friends' own
-- favourites in the destination were offered and not chosen.
--
-- The For you functions stay SECURITY INVOKER: they read the member's own
-- tips through this helper, which is SECURITY DEFINER only to give the
-- friend's display name (profiles is own row only). It returns the
-- caller's own tips, for upcoming trips they are on (owner or accepted),
-- never a blocked member's.

create function public.my_upcoming_trip_tips()
returns table (
  entity_type text,
  entity_id uuid,
  author_name text,
  start_date date
)
language sql
stable
security definer
set search_path = public
as $$
  select tt.entity_type, tt.entity_id,
         coalesce(nullif(btrim(a.display_name), ''), a.username, 'A friend'),
         t.start_date
    from public.trip_tips tt
    join public.planned_trips t on t.id = tt.trip_id
    join public.profiles a on a.id = tt.author_id
   where auth.uid() is not null
     and tt.recipient_id = auth.uid()
     and t.end_date >= current_date
     and t.start_date <= current_date + 365
     and (t.user_id = auth.uid()
          or exists (select 1 from public.planned_trip_members m
                      where m.trip_id = t.id and m.user_id = auth.uid()
                        and m.status = 'accepted'))
     and not public.member_list_blocked(tt.author_id, auth.uid());
$$;

revoke execute on function public.my_upcoming_trip_tips() from public, anon;
grant execute on function public.my_upcoming_trip_tips() to authenticated;

-- get_explore_for_you_restaurants: 20261102210000's definition, with the
-- tips CTE, its join, +200 and the 'trip_tip' reason added. Nothing
-- else changed.
create or replace function public.get_explore_for_you_restaurants(
  p_limit integer default 8,
  p_candidates uuid[] default null
)
returns table (
  restaurant_id uuid,
  score numeric,
  reason text,
  reason_ref text,
  reason_date date
)
language sql
stable
security invoker
set search_path = ''
as $$
  with me as (
    select auth.uid() as id
  ),
  families as (
    select e.restaurant_id, array_agg(distinct f.slug) as slugs
    from public.restaurant_cuisines_effective e
    join public.cuisines c on c.id = e.cuisine_id
    join public.cuisine_families f on f.id = c.family_id
    group by e.restaurant_id
  ),
  my_visits as (
    select v.entity_type, v.entity_id, v.rating, coalesce(r.country_code, h.country_code) as country_code
    from public.visits v
    left join public.restaurants r on v.entity_type = 'restaurant' and r.id = v.entity_id
    left join public.hotels h on v.entity_type = 'hotel' and h.id = v.entity_id
    where v.user_id = (select id from me)
  ),
  home as (
    select country_code, n, sum(n) over () as total
    from (
      select country_code, count(*) as n
      from my_visits where country_code is not null
      group by country_code
    ) c
    order by n desc, country_code
    limit 1
  ),
  -- The home country the member gave in Edit profile (private, never
  -- shown): with fewer than three visits it stands in for the one their
  -- visits would show, so a new member sees places close to home.
  stated as (
    select p.home_country_code as code
    from public.profiles p where p.id = (select id from me)
  ),
  habit as (
    select case when h.total >= 3 or s.code is null then h.country_code
                else s.code end as home_country,
           case when h.total >= 3 then (h.total - h.n)::numeric / h.total < 0.25
                else s.code is not null end as stays_home
    from (select 1) one
    left join home h on true
    left join stated s on true
    where h.country_code is not null or s.code is not null
  ),
  return_countries as (
    select mv.country_code
    from my_visits mv, habit
    where mv.country_code <> habit.home_country and not habit.stays_home
    group by mv.country_code
    having count(*) >= 2
  ),
  saved as (
    select w.entity_id from public.wishlist w
    where w.user_id = (select id from me) and w.entity_type = 'restaurant'
  ),
  followed as (
    select f.restaurant_id as entity_id from public.follows_restaurants f
    where f.user_id = (select id from me)
  ),
  taste as (
    select slug, sum(w) as weight
    from (
      select unnest(fa.slugs) as slug,
             case when mv.rating >= 8.5 then 2 else 1 end as w
      from my_visits mv
      join families fa on fa.restaurant_id = mv.entity_id
      where mv.entity_type = 'restaurant'
      union all
      select unnest(fa.slugs), 1
      from families fa
      where fa.restaurant_id in (select entity_id from saved union select entity_id from followed)
    ) s
    group by slug
    having sum(w) >= 2
  ),
  loved as (
    select distinct on (slug) slug, name
    from (
      select unnest(fa.slugs) as slug, r.name, mv.rating
      from my_visits mv
      join public.restaurants r on r.id = mv.entity_id
      join families fa on fa.restaurant_id = mv.entity_id
      where mv.entity_type = 'restaurant' and mv.rating >= 8.5
    ) l
    order by slug, rating desc, name
  ),
  trips as (
    select t.id, t.country_code as trip_country, t.start_date, t.end_date
    from public.planned_trips t
    where t.end_date >= current_date
      and t.start_date <= current_date + 365
      and (
        t.user_id = (select id from me)
        or exists (
          select 1 from public.planned_trip_members m
          where m.trip_id = t.id and m.user_id = (select id from me)
            and m.status = 'accepted'
        )
      )
  ),
  trip_places as (
    select coalesce(d.country_code, t.trip_country) as country_code,
           d.city_id,
           coalesce(d.start_date, t.start_date) as start_date
    from trips t
    left join public.planned_trip_destinations d on d.trip_id = t.id
    where coalesce(d.end_date, t.end_date) >= current_date
  ),
  trip_cities as (
    select city_id, min(start_date) as start_date
    from trip_places where city_id is not null group by city_id
  ),
  trip_countries as (
    select country_code, min(start_date) as start_date
    from trip_places group by country_code
  ),
  -- Places friends suggested for the member's upcoming trips
  -- (20261102270000): first of all, with the friend's name.
  tips as (
    select t.entity_id, min(t.author_name) as author_name, min(t.start_date) as start_date
    from public.my_upcoming_trip_tips() t
    where t.entity_type = 'restaurant'
    group by t.entity_id
  ),
  interests as (
    select coalesce('fine_dining' = any (p.interests), false) as fine_dining
    from public.profiles p where p.id = (select id from me)
  ),
  -- About you interests that name a kind of cooking (20261102210000).
  interest_families as (
    select distinct m.slug
    from public.profiles p
    cross join lateral unnest(p.interests) as i(key)
    join (values ('creative', 'modern-creative'),
                 ('farm_to_table', 'seasonal-farm'),
                 ('organic_food', 'seasonal-farm')) as m(key, slug)
      on m.key = i.key
    where p.id = (select id from me)
  ),
  w50b as (
    select w.restaurant_id, w.rank
    from public.worlds_50_best w
    where w.year = (select max(year) from public.worlds_50_best where rank is not null)
  ),
  candidates as (
    select r.id, r.name, r.city_id, r.country_code,
           coalesce(fa.slugs, '{}') as slugs,
           coalesce(r.michelin_stars, 0) as stars,
           wb.rank as worlds_50_best_rank
    from public.restaurants r
    left join families fa on fa.restaurant_id = r.id
    left join w50b wb on wb.restaurant_id = r.id
    where r.status = 'open'
      and not (r.ends_on is not null and r.ends_on < current_date)
      and (p_candidates is null or r.id = any (p_candidates))
      and (
        p_candidates is not null
        or (
          r.id not in (select entity_id from my_visits where entity_type = 'restaurant')
          and r.id not in (select entity_id from saved)
        )
      )
  ),
  scored as (
    select
      c.id, c.name, c.city_id, c.country_code, c.stars, c.worlds_50_best_rank,
      tp.author_name as tip_author,
      tp.start_date as tip_date,
      tci.start_date as trip_city_date,
      tco.start_date as trip_country_date,
      lv.name as loved_name,
      ts.slug as taste_slug,
      ts.weight as taste_weight,
      itf.slug as interest_slug,
      coalesce((select h.stays_home and c.country_code = h.home_country from habit h), false) as at_home,
      (c.country_code in (select country_code from return_countries)) as return_country
    from candidates c
    left join tips tp on tp.entity_id = c.id
    left join trip_cities tci on tci.city_id = c.city_id
    left join trip_countries tco on tco.country_code = c.country_code
    left join lateral (
      select l.name from loved l
      where l.slug = any (c.slugs) and l.name <> c.name
      order by l.name limit 1
    ) lv on true
    left join lateral (
      select t.slug, t.weight from taste t
      where t.slug = any (c.slugs)
      order by t.weight desc, t.slug limit 1
    ) ts on true
    left join lateral (
      select f.slug from interest_families f
      where f.slug = any (c.slugs)
      order by f.slug limit 1
    ) itf on true
  ),
  ranked as (
    select
      s.id,
      (case when s.tip_author is not null then 200 else 0 end
       + case when s.trip_city_date is not null then 100
            when s.trip_country_date is not null then 40 else 0 end
       + case when s.loved_name is not null then 15 else 0 end
       + 8 * least(coalesce(s.taste_weight, 0), 3)
       + case when s.interest_slug is not null then 12 else 0 end
       + case when s.at_home then 20 else 0 end
       + case when s.return_country then 12 else 0 end
      )::numeric as personal,
      (s.stars * (case when (select fine_dining from interests) then 5 else 3 end)
       + case when s.worlds_50_best_rank is not null then 4 else 0 end)::numeric as quality,
      case
        when s.tip_author is not null then 'trip_tip'
        when s.trip_city_date is not null then 'trip_city'
        when s.trip_country_date is not null then 'trip_country'
        when s.loved_name is not null then 'loved'
        when s.taste_slug is not null then 'cuisine'
        when s.interest_slug is not null then 'interest'
        when s.at_home then 'home'
        when s.return_country then 'country'
      end as reason,
      case
        when s.tip_author is not null then s.tip_author
        when s.trip_city_date is not null then (
          select ci.name from public.cities ci where ci.id = s.city_id)
        when s.trip_country_date is not null then s.country_code
        when s.loved_name is not null then s.loved_name
        when s.taste_slug is not null then (
          select cf.name from public.cuisine_families cf where cf.slug = s.taste_slug)
        when s.interest_slug is not null then (
          select cf.name from public.cuisine_families cf where cf.slug = s.interest_slug)
        when s.at_home or s.return_country then s.country_code
      end as reason_ref,
      coalesce(s.tip_date, s.trip_city_date, s.trip_country_date) as reason_date,
      s.name
    from scored s
  )
  select r.id, r.personal + r.quality, r.reason, r.reason_ref, r.reason_date
  from ranked r
  where (select id from me) is not null
    and (p_candidates is not null or r.personal > 0)
  order by r.personal + r.quality desc, r.name, r.id
  limit case when p_candidates is null
             then greatest(0, least(coalesce(p_limit, 8), 24))
             else 50 end
$$;

revoke execute on function public.get_explore_for_you_restaurants(integer, uuid[]) from public, anon;
grant execute on function public.get_explore_for_you_restaurants(integer, uuid[]) to authenticated;

-- get_explore_for_you_hotels: 20261101950000's definition (never changed
-- since), with the same additions.
create or replace function public.get_explore_for_you_hotels(
  p_limit integer default 8,
  p_candidates uuid[] default null
)
returns table (
  hotel_id uuid,
  score numeric,
  reason text,
  reason_ref text,
  reason_date date
)
language sql
stable
security invoker
set search_path = ''
as $$
  with me as (
    select auth.uid() as id
  ),
  my_visits as (
    select v.entity_type, v.entity_id, coalesce(r.country_code, h.country_code) as country_code
    from public.visits v
    left join public.restaurants r on v.entity_type = 'restaurant' and r.id = v.entity_id
    left join public.hotels h on v.entity_type = 'hotel' and h.id = v.entity_id
    where v.user_id = (select id from me)
  ),
  home as (
    select country_code, n, sum(n) over () as total
    from (
      select country_code, count(*) as n
      from my_visits where country_code is not null
      group by country_code
    ) c
    order by n desc, country_code
    limit 1
  ),
  habit as (
    select h.country_code as home_country,
           (h.total >= 3 and (h.total - h.n)::numeric / h.total < 0.25) as stays_home
    from home h
  ),
  return_countries as (
    select mv.country_code
    from my_visits mv, habit
    where mv.country_code <> habit.home_country and not habit.stays_home
    group by mv.country_code
    having count(*) >= 2
  ),
  saved as (
    select w.entity_id from public.wishlist w
    where w.user_id = (select id from me) and w.entity_type = 'hotel'
  ),
  trips as (
    select t.id, t.country_code as trip_country, t.start_date, t.end_date
    from public.planned_trips t
    where t.end_date >= current_date
      and t.start_date <= current_date + 365
      and (
        t.user_id = (select id from me)
        or exists (
          select 1 from public.planned_trip_members m
          where m.trip_id = t.id and m.user_id = (select id from me)
            and m.status = 'accepted'
        )
      )
  ),
  trip_places as (
    select coalesce(d.country_code, t.trip_country) as country_code,
           d.city_id,
           coalesce(d.start_date, t.start_date) as start_date
    from trips t
    left join public.planned_trip_destinations d on d.trip_id = t.id
    where coalesce(d.end_date, t.end_date) >= current_date
  ),
  -- Places friends suggested for the member's upcoming trips
  -- (20261102270000): first of all, with the friend's name.
  tips as (
    select t.entity_id, min(t.author_name) as author_name, min(t.start_date) as start_date
    from public.my_upcoming_trip_tips() t
    where t.entity_type = 'hotel'
    group by t.entity_id
  ),
  candidates as (
    select hf.id, hf.name, hf.city_id, hf.country_code, coalesce(hf.michelin_keys, 0) as keys
    from public.hotels_full hf
    where hf.status = 'open'
      and not coalesce(hf.is_expired, false)
      and (p_candidates is null or hf.id = any (p_candidates))
      and (
        p_candidates is not null
        or (
          hf.id not in (select entity_id from my_visits where entity_type = 'hotel')
          and hf.id not in (select entity_id from saved)
        )
      )
  ),
  scored as (
    select
      c.id, c.name, c.country_code, c.keys,
      (select tp.author_name from tips tp where tp.entity_id = c.id) as tip_author,
      (select tp.start_date from tips tp where tp.entity_id = c.id) as tip_date,
      (select min(tp.start_date) from trip_places tp where tp.city_id = c.city_id) as trip_city_date,
      (select min(tp.start_date) from trip_places tp
        where tp.country_code = c.country_code) as trip_country_date,
      (select h.stays_home and c.country_code = h.home_country from habit h) as at_home,
      (c.country_code in (select country_code from return_countries)) as return_country
    from candidates c
  ),
  ranked as (
    select
      s.id, s.name,
      (case when s.tip_author is not null then 200 else 0 end
       + case when s.trip_city_date is not null then 100
            when s.trip_country_date is not null then 40 else 0 end
       + case when s.at_home then 20 else 0 end
       + case when s.return_country then 12 else 0 end)::numeric as personal,
      (s.keys * 4)::numeric as quality,
      case
        when s.tip_author is not null then 'trip_tip'
        when s.trip_city_date is not null then 'trip_city'
        when s.trip_country_date is not null then 'trip_country'
        when s.at_home then 'home'
        when s.return_country then 'country'
      end as reason,
      case
        when s.tip_author is not null then s.tip_author
        when s.trip_city_date is not null then (
          select ci.name from public.hotels h join public.cities ci on ci.id = h.city_id
          where h.id = s.id)
        when s.trip_country_date is not null or s.at_home or s.return_country
          then s.country_code
      end as reason_ref,
      coalesce(s.tip_date, s.trip_city_date, s.trip_country_date) as reason_date
    from scored s
  )
  select r.id, r.personal + r.quality, r.reason, r.reason_ref, r.reason_date
  from ranked r
  where (select id from me) is not null
    and (p_candidates is not null or r.personal > 0)
  order by r.personal + r.quality desc, r.name, r.id
  limit case when p_candidates is null
             then greatest(0, least(coalesce(p_limit, 8), 24))
             else 50 end
$$;

revoke execute on function public.get_explore_for_you_hotels(integer, uuid[]) from public, anon;
grant execute on function public.get_explore_for_you_hotels(integer, uuid[]) to authenticated;

commit;
