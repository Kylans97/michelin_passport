-- Instagram for restaurants, hotels and events: a starting value written by
-- us, which the venue's own approved handle replaces.
--
-- Written 2026-12-02. The filename is a sequence number, the next after
-- 20261102370000. Product owner, 2026-12-02: "als we de instagram weten
-- zouden we dat ook al in de profielen kunnen toevoegen?", then "Kan je
-- die instagram handle optie bouwen voor hotels, restaurants en events?".
--
-- Why. Venues already have an Instagram path: a manager submits a handle,
-- an admin approves it, venue_instagram_current resolves the latest
-- approved one, and the restaurant, hotel and private chef pages show it
-- (20261101170000). Until a venue claims its page, nothing shows, although
-- we already hold 57 handles read from the venues' own sites
-- (supabase/data/enrichment/instagram/venue_instagram_20261202.csv).
-- CLAUDE.md "Venue-supplied content": what we fill in is a starting value,
-- not something we own; the venue's own submission takes over.
--
-- Shape: the same as venue_about_starting_values (20261102110000). One
-- small table keyed on (venue_type, venue_id), holding the handle and
-- where it came from (source_url, read_on). venue_type also allows
-- 'event', for an event's own account (a festival, a gala), which only we
-- set for now: venue_instagram_submissions stays restaurant, hotel and
-- private chef.
--
-- Resolution. venue_instagram_current keeps its four columns and meaning
-- (venue_type, venue_id, handle, approved_at) and gains a fifth, `source`:
-- 'venue' for the latest approved, not removed submission, 'starting_value'
-- for ours. Ours shows only while the venue has never had a handle
-- approved: once a venue has chosen, its choice stands, including taking
-- it off. Shipped builds select only `handle`, so restaurant and hotel
-- pages show the starting value with no app change.
--
-- Taking it off. remove_venue_instagram, which a manager calls from the
-- Instagram editor (it prefills from this view), now also deletes our
-- starting value for that venue, so "remove" removes what the page shows.
-- Its permission check is unchanged (is_active_venue_manager). It is
-- redefined from production's definition (read back with
-- pg_get_functiondef before writing this) with that one addition, and its
-- grants are restated.
--
-- Security. Catalogue style: world readable, written only by service_role
-- (a prepared, reviewed load file) or, for deletion, by the manager's own
-- SECURITY DEFINER call; no client write grant. The view stays
-- security_invoker, so anon needs select on the new table.

begin;

create table public.venue_instagram_starting_values (
  venue_type  text not null check (venue_type in ('restaurant', 'hotel', 'event')),
  venue_id    uuid not null,
  -- The same rule as venue_instagram_submissions.handle: Instagram's own,
  -- letters, digits, dots and underscores, at most 30, without @ or URL.
  handle      text not null check (handle ~ '^[A-Za-z0-9._]{1,30}$'),
  source_url  text not null check (source_url ~ '^https?://'),
  read_on     date not null,
  created_at  timestamptz not null default now(),
  primary key (venue_type, venue_id)
);

comment on table public.venue_instagram_starting_values is
  'Instagram handle found by us on the venue''s or event''s own website: a '
  'starting value, not ours to keep. venue_instagram_current shows it only '
  'while the venue has never had a handle approved. Written by service_role; '
  'removed by remove_venue_instagram.';

alter table public.venue_instagram_starting_values enable row level security;

create policy venue_instagram_starting_values_public_read
  on public.venue_instagram_starting_values
  for select to anon, authenticated using (true);

revoke all on table public.venue_instagram_starting_values from public, anon, authenticated;
grant select on table public.venue_instagram_starting_values to anon, authenticated;
grant all on table public.venue_instagram_starting_values to service_role;

-- create or replace keeps the four columns in place and appends `source`.
create or replace view public.venue_instagram_current
with (security_invoker = true)
as
with approved as (
  select distinct on (venue_type, venue_id)
    venue_type, venue_id, handle, reviewed_at as approved_at
  from public.venue_instagram_submissions
  where status = 'approved' and removed_at is null
  order by venue_type, venue_id, reviewed_at desc nulls last, submitted_at desc
)
select venue_type, venue_id, handle, approved_at, 'venue'::text as source
from approved
union all
select s.venue_type, s.venue_id, s.handle, null::timestamptz, 'starting_value'::text
from public.venue_instagram_starting_values s
where not exists (
  select 1 from public.venue_instagram_submissions v
  where v.venue_type = s.venue_type and v.venue_id = s.venue_id
    and v.status = 'approved'
);

grant select on public.venue_instagram_current to anon, authenticated;

create or replace function public.remove_venue_instagram(p_venue_type text, p_venue_id uuid)
returns void
language plpgsql
security definer
set search_path to 'public'
as $function$
begin
  if not public.is_active_venue_manager(p_venue_type, p_venue_id) then
    raise exception 'Not a manager of this venue';
  end if;
  update public.venue_instagram_submissions
     set removed_at = now(), removed_by = auth.uid()
   where venue_type = p_venue_type
     and venue_id = p_venue_id
     and status in ('approved', 'pending')
     and removed_at is null;
  -- 20261102380000: what we filled in goes too, so the page shows nothing.
  delete from public.venue_instagram_starting_values
   where venue_type = p_venue_type
     and venue_id = p_venue_id;
end;
$function$;

revoke execute on function public.remove_venue_instagram(text, uuid) from public, anon;
grant execute on function public.remove_venue_instagram(text, uuid) to authenticated;

commit;
