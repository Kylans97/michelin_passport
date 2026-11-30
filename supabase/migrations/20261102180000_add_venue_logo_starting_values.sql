-- A venue's logo as a starting value, for Community's Hottest Places.
--
-- Written 2026-11-30. The product owner asked whether a chosen hottest
-- place could show the restaurant's logo instead of the Mantelier
-- placeholder ("Can we take that from their instagram or website?"), and,
-- told that CLAUDE.md has every photo come from the venue, decided the
-- same day: "Ja, gebruik het logo van de eigen website".
--
-- So, as with venue_about_starting_values (20261102110000): a logo we take
-- from the venue's own website is a starting value, not something we own.
--   * Only the venue's own website is a source; never Instagram (its
--     terms forbid automated fetching, and its image links expire) and
--     never a third party.
--   * We keep a copy in the public catalogue-media bucket
--     (logos/<venue_type>/<venue_id>.png) and never hotlink the venue's
--     site. source_url records the exact file we took it from.
--   * Any approved photo of the venue's own wins: the app shows the logo
--     only while the venue has no card photo.
--   * Written by us only (dashboard or a reviewed data file); no client
--     write, no RPC, so no SECURITY DEFINER function here.
--
-- hottest_places_current gains logo_url as its last column. Builds that
-- select their own column list (1.12.0 (56)) read the view as before.

begin;

create table public.venue_logo_starting_values (
  venue_type  text not null
    check (venue_type in ('restaurant', 'hotel', 'private_chef', 'vineyard')),
  venue_id    uuid not null,
  image_url   text not null
    check (image_url ~ '^https://[a-z0-9]+\.supabase\.co/storage/v1/object/public/catalogue-media/logos/'),
  source_url  text not null check (source_url ~ '^https?://'),
  read_on     date not null,
  created_at  timestamptz not null default now(),
  primary key (venue_type, venue_id)
);

comment on table public.venue_logo_starting_values is
  'A venue logo we copied from the venue''s own website, shown only while '
  'the venue has no approved photo of its own. A starting value, like '
  'venue_about_starting_values; written by us only.';

alter table public.venue_logo_starting_values enable row level security;

revoke all on table public.venue_logo_starting_values from public, anon, authenticated;
grant select on public.venue_logo_starting_values to anon, authenticated;

create policy venue_logo_starting_values_read on public.venue_logo_starting_values
  for select to anon, authenticated
  using (true);

create or replace view public.hottest_places_current
with (security_invoker = true)
as
select
  rf.id as restaurant_id,
  rf.name,
  rf.city_name as city,
  rf.flag_emoji as country_flag,
  rf.michelin_stars,
  rf.card_photo_url,
  rf.card_focus_x,
  rf.card_focus_y,
  rf.card_zoom,
  h.marked_on,
  lg.image_url as logo_url
from public.hottest_places h
join public.restaurants_full rf on rf.id = h.restaurant_id
left join public.venue_logo_starting_values lg
  on lg.venue_type = 'restaurant' and lg.venue_id = rf.id
where h.removed_on is null
  and rf.status = 'open'
order by h.marked_on desc, h.created_at desc;

grant select on public.hottest_places_current to anon, authenticated;

commit;
