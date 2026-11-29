-- Adds Sushi Oodo (Amsterdam) to the catalogue and to the editorial
-- Selection. Values from candidates_20261129b.csv in this folder. Requested
-- by the product owner on 2026-11-29 ("kan je het restaurant sushi oodo in
-- Amsterdam ook nog toevoegen?").
--
-- APPLIED 2026-11-29 (step 1), on the product owner's go ("Yes, add
-- it"), as rest_4227. QA-580. Written 2026-11-29.
--
-- Name: the venue's site title says "Oodo"; its description, domain and
-- Instagram say "Sushi Oodo", as the product owner wrote it. Stored as
-- "Sushi Oodo". Not in MICHELIN. The BAG has 33-H, 33-1 and 33-2 at one
-- point, no plain 33; the point is the building's. No Place ID yet.

-- ============================================================
-- 0. Checks: read before running step 1
-- ============================================================

-- Expect Amsterdam (NL).
select id, name, country_code from public.cities where id = '3736b37d-e6b0-4786-b427-e85f5a47be16';

-- Nothing with the same phone or website, or within 150 m. Never matched
-- on name. Read on production 2026-11-29: four rows within 150 m, all
-- different venues at other addresses: Spectrum (rest_0144, Herengracht
-- 542-556, closed), De Juwelier (rest_0032, Utrechtsestraat 51), CUE
-- (rest_0028, Utrechtsestraat 30A), Bistro de la Mer (rest_0013,
-- Utrechtsestraat 57). Any other row, or one at number 33: stop.
select r.restaurant_code, r.name, r.address, r.phone, r.website_url
from public.restaurants r
where r.phone = '+31202156474'
   or r.website_url ilike '%sushioodo.com%'
   or st_dwithin(r.location, st_setsrid(st_makepoint(4.89811583, 52.36461074), 4326)::geography, 150);

-- Expect 4226, so this is rest_4227.
select max(substring(restaurant_code from 6)::int) as highest
from public.restaurants where restaurant_code ~ '^rest_[0-9]+$';

-- ============================================================
-- 1. Insert
-- ============================================================

with base as (
  select max(substring(restaurant_code from 6)::int) as n
  from public.restaurants where restaurant_code ~ '^rest_[0-9]+$'
),
inserted as (
  insert into public.restaurants
    (restaurant_code, name, michelin_stars, inclusion_reason, city_id,
     country_code, address, location, google_place_id, website_url, phone, status)
  select 'rest_' || lpad((base.n + 1)::text, 4, '0'), 'Sushi Oodo', null,
         'editorial_selection', '3736b37d-e6b0-4786-b427-e85f5a47be16'::uuid, 'NL',
         'Utrechtsestraat 33, 1017 VH Amsterdam',
         st_setsrid(st_makepoint(4.89811583, 52.36461074), 4326)::geography,
         null, 'https://sushioodo.com/', '+31202156474', 'open'
  from base
  returning id, restaurant_code
)
insert into public.editorial_selections (restaurant_id, selected_on)
select id, date '2026-11-29' from inserted
returning restaurant_id;

-- ============================================================
-- 2. Verify
-- ============================================================

select r.restaurant_code, r.name, r.inclusion_reason, r.address, r.phone, es.selected_on
from public.restaurants r
join public.editorial_selections es on es.restaurant_id = r.id
where es.removed_on is null and r.name = 'Sushi Oodo';
