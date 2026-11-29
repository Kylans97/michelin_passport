-- SIGNATURE DISH: a chef's favourite dish, with a home version
--
-- Written 2026-11-29 on branch claude/infallible-greider-074ae0. Not
-- applied to production; needs the product owner's go-ahead.
--
-- Why: testers, 2026-11-29: "Favoriet gerecht van een bepaalde chef… met
-- misschien ook een maak het thuis editie… as simple as it can be."
-- Product owner, same day: the smallest version, text only, reviewed.
--
-- Venue-supplied content (CLAUDE.md): descriptive text comes from the
-- venue and is reviewed before it shows. This copies the shape of
-- venue_team_submissions (20261030170000): an active venue manager
-- submits, the row is pending, an admin approves or rejects it in the app
-- (is_admin(), reviewer recorded as auth.uid()), the newest approved one
-- shows. A manager can take the dish down. Column grants, as for the
-- team table.
--
-- One dish per venue: a name (up to 80 characters), its story (up to
-- 400), and an optional home version as plain text (up to 1500).
-- Restaurants and hotels, like the team. No photo yet.
--
-- Left out, as the team feature left them out: no in-app notification
-- to the manager on approval or rejection (the review note shows on
-- their own screen), and no admin email (notify-venue-submission only
-- knows its three submission types and would refuse a fourth; it needs
-- its own change and deploy first).
--
-- get_review_queue gains a 'venue_signature_dish' branch and three
-- columns at the end (dish_name, dish_story, dish_home_version). Its
-- return type changes, so it is dropped and recreated, from the latest
-- definition (20261101780000) unchanged apart from those additions.
-- Installed builds skip kinds they don't know.

begin;

create table public.venue_signature_dish_submissions (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null references public.profiles(id) on delete cascade,
  venue_type    text not null check (venue_type in ('restaurant', 'hotel')),
  venue_id      uuid not null,
  dish_name     text not null check (char_length(btrim(dish_name)) between 1 and 80),
  story         text not null check (char_length(btrim(story)) between 1 and 400),
  home_version  text check (home_version is null or char_length(home_version) <= 1500),
  status        text not null default 'pending'
    check (status in ('pending', 'approved', 'rejected')),
  submitted_at  timestamptz not null default now(),
  reviewed_at   timestamptz,
  reviewed_by   uuid references public.profiles(id) on delete set null,
  review_note   text,
  removed_at    timestamptz,
  removed_by    uuid references public.profiles(id) on delete set null
);

create index venue_signature_dish_submissions_venue_idx
  on public.venue_signature_dish_submissions (venue_type, venue_id);

create index venue_signature_dish_submissions_pending_idx
  on public.venue_signature_dish_submissions (submitted_at)
  where status = 'pending' and removed_at is null;

alter table public.venue_signature_dish_submissions enable row level security;

create policy venue_signature_dish_own_read on public.venue_signature_dish_submissions
  for select to authenticated using (user_id = auth.uid());

create policy venue_signature_dish_public_read on public.venue_signature_dish_submissions
  for select to anon, authenticated
  using (status = 'approved' and removed_at is null);

create policy venue_signature_dish_insert on public.venue_signature_dish_submissions
  for insert to authenticated with check (
    user_id = auth.uid()
    and public.is_active_venue_manager(venue_type, venue_id)
    and status = 'pending'
    and reviewed_at is null
    and reviewed_by is null
    and review_note is null
    and removed_at is null
    and removed_by is null
  );

revoke all on table public.venue_signature_dish_submissions from public, anon, authenticated;
grant select (venue_type, venue_id, dish_name, story, home_version, status, submitted_at, reviewed_at, removed_at)
  on public.venue_signature_dish_submissions to anon;
grant select on public.venue_signature_dish_submissions to authenticated;
grant insert (user_id, venue_type, venue_id, dish_name, story, home_version)
  on public.venue_signature_dish_submissions to authenticated;

create view public.venue_signature_dish_current
with (security_invoker = true)
as
select distinct on (venue_type, venue_id)
  venue_type, venue_id, dish_name, story, home_version, reviewed_at as approved_at
from public.venue_signature_dish_submissions
where status = 'approved' and removed_at is null
order by venue_type, venue_id, reviewed_at desc nulls last, submitted_at desc;

grant select on public.venue_signature_dish_current to anon, authenticated;

create function public.remove_venue_signature_dish(p_venue_type text, p_venue_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_active_venue_manager(p_venue_type, p_venue_id) then
    raise exception 'Not a manager of this venue';
  end if;
  update public.venue_signature_dish_submissions
     set removed_at = now(), removed_by = auth.uid()
   where venue_type = p_venue_type
     and venue_id = p_venue_id
     and status in ('approved', 'pending')
     and removed_at is null;
end;
$$;

revoke execute on function public.remove_venue_signature_dish(text, uuid) from public, anon;
grant execute on function public.remove_venue_signature_dish(text, uuid) to authenticated;

create function public.admin_approve_venue_signature_dish(p_submission_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then raise exception 'Not an admin'; end if;
  update public.venue_signature_dish_submissions
     set status = 'approved', reviewed_at = now(), reviewed_by = auth.uid()
   where id = p_submission_id and status = 'pending' and removed_at is null;
  if not found then
    raise exception 'venue_signature_dish_submissions % is not pending (or does not exist)', p_submission_id;
  end if;
end;
$$;

create function public.admin_reject_venue_signature_dish(p_submission_id uuid, p_review_note text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then raise exception 'Not an admin'; end if;
  update public.venue_signature_dish_submissions
     set status = 'rejected', reviewed_at = now(), reviewed_by = auth.uid(),
         review_note = nullif(btrim(p_review_note), '')
   where id = p_submission_id and status = 'pending' and removed_at is null;
  if not found then
    raise exception 'venue_signature_dish_submissions % is not pending (or does not exist)', p_submission_id;
  end if;
end;
$$;

revoke execute on function public.admin_approve_venue_signature_dish(uuid) from public, anon;
revoke execute on function public.admin_reject_venue_signature_dish(uuid, text) from public, anon;
grant execute on function public.admin_approve_venue_signature_dish(uuid) to authenticated;
grant execute on function public.admin_reject_venue_signature_dish(uuid, text) to authenticated;

drop function public.get_review_queue();

CREATE FUNCTION public.get_review_queue()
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
     where e.moderation_status = 'submitted' and e.cancelled_at is null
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

commit;
