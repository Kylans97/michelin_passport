-- Adds Album, Bar Bordell and Veranda (Antwerp), Blossem (Breda), Pikaar
-- (Riethoven, new city row) and Roze Gastro (Oslo) to the catalogue and to
-- the editorial Selection. Values from candidates_20261130.csv in this
-- folder. Requested by the product owner on 2026-11-30 ("Kan je de volgende
-- restaurants toevoegen: Le pristine, album, misera, bar bordell, veranda
-- allemaal Antwerpen, Blossem in Breda, Pikaar in Riethoven, Roze Gastro in
-- Noorwegen"). Written 2026-11-30.
--
-- APPLIED 2026-11-30 (step 1) as rest_4260 to rest_4265, with the new
-- city row Riethoven. QA-588.
--
-- Left out: Misera, already in the catalogue (rest_0799, one star). Le
-- Pristine, which lost its star in the 2026 guide and closes after 19
-- December 2026: the product owner chose not to add it ("Niet toevoegen").
-- Bar Bordell calls itself a wine bar and shop; added on the product
-- owner's word ("Toch toevoegen"). Roze Gastro confirmed by the product
-- owner ("Ja, die in Oslo").
--
-- None holds a star. Album (Modern Cuisine) and Pikaar (Classic French) are
-- MICHELIN listed without a star: cuisines only, no award. Pikaar's star
-- belonged to the earlier Pikaar in Hilvarenbeek (Vrijthof 27), which was
-- never a catalogue row. Coordinates: Flemish address register for
-- Antwerp, BAG for Breda and Riethoven, Kartverket for Oslo (midpoint of
-- 20A and 20B, one property; the venue writes 20). No Place IDs yet.
--
-- Run step 0 and read its output. Step 1 is one statement.

-- ============================================================
-- 0. Checks: read before running step 1
-- ============================================================

-- Expect Antwerp BE, Breda NL, Oslo NO; and no Riethoven yet.
select id, name, country_code from public.cities
where id in ('4de2e02c-0e95-443b-9319-d1ff935a114c', '56ff254a-9fe6-48c6-be29-68e0c59e0701', '5b663b77-3afc-4623-971e-551d82e6ab45')
   or name = 'Riethoven';

-- Expect 168 Classic French, 395 Modern Cuisine.
select id, name from public.cuisines where id in (168, 395) order by id;

-- Nothing with the same phone or website domain, or within 150 m. Never
-- matched on name. Read on production 2026-11-30: only Kommilfoo
-- (rest_0798, Vlaamse Kaai 17), a different venue near Album. Any other
-- row: stop.
select r.restaurant_code, r.name, r.address, r.phone, r.website_url
from public.restaurants r
where r.phone in ('+3233348859', '+32493795278', '+3232185595', '+31763038482', '+31634991497', '+4746706865')
   or r.website_url ilike any (array['%albumantwerpen%', '%barbordell%', '%restaurantveranda%', '%restaurantblossem%', '%restaurantpikaar%', '%rozegastro%'])
   or exists (
     select 1 from (values
       (st_setsrid(st_makepoint(4.393534, 51.211722), 4326)::geography),
       (st_setsrid(st_makepoint(4.401725, 51.225488), 4326)::geography),
       (st_setsrid(st_makepoint(4.436396, 51.227932), 4326)::geography),
       (st_setsrid(st_makepoint(4.75548056, 51.58351903), 4326)::geography),
       (st_setsrid(st_makepoint(5.3858302, 51.35034526), 4326)::geography),
       (st_setsrid(st_makepoint(10.7331499, 59.9291015), 4326)::geography)
     ) as p(pt) where st_dwithin(r.location, p.pt, 150));

-- Expect 4259, so the six get rest_4260 to rest_4265 in the order below.
select max(substring(restaurant_code from 6)::int) as highest
from public.restaurants where restaurant_code ~ '^rest_[0-9]+$';

-- ============================================================
-- 1. Insert
-- ============================================================

with riethoven as (
  insert into public.cities (country_code, name) values ('NL', 'Riethoven')
  returning id
),
base as (
  select max(substring(restaurant_code from 6)::int) as n
  from public.restaurants where restaurant_code ~ '^rest_[0-9]+$'
),
candidates (ord, name, city_id, country_code, address, lon, lat, phone, website_url) as (
  values
    (1, 'Album', '4de2e02c-0e95-443b-9319-d1ff935a114c'::uuid, 'BE', 'Vlaamsekaai 6, 2000 Antwerpen',
        4.393534, 51.211722, '+3233348859', 'https://albumantwerpen.be/'),
    (2, 'Bar Bordell', '4de2e02c-0e95-443b-9319-d1ff935a114c'::uuid, 'BE', 'Oudemansstraat 34, 2000 Antwerpen',
        4.401725, 51.225488, '+32493795278', 'https://barbordell.be/'),
    (3, 'Veranda', '4de2e02c-0e95-443b-9319-d1ff935a114c'::uuid, 'BE', 'Lange Lobroekstraat 34, 2060 Antwerpen',
        4.436396, 51.227932, '+3232185595', 'https://www.restaurantveranda.be/'),
    (4, 'Blossem', '56ff254a-9fe6-48c6-be29-68e0c59e0701'::uuid, 'NL', 'Ettensebaan 10, 4814 NN Breda',
        4.75548056, 51.58351903, '+31763038482', 'https://restaurantblossem.nl/'),
    (5, 'Pikaar', null::uuid, 'NL', 'Dorpsstraat 9, 5561 AS Riethoven',
        5.3858302, 51.35034526, '+31634991497', 'https://www.restaurantpikaar.nl/'),
    (6, 'Roze Gastro', '5b663b77-3afc-4623-971e-551d82e6ab45'::uuid, 'NO', 'Thereses gate 20, 0168 Oslo',
        10.7331499, 59.9291015, '+4746706865', 'https://rozegastro.no/')
),
inserted as (
  insert into public.restaurants
    (restaurant_code, name, michelin_stars, inclusion_reason, city_id,
     country_code, address, location, website_url, phone, status)
  select 'rest_' || lpad((base.n + c.ord)::text, 4, '0'), c.name, null,
         'editorial_selection', coalesce(c.city_id, riethoven.id), c.country_code,
         c.address, st_setsrid(st_makepoint(c.lon, c.lat), 4326)::geography,
         c.website_url, c.phone, 'open'
  from candidates c cross join base cross join riethoven
  order by c.ord
  returning id, restaurant_code
),
selected as (
  insert into public.editorial_selections (restaurant_id, selected_on)
  select id, date '2026-11-30' from inserted
  returning restaurant_id
),
cuisines (ord, cuisine_id, position, source_url, source_label) as (
  values
    (1, 395, 1, 'https://guide.michelin.com/en/antwerpen/be-antwerpen/restaurant/album', 'Modern Cuisine'),
    (5, 168, 1, 'https://guide.michelin.com/nl/nl/noord-brabant/riethoven_2216906/restaurant/pikaar-1244522', 'Classic French')
)
insert into public.restaurant_cuisines
  (restaurant_id, cuisine_id, position, source, source_url, source_label, verified_on)
select i.id, cu.cuisine_id, cu.position, 'michelin', cu.source_url, cu.source_label, date '2026-11-30'
from cuisines cu
join inserted i on i.restaurant_code = 'rest_' || lpad(((select n from base) + cu.ord)::text, 4, '0')
returning restaurant_id, cuisine_id;

-- ============================================================
-- 2. Verify
-- ============================================================

select r.restaurant_code, r.name, c.name as city, r.country_code, r.address, r.phone,
       es.selected_on,
       (select string_agg(rc.cuisine_id::text, ',' order by rc.position)
          from public.restaurant_cuisines rc where rc.restaurant_id = r.id) as cuisines
from public.restaurants r
join public.cities c on c.id = r.city_id
join public.editorial_selections es on es.restaurant_id = r.id
where es.removed_on is null and r.restaurant_code between 'rest_4260' and 'rest_4265'
order by r.restaurant_code;
