-- Adds nine restaurants to the catalogue and to the editorial Selection:
-- John Dory, Oocker, Wils Bakery Café, Remouillage, Hatsune and Umeno in
-- Amsterdam, Héroine in Rotterdam, Ofício in Lisbon and Chez Hugo in
-- Seillans (new city row, FR, region NULL like every French city). Values from
-- candidates_20261129.csv in this folder. Requested by the product owner on
-- 2026-11-29 ("Oficio in Lissabon, Restaurant Heroine in Rotterdam, John
-- Dory, Oocker, De Utrechtse Dwarstafel, wils cafe, Remouillage, hatsune,
-- Umeno"; "Wils bakery cafe moet er nog bij"; "kan je chez hugo in Seillans
-- ook nog toevoegen? Dit is de website: https://www.chezhugo.fr").
--
-- APPLIED 2026-11-29 (step 1), on the product owner's explicit go ("Yes,
-- apply all three"), as rest_4218 to rest_4226. QA-573 to QA-578.
-- Written 2026-11-29. Not in this file:
--   * La Dame de Pic London: closed 15 February 2025 (product owner: "La
--     dame de pic permanently closed in 2025"; The Caterer, Harden's), out
--     of the MICHELIN GB & I 2026 edition.
--   * De Utrechtse Dwarstafel: held. No BAG address point for
--     "Utrechtsedwarsstraat 107-109" and no 2026 evidence it is still open.
--
-- Bib Gourmand and unstarred MICHELIN listings (Wils Bakery Café, Héroine,
-- Ofício) are not awards here: michelin_stars stays NULL and they enter
-- only as Selection. Their MICHELIN cuisines are recorded, as for Candeal.
--
-- Instagram handles are in the CSV for reference only: restaurants has no
-- Instagram column; a venue's handle comes from its own submission.
--
-- Run step 0 and read its output. Step 1 is one statement: all eight
-- restaurants, the Seillans city row, their Selection entries and
-- cuisines, or nothing.

-- ============================================================
-- 0. Checks: read before running step 1
-- ============================================================

-- The city rows. Expect Amsterdam (NL), Rotterdam (NL), Lisbon (PT).
select id, name, country_code from public.cities
where id in ('3736b37d-e6b0-4786-b427-e85f5a47be16', '645bfdfe-2b16-4abe-8d62-c3304b0ab9cc', 'bfa199f5-40cf-444a-a64e-0087a7118e33');

-- No Seillans yet. Expect zero rows; step 1 creates it.
select id, name, region from public.cities where country_code = 'FR' and name = 'Seillans';

-- Nothing already in the catalogue with the same Place ID, phone or website
-- domain, or within 150 m. Never matched on name (CLAUDE.md). Expect only
-- Wils (rest_0118, Stadionplein 26), the starred restaurant in the same
-- building as Wils Bakery Café; it is a different venue with its own
-- entrance, phone, menu and MICHELIN page. And Zoldering (rest_0122,
-- Utrechtsestraat 141), within 150 m of Oocker (Frederiksplein 29H): a
-- different venue, other address, phone and website. Both read on
-- production 2026-11-29. Any other row: stop.
select r.restaurant_code, r.name, r.address, r.google_place_id, r.phone, r.website_url
from public.restaurants r
where r.google_place_id in ('ChIJ9xVEMygKxkcRKmHlwFqiXjE', 'ChIJx_QnizcLxkcRXvssB__fUuE', 'ChIJXVlh1__hxUcRQSzpuhMPfog', 'ChIJ1fi8MEUzxEcRKsWr0m6-Ruk')
   or r.phone in ('+31627117115', '+31623064612', '+31202366521', '+31615315103', '+31203585949', '+31681107899', '+31681963763', '+351910456440', '+33494855470')
   or r.website_url ilike any (array['%johndory.nl%', '%oockeramsterdam.nl%', '%wilsbakerycafe.nl%', '%cafe.remouillage.com%', '%chezhugo.fr%', '%hatsune-ams.nl%', '%restaurant-umeno.com%', '%restaurantheroine.nl%', '%paradigma.pt%'])
   or exists (
     select 1 from (values
       (st_setsrid(st_makepoint(4.89385643, 52.36212144), 4326)::geography),
       (st_setsrid(st_makepoint(4.90060365, 52.36133148), 4326)::geography),
       (st_setsrid(st_makepoint(4.8561903, 52.34338399), 4326)::geography),
       (st_setsrid(st_makepoint(4.9069875, 52.34390337), 4326)::geography),
       (st_setsrid(st_makepoint(4.87623893, 52.34302862), 4326)::geography),
       (st_setsrid(st_makepoint(4.86379117, 52.34458304), 4326)::geography),
       (st_setsrid(st_makepoint(4.49185486, 51.92372073), 4326)::geography),
       (st_setsrid(st_makepoint(-9.1426207, 38.7124522), 4326)::geography),
       (st_setsrid(st_makepoint(6.643914, 43.63656), 4326)::geography)
     ) as p(pt) where st_dwithin(r.location, p.pt, 150));

-- The highest restaurant_code. Expect 4217, so the nine get
-- rest_4218 to rest_4226 in the order below.
select max(substring(restaurant_code from 6)::int) as highest
from public.restaurants
where restaurant_code ~ '^rest_[0-9]+$';

-- The cuisines. Expect 170 Contemporary, 197 French, 314 Traditional
-- Cuisine, 395 Modern Cuisine.
select id, name from public.cuisines where id in (170, 197, 314, 395) order by id;

-- ============================================================
-- 1. Insert
-- ============================================================

with seillans as (
  insert into public.cities (country_code, name)
  values ('FR', 'Seillans')
  returning id
),
base as (
  select max(substring(restaurant_code from 6)::int) as n
  from public.restaurants
  where restaurant_code ~ '^rest_[0-9]+$'
),
candidates (ord, name, city_id, country_code, address, lon, lat, phone,
            website_url, google_place_id) as (
  values
    (1, 'John Dory', '3736b37d-e6b0-4786-b427-e85f5a47be16'::uuid, 'NL',
        'Prinsengracht 999, 1017 KM Amsterdam',
        4.89385643, 52.36212144, '+31627117115',
        'https://johndory.nl/', null),
    (2, 'Oocker', '3736b37d-e6b0-4786-b427-e85f5a47be16'::uuid, 'NL',
        'Frederiksplein 29H, 1017 XL Amsterdam',
        4.90060365, 52.36133148, '+31623064612',
        'https://www.oockeramsterdam.nl/', null),
    (3, 'Wils Bakery Café', '3736b37d-e6b0-4786-b427-e85f5a47be16'::uuid, 'NL',
        'Stadionplein 24, 1076 CM Amsterdam',
        4.8561903, 52.34338399, '+31202366521',
        'https://www.wilsbakerycafe.nl/', null),
    (4, 'Remouillage', '3736b37d-e6b0-4786-b427-e85f5a47be16'::uuid, 'NL',
        'Trompenburgstraat 111, 1079 TV Amsterdam',
        4.9069875, 52.34390337, '+31615315103',
        'https://cafe.remouillage.com/', 'ChIJ9xVEMygKxkcRKmHlwFqiXjE'),
    (5, 'Hatsune', '3736b37d-e6b0-4786-b427-e85f5a47be16'::uuid, 'NL',
        'Beethovenstraat 180, 1077 JX Amsterdam',
        4.87623893, 52.34302862, '+31203585949',
        'https://hatsune-ams.nl/', 'ChIJx_QnizcLxkcRXvssB__fUuE'),
    (6, 'Umeno', '3736b37d-e6b0-4786-b427-e85f5a47be16'::uuid, 'NL',
        'Agamemnonstraat 27, 1076 LP Amsterdam',
        4.86379117, 52.34458304, '+31681107899',
        'https://www.restaurant-umeno.com/', 'ChIJXVlh1__hxUcRQSzpuhMPfog'),
    (7, 'Héroine', '645bfdfe-2b16-4abe-8d62-c3304b0ab9cc'::uuid, 'NL',
        'Kipstraat 12, 3011 RT Rotterdam',
        4.49185486, 51.92372073, '+31681963763',
        'https://restaurantheroine.nl/', 'ChIJ1fi8MEUzxEcRKsWr0m6-Ruk'),
    (8, 'Ofício', 'bfa199f5-40cf-444a-a64e-0087a7118e33'::uuid, 'PT',
        'Rua Nova da Trindade 11K, 1200-301 Lisboa',
        -9.1426207, 38.7124522, '+351910456440',
        'https://www.paradigma.pt/venues/oficio-lisboa', null),
    (9, 'Chez Hugo', (select id from seillans), 'FR',
        '4 Rue de l''Hospice, 83440 Seillans',
        6.643914, 43.63656, '+33494855470',
        'https://www.chezhugo.fr/', null)
),
coded as (
  select c.*, 'rest_' || lpad((base.n + c.ord)::text, greatest(4, length((base.n + c.ord)::text)), '0') as code
  from candidates c cross join base
),
inserted as (
  insert into public.restaurants
    (restaurant_code, name, michelin_stars, inclusion_reason, city_id,
     country_code, address, location, google_place_id, website_url, phone,
     status)
  select c.code, c.name, null, 'editorial_selection', c.city_id, c.country_code,
         c.address, st_setsrid(st_makepoint(c.lon, c.lat), 4326)::geography,
         c.google_place_id, c.website_url, c.phone, 'open'
  from coded c
  order by c.ord
  returning id, restaurant_code, name
),
selected as (
  insert into public.editorial_selections (restaurant_id, selected_on)
  select id, date '2026-11-29' from inserted
  returning restaurant_id
),
cuisines (ord, cuisine_id, position, source_url, source_label) as (
  values
    (3, 197, 1, 'https://guide.michelin.com/en/noord-holland/amsterdam/restaurant/wils-bakery-cafe', 'French'),
    (7, 395, 1, 'https://guide.michelin.com/en/zuid-holland/rotterdam/restaurant/heroine', 'Modern Cuisine'),
    (8, 314, 1, 'https://guide.michelin.com/en/lisboa-region/lisboa/restaurant/oficio', 'Traditional Cuisine, Contemporary'),
    (8, 170, 2, 'https://guide.michelin.com/en/lisboa-region/lisboa/restaurant/oficio', 'Traditional Cuisine, Contemporary')
)
insert into public.restaurant_cuisines
  (restaurant_id, cuisine_id, position, source, source_url, source_label, verified_on)
select i.id, cu.cuisine_id, cu.position, 'michelin', cu.source_url, cu.source_label,
       date '2026-11-29'
from cuisines cu
join coded c on c.ord = cu.ord
join inserted i on i.restaurant_code = c.code
returning restaurant_id, cuisine_id, position;

-- ============================================================
-- 2. Verify
-- ============================================================

select r.restaurant_code, r.name, r.michelin_stars, r.inclusion_reason,
       r.address, r.phone, r.google_place_id, es.selected_on,
       (select string_agg(rc.cuisine_id::text, ',' order by rc.position)
          from public.restaurant_cuisines rc where rc.restaurant_id = r.id) as cuisines
from public.restaurants r
join public.editorial_selections es on es.restaurant_id = r.id
where es.removed_on is null and es.selected_on = date '2026-11-29'
order by r.restaurant_code;
