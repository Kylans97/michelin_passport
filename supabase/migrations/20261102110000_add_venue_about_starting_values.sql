-- Venue about text: a starting value written by us, which the venue's
-- own approved text replaces.
--
-- Written 2026-11-29. PREPARED, NOT APPLIED: needs the product owner's
-- go-ahead. The filename is a sequence number after the highest
-- migration in production's ledger and on any branch
-- (20261102100000_add_member_lists), not a date. Renumbered twice on
-- 2026-11-29: from 20261101950000, which clashed with the Explore
-- branch's add_explore_for_you, then from 20261101960000, which would
-- have sorted before 20261101970000 to 20261102100000, all applied to
-- production that day.
--
-- Why. Product owner, 2026-11-29: a short bio on every restaurant,
-- starting with the Netherlands, written from the restaurant's own
-- website, which the venue can change once it claims its page. CLAUDE.md
-- "Venue-supplied content": descriptive copy we fill in ourselves is a
-- starting value, not something we own; the venue's own submission takes
-- over. Until now there was nowhere to keep such a value for restaurants
-- or hotels (private chefs have private_chefs.biography, resolved in the
-- app).
--
-- Shape. One small table, venue_about_starting_values, keyed on
-- (venue_type, venue_id) like venue_about_submissions, holding our text
-- plus where it came from (source_url, read_on) so every bio stays
-- traceable. It is not a column on restaurants/hotels: the 20260828120000
-- rule "no copy back onto restaurants/hotels; the current about text is
-- derived" still holds.
--
-- Resolution. venue_about_current keeps its four columns and meaning
-- (venue_type, venue_id, about_text, approved_at) and gains a fifth,
-- `source`: 'venue' for the latest approved submission, 'starting_value'
-- for ours. The venue's approved text always wins; ours shows only for a
-- venue with no approved submission. approved_at is NULL for a starting
-- value. Shipped builds select only about_text from this view, so they
-- show the starting value with no app change, and the manager's About
-- editor (which prefills from the view) opens on it, ready to replace.
-- Approving a submission never touches the starting value; it simply
-- stops being shown, and would show again if that approval were ever
-- withdrawn.
--
-- Security. Catalogue style: world readable, written only by service_role
-- (a prepared, reviewed load file), no client write path, no function,
-- so no SECURITY DEFINER revoke is needed. The view stays
-- security_invoker, so anon needs select on the new table, which the
-- policy and grant below give.

create table public.venue_about_starting_values (
  venue_type  text not null
    check (venue_type in ('restaurant', 'hotel', 'private_chef', 'vineyard')),
  venue_id    uuid not null,
  -- Same limit as venue_about_submissions.about_text, so a venue that
  -- edits our text in the app can always resubmit it.
  about_text  text not null
    check (char_length(btrim(about_text)) between 1 and 900),
  source_url  text not null check (source_url ~ '^https?://'),
  read_on     date not null,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  primary key (venue_type, venue_id)
);

comment on table public.venue_about_starting_values is
  'About text written by us from the venue''s own website: a starting value, '
  'not ours to keep. venue_about_current shows it only while the venue has no '
  'approved venue_about_submissions row. Written by service_role only.';

alter table public.venue_about_starting_values enable row level security;

create policy venue_about_starting_values_public_read
  on public.venue_about_starting_values
  for select to anon, authenticated using (true);

revoke all on table public.venue_about_starting_values from public, anon, authenticated;
grant select on table public.venue_about_starting_values to anon, authenticated;
grant all on table public.venue_about_starting_values to service_role;

-- create or replace keeps the existing four columns in place (name, type,
-- order) and appends `source`, so existing readers are unaffected.
create or replace view public.venue_about_current
with (security_invoker = true)
as
with approved as (
  select distinct on (venue_type, venue_id)
    venue_type, venue_id, about_text, reviewed_at as approved_at
  from public.venue_about_submissions
  where status = 'approved'
  order by venue_type, venue_id, reviewed_at desc nulls last, submitted_at desc
)
select venue_type, venue_id, about_text, approved_at, 'venue'::text as source
from approved
union all
select s.venue_type, s.venue_id, s.about_text, null::timestamptz, 'starting_value'::text
from public.venue_about_starting_values s
where not exists (
  select 1 from approved a
  where a.venue_type = s.venue_type and a.venue_id = s.venue_id
);

grant select on public.venue_about_current to anon, authenticated;
