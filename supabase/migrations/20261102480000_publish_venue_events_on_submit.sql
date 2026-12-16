-- Venue events go live on submission; an admin checks them afterwards.
--
-- Written 2026-12-16. The product owner: "wanneer een venue geclaimd is
-- het proces voor het plaatsen van events makkelijker willen maken. Dat
-- het gelijk geplaatst wordt, dat ik een melding krijg voor een check en
-- als het niet goed is dat kan laten weten bij de venue", and, on the
-- proposal (docs/Architecture/VENUE_EVENTS_INSTANT_PUBLISH_PLAN.md),
-- "Yes, write it".
--
-- Until now submit_venue_event inserted a venue's event as 'submitted'
-- and nobody saw it until admin_approve_event published it. Now:
--
-- 1. submit_venue_event inserts it as 'published', with reviewed_at null.
--    Everything else is unchanged: only an active manager of the host
--    venue (is_active_venue_manager), every rule in validate_venue_event
--    (types, tags, the one-year window, no invented times), and the admin
--    email through notify_admin_of_venue_event, which is the "melding".
--    Followers of the venue hear about it at once, through the existing
--    fan-out on the host link (approved_at defaults to now()); before,
--    they heard on approval.
-- 2. get_review_queue keeps such an event in the queue, as kind
--    'venue_event' like before, until it is checked: published,
--    submitted_by set, reviewed_at null, not cancelled. On 2026-12-16
--    production had no event with submitted_by set (read-only check), so
--    this adds no row today.
-- 3. admin_approve_event on such an event marks it checked (reviewed_at,
--    reviewed_by) and tells nobody: the venue's event is already live. On
--    a 'submitted' event it publishes, as before. So an admin on the
--    shipped build checks a live event with the button it already has.
-- 4. Not changed: admin_reject_event already takes a live event offline
--    with a note the venue sees (event_rejected). A rejected event the
--    venue edits goes back to 'submitted' in update_venue_event, so after
--    a rejection the next version waits for review again. Edits to a live
--    event still go live at once and are recorded in event_edits.
--
-- No new notification type, so no reader function changes.
--
-- Filename: after the highest migration in production and on every branch
-- at writing time (20261102470000). Not yet applied.
--
-- Every SECURITY DEFINER function here keeps its own revoke from public,
-- anon in this file (CLAUDE.md).

begin;

-- ── 1. Live on submission ──────────────────────────────────────────────
-- Production's definition (pg_get_functiondef, 2026-12-16), with only the
-- moderation_status of the insert changed.

CREATE OR REPLACE FUNCTION public.submit_venue_event(p_venue_type text, p_venue_id uuid, p_name text, p_description text, p_event_type text, p_start_date date, p_timezone text, p_at_venue boolean, p_end_date date DEFAULT NULL::date, p_start_time time without time zone DEFAULT NULL::time without time zone, p_end_time time without time zone DEFAULT NULL::time without time zone, p_tag_slugs text[] DEFAULT '{}'::text[], p_venue_name text DEFAULT NULL::text, p_address text DEFAULT NULL::text, p_city text DEFAULT NULL::text, p_country_code text DEFAULT NULL::text, p_latitude double precision DEFAULT NULL::double precision, p_longitude double precision DEFAULT NULL::double precision, p_ticket_url text DEFAULT NULL::text, p_admission_type text DEFAULT 'unknown'::text, p_admission_note text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_id uuid;
  v_end_date date := coalesce(p_end_date, p_start_date);
  v_venue_name text := p_venue_name;
  v_address text := p_address;
  v_city text := p_city;
  v_country text := p_country_code;
  v_lat double precision := p_latitude;
  v_lng double precision := p_longitude;
begin
  if auth.uid() is null
     or p_venue_type not in ('restaurant', 'hotel', 'private_chef')
     or not public.is_active_venue_manager(p_venue_type, p_venue_id) then
    raise exception 'You don''t manage this venue.';
  end if;

  if coalesce(p_at_venue, false) then
    if p_venue_type = 'restaurant' then
      select v.name, v.address, v.city_name, v.country_code, v.latitude, v.longitude
        into v_venue_name, v_address, v_city, v_country, v_lat, v_lng
        from public.restaurants_full v where v.id = p_venue_id;
    elsif p_venue_type = 'hotel' then
      select v.name, v.address, v.city_name, v.country_code, v.latitude, v.longitude
        into v_venue_name, v_address, v_city, v_country, v_lat, v_lng
        from public.hotels_full v where v.id = p_venue_id;
    else
      raise exception 'A private chef sets the location on the map.';
    end if;
    if v_lat is null or v_lng is null then
      raise exception 'This venue has no location yet. Set it on the map.';
    end if;
  end if;

  perform public.validate_venue_event(
    p_name, p_description, p_event_type, p_tag_slugs,
    p_start_date, v_end_date, p_start_time, p_end_time, p_timezone,
    v_country, v_city, v_venue_name, v_address, v_lat, v_lng,
    p_ticket_url, p_admission_type, p_admission_note, null
  );

  insert into public.events (
    name, description, event_type,
    start_date, end_date, start_time, end_time, start_at, end_at, timezone,
    venue_name, address, city, country_code, latitude, longitude,
    ticket_url, admission_type, admission_note,
    moderation_status, submitted_by, submitted_at
  ) values (
    trim(p_name), trim(p_description), p_event_type,
    p_start_date, v_end_date, p_start_time, p_end_time,
    public.venue_event_instant(p_start_date, p_start_time, p_timezone, false),
    public.venue_event_instant(v_end_date, p_end_time, p_timezone, true),
    p_timezone,
    trim(v_venue_name), nullif(trim(v_address), ''), trim(v_city), v_country, v_lat, v_lng,
    p_ticket_url, coalesce(p_admission_type, 'unknown'), nullif(trim(p_admission_note), ''),
    -- Live at once (2026-12-16); was 'submitted'. reviewed_at stays null
    -- until an admin has checked it, which keeps it in the review queue.
    'published', auth.uid(), now()
  )
  returning id into v_id;

  if p_venue_type = 'restaurant' then
    insert into public.event_restaurants (event_id, restaurant_id, is_host, is_venue)
    values (v_id, p_venue_id, true, coalesce(p_at_venue, false));
  elsif p_venue_type = 'hotel' then
    insert into public.event_hotels (event_id, hotel_id, is_host, is_venue)
    values (v_id, p_venue_id, true, coalesce(p_at_venue, false));
  else
    insert into public.event_chefs (event_id, chef_id, is_host, is_venue)
    values (v_id, p_venue_id, true, false);
  end if;

  insert into public.event_tag_assignments (event_id, tag_id)
  select v_id, t.id from public.event_tags t
   where t.slug = any (coalesce(p_tag_slugs, '{}'));

  perform public.notify_admin_of_venue_event(v_id);
  return v_id;
end;
$function$;

revoke execute on function public.submit_venue_event(text, uuid, text, text, text, date, text, boolean, date, time without time zone, time without time zone, text[], text, text, text, text, double precision, double precision, text, text, text) from public, anon;
grant execute on function public.submit_venue_event(text, uuid, text, text, text, date, text, boolean, date, time without time zone, time without time zone, text[], text, text, text, text, double precision, double precision, text, text, text) to authenticated;

-- ── 2. The queue keeps it until it is checked ───────────────────────────
-- Production's definition (pg_get_functiondef, 2026-12-16), with only the
-- venue_event filter widened.

CREATE OR REPLACE FUNCTION public.get_review_queue()
 RETURNS TABLE(kind text, item_id uuid, venue_type text, venue_id uuid, venue_name text, venue_city text, submitted_by uuid, submitter_label text, submitted_at timestamp with time zone, claim_role text, claim_business_email text, claim_phone text, claim_notes text, about_text text, photo_storage_path text, photo_replaces_photo_id uuid, photo_duplicate_of uuid, photo_focus_x numeric, photo_focus_y numeric, photo_zoom numeric, event_id uuid, event_name text, event_start_date date, event_changes jsonb, team_role text, team_name text, team_bio text, team_photo_path text, team_remove_photo boolean, instagram_handle text, contact_field text, contact_old_value text, contact_new_value text, report_content_type text, report_content_id uuid, report_reason text, report_details text, missing_subject_type text, missing_name text, missing_city text, missing_message text, missing_works_here boolean, missing_reporter_role text, missing_reporter_contact text, dish_name text, dish_story text, dish_home_version text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not public.is_admin() then
    raise exception 'Not an admin';
  end if;
  return query
  with items as (
    select 'venue_claim'::text as kind, c.id as item_id, 'restaurant'::text as venue_type,
           c.restaurant_id as venue_id, c.user_id, c.requested_at as at,
           c.role, c.business_email, c.phone, c.notes,
           null::text as about_text, null::text as storage_path, null::uuid as replaces,
           null::uuid as dup, null::numeric as fx, null::numeric as fy, null::numeric as z,
           null::uuid as ev_id, null::jsonb as changes,
           null::text as t_role, null::text as t_name, null::text as t_bio,
           null::text as t_photo, null::boolean as t_remove_photo, null::text as ig_handle,
           null::text as c_field, null::text as c_old, null::text as c_new,
           null::text as r_type, null::uuid as r_id, null::text as r_reason, null::text as r_details,
           null::text as m_type, null::text as m_name, null::text as m_city, null::text as m_message,
           null::boolean as m_works_here, null::text as m_role, null::text as m_contact,
           null::text as d_name, null::text as d_story, null::text as d_home
      from public.claims_restaurants c where c.status = 'pending'
    union all
    select 'venue_claim', c.id, 'hotel', c.hotel_id, c.user_id, c.requested_at,
           c.role, c.business_email, c.phone, c.notes,
           null, null, null, null, null, null, null, null, null,
           null, null, null, null, null, null,
           null, null, null, null, null, null, null,
           null, null, null, null, null, null, null,
           null, null, null
      from public.claims_hotels c where c.status = 'pending'
    union all
    select 'venue_claim', c.id, 'private_chef', c.private_chef_id, c.user_id, c.requested_at,
           c.role, c.business_email, c.phone, c.notes,
           null, null, null, null, null, null, null, null, null,
           null, null, null, null, null, null,
           null, null, null, null, null, null, null,
           null, null, null, null, null, null, null,
           null, null, null
      from public.claims_private_chefs c where c.status = 'pending'
    union all
    select 'venue_claim', c.id, 'vineyard', c.vineyard_id, c.user_id, c.requested_at,
           c.role, c.business_email, c.phone, c.notes,
           null, null, null, null, null, null, null, null, null,
           null, null, null, null, null, null,
           null, null, null, null, null, null, null,
           null, null, null, null, null, null, null,
           null, null, null
      from public.claims_vineyards c where c.status = 'pending'
    union all
    select 'venue_about', s.id, s.venue_type, s.venue_id, s.user_id, s.submitted_at,
           null, null, null, null,
           s.about_text, null, null, null, null, null, null, null, null,
           null, null, null, null, null, null,
           null, null, null, null, null, null, null,
           null, null, null, null, null, null, null,
           null, null, null
      from public.venue_about_submissions s where s.status = 'pending'
    union all
    select 'venue_photo', s.id, s.venue_type, s.venue_id, s.user_id, s.submitted_at,
           null, null, null, null,
           null, s.storage_path, s.replaces_photo_id, s.duplicate_of_submission_id,
           s.focus_x, s.focus_y, s.zoom, null, null,
           null, null, null, null, null, null,
           null, null, null, null, null, null, null,
           null, null, null, null, null, null, null,
           null, null, null
      from public.venue_photo_submissions s where s.status = 'pending'
    union all
    select 'venue_event', e.id, h.venue_type, h.venue_id, e.submitted_by,
           coalesce(e.submitted_at, e.created_at),
           null, null, null, null,
           null, null, null, null, null, null, null, e.id, null,
           null, null, null, null, null, null,
           null, null, null, null, null, null, null,
           null, null, null, null, null, null, null,
           null, null, null
      from public.events e
      left join lateral public.event_host_venue(e.id) h on true
     where e.cancelled_at is null
       and (e.moderation_status = 'submitted'
            -- A venue's event that went live on submission and has not
            -- been checked yet (2026-12-16).
            or (e.moderation_status = 'published'
                and e.submitted_by is not null
                and e.reviewed_at is null))
    union all
    select 'venue_event_edit', x.id, h.venue_type, h.venue_id, x.edited_by, x.edited_at,
           null, null, null, null,
           null, null, null, null, null, null, null, x.event_id, x.changes,
           null, null, null, null, null, null,
           null, null, null, null, null, null, null,
           null, null, null, null, null, null, null,
           null, null, null
      from public.event_edits x
      left join lateral public.event_host_venue(x.event_id) h on true
     where x.seen_at is null
    union all
    select 'venue_team', t.id, t.venue_type, t.venue_id, t.user_id, t.submitted_at,
           null, null, null, null,
           null, null, null, null, null, null, null, null, null,
           t.role, t.name, t.bio, t.photo_path, t.remove_photo, null,
           null, null, null, null, null, null, null,
           null, null, null, null, null, null, null,
           null, null, null
      from public.venue_team_submissions t
     where t.status = 'pending' and t.removed_at is null
    union all
    select 'venue_instagram', g.id, g.venue_type, g.venue_id, g.user_id, g.submitted_at,
           null, null, null, null,
           null, null, null, null, null, null, null, null, null,
           null, null, null, null, null, g.handle,
           null, null, null, null, null, null, null,
           null, null, null, null, null, null, null,
           null, null, null
      from public.venue_instagram_submissions g
     where g.status = 'pending' and g.removed_at is null
    union all
    select 'venue_contact_edit', k.id, k.venue_type, k.venue_id, k.edited_by, k.edited_at,
           null, null, null, null,
           null, null, null, null, null, null, null, null, null,
           null, null, null, null, null, null,
           k.field, k.old_value, k.new_value, null, null, null, null,
           null, null, null, null, null, null, null,
           null, null, null
      from public.venue_contact_edits k
     where k.seen_at is null
    union all
    -- The venue a reported event is hosted by, so the queue row names it.
    select 'content_report', cr.id,
           case when cr.content_type = 'event' then h.venue_type end,
           case when cr.content_type = 'event' then h.venue_id end,
           cr.reporter_id, cr.created_at,
           null, null, null, null,
           null, null, null, null, null, null, null,
           case when cr.content_type = 'event' then cr.content_id end, null,
           null, null, null, null, null, null,
           null, null, null, cr.content_type, cr.content_id, cr.reason, cr.details,
           null, null, null, null, null, null, null,
           null, null, null
      from public.content_reports cr
      left join lateral (
        select hv.venue_type, hv.venue_id from public.event_host_venue(cr.content_id) hv
         where cr.content_type = 'event'
      ) h on true
     where cr.status = 'open'
    union all
    select 'missing_listing', m.id, null, null, m.reporter_id, m.created_at,
           null, null, null, null,
           null, null, null, null, null, null, null, null, null,
           null, null, null, null, null, null,
           null, null, null, null, null, null, null,
           m.subject_type, m.name, m.city, m.message, m.works_here, m.reporter_role, m.reporter_contact,
           null, null, null
      from public.missing_listing_reports m
     where m.handled_at is null
       and not exists (select 1 from public.restaurants r where r.missing_listing_report_id = m.id)
       and not exists (select 1 from public.hotels ho where ho.missing_listing_report_id = m.id)
       and not exists (select 1 from public.events ev2 where ev2.missing_listing_report_id = m.id)
    union all
    select 'venue_signature_dish', d.id, d.venue_type, d.venue_id, d.user_id, d.submitted_at,
           null, null, null, null,
           null, null, null, null, null, null, null, null, null,
           null, null, null, null, null, null,
           null, null, null, null, null, null, null,
           null, null, null, null, null, null, null,
           d.dish_name, d.story, d.home_version
      from public.venue_signature_dish_submissions d
     where d.status = 'pending' and d.removed_at is null
  )
  select i.kind, i.item_id, i.venue_type, i.venue_id,
         coalesce(r.name, h.name, pc.display_name, vy.name) as venue_name,
         coalesce(rc.name, hc.name, pc.home_city, vy.city) as venue_city,
         i.user_id,
         coalesce(nullif(trim(p.display_name), ''), '@' || p.username, 'Mantelier member') as submitter_label,
         i.at,
         i.role, i.business_email, i.phone, i.notes,
         i.about_text, i.storage_path, i.replaces, i.dup, i.fx, i.fy, i.z,
         i.ev_id, ev.name, ev.start_date, i.changes,
         i.t_role, i.t_name, i.t_bio, i.t_photo, i.t_remove_photo, i.ig_handle,
         i.c_field, i.c_old, i.c_new,
         i.r_type, i.r_id, i.r_reason, i.r_details,
         i.m_type, i.m_name, i.m_city, i.m_message, i.m_works_here, i.m_role, i.m_contact,
         i.d_name, i.d_story, i.d_home
    from items i
    left join public.restaurants r on i.venue_type = 'restaurant' and r.id = i.venue_id
    left join public.cities rc on rc.id = r.city_id
    left join public.hotels h on i.venue_type = 'hotel' and h.id = i.venue_id
    left join public.cities hc on hc.id = h.city_id
    left join public.private_chefs pc on i.venue_type = 'private_chef' and pc.id = i.venue_id
    left join public.vineyards vy on i.venue_type = 'vineyard' and vy.id = i.venue_id
    left join public.profiles p on p.id = i.user_id
    left join public.events ev on ev.id = i.ev_id
   order by i.at;
end;
$function$;

revoke execute on function public.get_review_queue() from public, anon;
grant execute on function public.get_review_queue() to authenticated;

-- ── 3. Checking a live event ───────────────────────────────────────────

create or replace function public.admin_approve_event(p_event_id uuid)
 returns void
 language plpgsql
 security definer
 set search_path to 'public'
as $function$
declare
  v_submitter uuid;
begin
  if not public.is_admin() then raise exception 'Not an admin'; end if;

  -- A venue's event that went live on submission: mark it checked. The
  -- venue is told nothing; its event is already live.
  update public.events
     set reviewed_at = now(), reviewed_by = auth.uid(), review_note = null
   where id = p_event_id
     and moderation_status = 'published'
     and submitted_by is not null
     and reviewed_at is null;
  if found then
    return;
  end if;

  update public.events
     set moderation_status = 'published', reviewed_at = now(), reviewed_by = auth.uid(),
         review_note = null
   where id = p_event_id and moderation_status = 'submitted'
  returning submitted_by into v_submitter;
  if not found then
    raise exception 'This event isn''t waiting for review.';
  end if;
  if v_submitter is not null then
    insert into public.notifications (recipient_id, type, subject_type, subject_id)
    values (v_submitter, 'event_approved', 'event', p_event_id);
  end if;
end;
$function$;

revoke execute on function public.admin_approve_event(uuid) from public, anon;
grant execute on function public.admin_approve_event(uuid) to authenticated;

commit;
