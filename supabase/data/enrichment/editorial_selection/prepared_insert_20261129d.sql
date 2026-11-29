-- Adds InVINcible (Antwerp), Boon & de Koot and Wolf Atelier (Amsterdam) to
-- the catalogue and to the editorial Selection. Values from
-- candidates_20261129d.csv in this folder. Requested by the product owner on
-- 2026-11-29 ("Kan je restaurant invincible in Antwerpen toevoegen, en Boon &
-- de koot in Amsterdam, en restaurant wolf atelier in Amsterdam").
--
-- APPLIED 2026-11-29 (step 1), on the product owner's go ("Yes, add all
-- three"), as rest_4237 to rest_4239. QA-583. Written 2026-11-29.
--
-- All three are MICHELIN listed without a star (Boon & de Koot holds a Bib
-- Gourmand 2026): no award stored, only their MICHELIN cuisines. Names as
-- the venues and MICHELIN write them. Coordinates: InVINcible from the
-- Flanders address register (Haarstraat 9, converted to WGS84 by the
-- Flemish service); Boon & de Koot the BAG point for 173 (no 171 in the
-- BAG); Wolf Atelier an exact BAG match. InVINcible's own site says
-- Haarstraat 9, MICHELIN says 7; one building. No Place IDs yet.
--
-- Run step 0 and read its output. Step 1 is one statement: all three, their
-- Selection entries and cuisines, or nothing.

-- ============================================================
-- 0. Checks: read before running step 1
-- ============================================================

-- Expect Amsterdam (NL) and Antwerp (BE).
select id, name, country_code from public.cities where id in ('3736b37d-e6b0-4786-b427-e85f5a47be16', '4de2e02c-0e95-443b-9319-d1ff935a114c');

-- Nothing with the same phone or website domain, or within 150 m. Never
-- matched on name. Read on production 2026-11-29: no rows. Any row now:
-- read it before going on.
select r.restaurant_code, r.name, r.address, r.phone, r.website_url
from public.restaurants r
where r.phone in ('+3232313207', '+31202246425', '+31203446402')
   or r.website_url ilike any (array['%invincible.be%', '%boonendekoot.nl%', '%wolfatelier.nl%'])
   or exists (
     select 1 from (values
       (st_setsrid(st_makepoint(4.39808, 51.2205006), 4326)::geography),
       (st_setsrid(st_makepoint(4.8874636, 52.3887791), 4326)::geography),
       (st_setsrid(st_makepoint(4.892272, 52.3830832), 4326)::geography)
     ) as p(pt) where st_dwithin(r.location, p.pt, 150));

-- Expect 4236, so the three get rest_4237 to rest_4239 in the order below.
select max(substring(restaurant_code from 6)::int) as highest
from public.restaurants where restaurant_code ~ '^rest_[0-9]+$';

-- Expect 241 Modern French, 350 Creative French, 395 Modern Cuisine.
select id, name from public.cuisines where id in (241, 350, 395) order by id;

-- ============================================================
-- 1. Insert
-- ============================================================

with base as (
  select max(substring(restaurant_code from 6)::int) as n
  from public.restaurants where restaurant_code ~ '^rest_[0-9]+$'
),
candidates (ord, name, city_id, country_code, address, lon, lat, phone, website_url) as (
  values
    (1, 'InVINcible', '4de2e02c-0e95-443b-9319-d1ff935a114c'::uuid, 'BE', 'Haarstraat 9, 2000 Antwerpen',
        4.39808, 51.2205006, '+3232313207', 'https://www.invincible.be/'),
    (2, 'Boon & de Koot', '3736b37d-e6b0-4786-b427-e85f5a47be16'::uuid, 'NL', 'Barentszstraat 171-173, 1013 NM Amsterdam',
        4.8874636, 52.3887791, '+31202246425', 'https://www.boonendekoot.nl/'),
    (3, 'Wolf Atelier', '3736b37d-e6b0-4786-b427-e85f5a47be16'::uuid, 'NL', 'Westerdoksplein 20, 1013 AZ Amsterdam',
        4.892272, 52.3830832, '+31203446402', 'https://www.wolfatelier.nl/')
),
coded as (
  select c.*, 'rest_' || lpad((base.n + c.ord)::text, 4, '0') as code
  from candidates c cross join base
),
inserted as (
  insert into public.restaurants
    (restaurant_code, name, michelin_stars, inclusion_reason, city_id,
     country_code, address, location, google_place_id, website_url, phone, status)
  select c.code, c.name, null, 'editorial_selection', c.city_id, c.country_code,
         c.address, st_setsrid(st_makepoint(c.lon, c.lat), 4326)::geography,
         null, c.website_url, c.phone, 'open'
  from coded c order by c.ord
  returning id, restaurant_code
),
selected as (
  insert into public.editorial_selections (restaurant_id, selected_on)
  select id, date '2026-11-29' from inserted
  returning restaurant_id
),
cuisines (ord, cuisine_id, position, source_url, source_label) as (
  values
    (1, 395, 1, 'https://guide.michelin.com/en/antwerpen/be-antwerpen/restaurant/invincible', 'Modern Cuisine, Creative French'),
    (1, 350, 2, 'https://guide.michelin.com/en/antwerpen/be-antwerpen/restaurant/invincible', 'Modern Cuisine, Creative French'),
    (2, 395, 1, 'https://guide.michelin.com/en/noord-holland/amsterdam/restaurant/boon-de-koot', 'Modern Cuisine'),
    (3, 241, 1, 'https://guide.michelin.com/en/noord-holland/amsterdam/restaurant/wolf-atelier', 'Modern French')
)
insert into public.restaurant_cuisines
  (restaurant_id, cuisine_id, position, source, source_url, source_label, verified_on)
select i.id, cu.cuisine_id, cu.position, 'michelin', cu.source_url, cu.source_label, date '2026-11-29'
from cuisines cu
join coded c on c.ord = cu.ord
join inserted i on i.restaurant_code = c.code
returning restaurant_id, cuisine_id, position;

-- ============================================================
-- 2. Verify
-- ============================================================

select r.restaurant_code, r.name, r.address, r.phone, es.selected_on,
       (select string_agg(rc.cuisine_id::text, ',' order by rc.position)
          from public.restaurant_cuisines rc where rc.restaurant_id = r.id) as cuisines
from public.restaurants r
join public.editorial_selections es on es.restaurant_id = r.id
where es.removed_on is null and r.restaurant_code between 'rest_4237' and 'rest_4239'
order by r.restaurant_code;
