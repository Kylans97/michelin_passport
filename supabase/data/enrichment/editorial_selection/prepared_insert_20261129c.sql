-- Adds nine Amsterdam restaurants to the catalogue and to the editorial
-- Selection: Parea, Kai, Toscanini, Kaagman & Kortekaas, Café de Klepel and
-- Restobar Massalia, Élan, Roux and Enoteca Capri. Values from
-- candidates_20261129c.csv in this folder.
-- Requested by the product owner on 2026-11-29 ("kan je Parea, Kai,
-- Toscanini, Kaagman & Kortekaas, Cafe de Klepel en Massalia ook toevoegen,
-- allemaal zitten ze in Amsterdam"); for Kai they chose "KAI, teppanyaki,
-- Oud-West" (De Clercqstraat 81H) over Cook Kai and others. Then "Kan je
-- Elan en Roux ook toevoegen, beide in Amsterdam ook" and "Kan je Capri
-- enoteca ook toevoegen, zit ook in Amsterdam".
--
-- APPLIED 2026-11-29 (step 1), on the product owner's go ("Yes, add all
-- nine"), as rest_4228 to rest_4236. QA-582. Written 2026-11-29.
--
-- Kaagman & Kortekaas, Restobar Massalia and Roux are MICHELIN listed without a
-- star: no award stored, only their MICHELIN cuisines. Coordinates are BAG
-- points; for Parea (59-61), Café de Klepel (22) and Massalia (21) the
-- ground floor unit, for Kai (81H, not in the BAG) the point of the same
-- building's upper units. Massalia's Place ID is left blank: its Google
-- listing gives number 17, the venue, MICHELIN and the BAG give 21. Élan's
-- phone comes from its Google listing; its own site lists only an email.
-- Élan and Roux are sister restaurants (same owners); Enoteca Capri is
-- Toscanini's wine bar, with its own address, phone, site and listing.
--
-- Run step 0 and read its output. Step 1 is one statement: all nine, their
-- Selection entries and cuisines, or nothing.

-- ============================================================
-- 0. Checks: read before running step 1
-- ============================================================

-- Expect Amsterdam (NL).
select id, name, country_code from public.cities where id = '3736b37d-e6b0-4786-b427-e85f5a47be16';

-- Nothing with the same Place ID, phone or website domain, or within
-- 150 m. Never matched on name. Read on production 2026-11-29: one row,
-- Daalder (rest_0783, Lindengracht 90), within 150 m of Toscanini
-- (Lindengracht 75) and Enoteca Capri (Lindengracht 63), a different venue.
-- Any other row: stop.
select r.restaurant_code, r.name, r.address, r.phone, r.website_url
from public.restaurants r
where r.google_place_id in ('ChIJJRQvdA8JxkcR2M8w4yyEcQQ', 'ChIJY8OoTdjjxUcRszJVukfu7MY', 'ChIJ7dPqtc8JxkcR4xVnEim3qE0', 'ChIJZ0trVcYJxkcRVmD__pxyz_g', 'ChIJ2yr8fs8JxkcR2xvtZ9L9s70', 'ChIJEWD10TEJxkcRfobjLhKfBJQ', 'ChIJ7xiqh6sJxkcRSvNrZy9Mfmg', 'ChIJedLp0mEJxkcR6ng4CU1qPMo')
   or r.phone in ('+31202240410', '+31203031172', '+31206232813', '+31202336544', '+31206238244', '+31202358780', '+31207372479', '+31202613572', '+31202623333')
   or r.website_url ilike any (array['%parea.amsterdam%', '%kaiamsterdam.nl%', '%restauranttoscanini.nl%', '%kaagmanenkortekaas.nl%', '%cafedeklepel.nl%', '%restobarmassalia.nl%', '%elanamsterdam.nl%', '%restaurantroux.nl%', '%enotecacapri.nl%'])
   or exists (
     select 1 from (values
       (st_setsrid(st_makepoint(4.89361475, 52.35481341), 4326)::geography),
       (st_setsrid(st_makepoint(4.86787884, 52.3702431), 4326)::geography),
       (st_setsrid(st_makepoint(4.88537214, 52.38017805), 4326)::geography),
       (st_setsrid(st_makepoint(4.892379, 52.37480593), 4326)::geography),
       (st_setsrid(st_makepoint(4.88685133, 52.37794637), 4326)::geography),
       (st_setsrid(st_makepoint(4.91850027, 52.35709076), 4326)::geography),
       (st_setsrid(st_makepoint(4.88842377, 52.35565447), 4326)::geography),
       (st_setsrid(st_makepoint(4.88273346, 52.37845019), 4326)::geography),
       (st_setsrid(st_makepoint(4.88595868, 52.38026143), 4326)::geography)
     ) as p(pt) where st_dwithin(r.location, p.pt, 150));

-- Expect 4227, so the nine get rest_4228 to rest_4236 in the order below.
select max(substring(restaurant_code from 6)::int) as highest
from public.restaurants where restaurant_code ~ '^rest_[0-9]+$';

-- Expect 197 French, 319 Farm to table, 370 Greek, 395 Modern Cuisine.
select id, name from public.cuisines where id in (197, 319, 370, 395) order by id;

-- ============================================================
-- 1. Insert
-- ============================================================

with base as (
  select max(substring(restaurant_code from 6)::int) as n
  from public.restaurants where restaurant_code ~ '^rest_[0-9]+$'
),
candidates (ord, name, address, lon, lat, phone, website_url, google_place_id) as (
  values
    (1, 'Parea', 'Eerste van der Helststraat 59-61, 1073 AD Amsterdam',
        4.89361475, 52.35481341, '+31202240410', 'https://www.parea.amsterdam/', 'ChIJJRQvdA8JxkcR2M8w4yyEcQQ'),
    (2, 'Kai', 'De Clercqstraat 81H, 1053 AG Amsterdam',
        4.86787884, 52.3702431, '+31203031172', 'https://kaiamsterdam.nl/', 'ChIJY8OoTdjjxUcRszJVukfu7MY'),
    (3, 'Toscanini', 'Lindengracht 75, 1015 KD Amsterdam',
        4.88537214, 52.38017805, '+31206232813', 'https://restauranttoscanini.nl/', 'ChIJ7dPqtc8JxkcR4xVnEim3qE0'),
    (4, 'Kaagman & Kortekaas', 'Sint Nicolaasstraat 43, 1012 NJ Amsterdam',
        4.892379, 52.37480593, '+31202336544', 'https://kaagmanenkortekaas.nl/', 'ChIJZ0trVcYJxkcRVmD__pxyz_g'),
    (5, 'Café de Klepel', 'Prinsenstraat 22, 1015 DD Amsterdam',
        4.88685133, 52.37794637, '+31206238244', 'https://cafedeklepel.nl/', 'ChIJ2yr8fs8JxkcR2xvtZ9L9s70'),
    (6, 'Restobar Massalia', 'Beukenplein 21, 1092 BB Amsterdam',
        4.91850027, 52.35709076, '+31202358780', 'https://www.restobarmassalia.nl/', null),
    (7, 'Élan', 'Frans Halsstraat 76, 1072 BV Amsterdam',
        4.88842377, 52.35565447, '+31207372479', 'https://elanamsterdam.nl/elan/', 'ChIJEWD10TEJxkcRfobjLhKfBJQ'),
    (8, 'Roux', 'Westerstraat 132H, 1015 MP Amsterdam',
        4.88273346, 52.37845019, '+31202613572', 'https://www.restaurantroux.nl/', 'ChIJ7xiqh6sJxkcRSvNrZy9Mfmg'),
    (9, 'Enoteca Capri', 'Lindengracht 63, 1015 KC Amsterdam',
        4.88595868, 52.38026143, '+31202623333', 'https://enotecacapri.nl/', 'ChIJedLp0mEJxkcR6ng4CU1qPMo')
),
coded as (
  select c.*, 'rest_' || lpad((base.n + c.ord)::text, 4, '0') as code
  from candidates c cross join base
),
inserted as (
  insert into public.restaurants
    (restaurant_code, name, michelin_stars, inclusion_reason, city_id,
     country_code, address, location, google_place_id, website_url, phone, status)
  select c.code, c.name, null, 'editorial_selection', '3736b37d-e6b0-4786-b427-e85f5a47be16'::uuid, 'NL',
         c.address, st_setsrid(st_makepoint(c.lon, c.lat), 4326)::geography,
         c.google_place_id, c.website_url, c.phone, 'open'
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
    (4, 319, 1, 'https://guide.michelin.com/en/noord-holland/amsterdam/restaurant/kaagman-kortekaas', 'Farm to table'),
    (6, 370, 1, 'https://guide.michelin.com/en/noord-holland/amsterdam/restaurant/restobar-massalia', 'Greek, French'),
    (6, 197, 2, 'https://guide.michelin.com/en/noord-holland/amsterdam/restaurant/restobar-massalia', 'Greek, French'),
    (8, 395, 1, 'https://guide.michelin.com/en/noord-holland/amsterdam/restaurant/roux-1216910', 'Modern Cuisine')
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

select r.restaurant_code, r.name, r.address, r.phone, r.google_place_id, es.selected_on,
       (select string_agg(rc.cuisine_id::text, ',' order by rc.position)
          from public.restaurant_cuisines rc where rc.restaurant_id = r.id) as cuisines
from public.restaurants r
join public.editorial_selections es on es.restaurant_id = r.id
where es.removed_on is null and r.restaurant_code between 'rest_4228' and 'rest_4236'
order by r.restaurant_code;
