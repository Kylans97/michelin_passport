-- Adds Sushi Misaki and Tewatashi Sushi (Amsterdam), Bar Berta and Louise
-- Petit (Rotterdam) to the catalogue and to the editorial Selection. Values
-- from candidates_20261129f.csv in this folder. Requested by the product
-- owner on 2026-11-29 ("Kan je het restaurant sushi Misaki en Tewatashi sushi
-- toevoegen, beide in Amsterdam. En Bar Berta en Louise Petit in Rotterdam").
--
-- APPLIED 2026-11-29 (step 1), on the product owner's go ("Yes, add all
-- four"), as rest_4256 to rest_4259. QA-587. Written 2026-11-29.
--
-- None is in MICHELIN. BAG points. Tewatashi's own site gives no address:
-- Govert Flinckstraat 326HS per Google, stored as the BAG unit 326H.
-- Louise Petit writes Veerhaven 12-13b (BAG 12B and 13 share one point).
-- Bar Berta shares its website with Bistro Eddie (Calandstraat 12a).
--
-- Run step 0 and read its output. Step 1 is one statement.

-- ============================================================
-- 0. Checks: read before running step 1
-- ============================================================

select id, name, country_code from public.cities where id in ('3736b37d-e6b0-4786-b427-e85f5a47be16', '645bfdfe-2b16-4abe-8d62-c3304b0ab9cc');

-- Nothing with the same Place ID, phone or website domain, or within 150 m.
-- Never matched on name. Read on production 2026-11-29: Zeezout (rest_0121,
-- Westerkade 11b, Rotterdam) and Mont Blanc (rest_4208, Govert Flinckstraat
-- 308, a few doors from Tewatashi), both different venues. Any other row:
-- stop. Bar Berta and Louise Petit share a latitude exactly: checked in the
-- BAG, both points are right (about 22 m apart on one east-west line).
select r.restaurant_code, r.name, r.address, r.phone, r.website_url
from public.restaurants r
where r.google_place_id in ('ChIJt3QPDKwJxkcRpkvhJSvR_D8', 'ChIJbzUXDQAJxkcRw9PEwl7wze4', 'ChIJTS_mNwUzxEcRxJ-fGLUFSeI', 'ChIJf0lGXbYzxEcRiV8tgUdypOU')
   or r.phone in ('+31685068014', '+31626237172', '+31648443933', '+31102800980')
   or r.website_url ilike any (array['%barberta.nl%', '%louisepetitrestaurant.com%', '%sushi-misaki.com%', '%tewatashi.nl%'])
   or exists (
     select 1 from (values
       (st_setsrid(st_makepoint(4.90356032, 52.35001905), 4326)::geography),
       (st_setsrid(st_makepoint(4.89943786, 52.35653623), 4326)::geography),
       (st_setsrid(st_makepoint(4.47764042, 51.90707689), 4326)::geography),
       (st_setsrid(st_makepoint(4.47796595, 51.90707689), 4326)::geography)
     ) as p(pt) where st_dwithin(r.location, p.pt, 150));

-- Expect 4255, so the four get rest_4256 to rest_4259 in the order below.
select max(substring(restaurant_code from 6)::int) as highest
from public.restaurants where restaurant_code ~ '^rest_[0-9]+$';

-- ============================================================
-- 1. Insert
-- ============================================================

with base as (
  select max(substring(restaurant_code from 6)::int) as n
  from public.restaurants where restaurant_code ~ '^rest_[0-9]+$'
),
candidates (ord, name, city_id, address, lon, lat, phone, website_url, google_place_id) as (
  values
    (1, 'Sushi Misaki', '3736b37d-e6b0-4786-b427-e85f5a47be16'::uuid, 'Van Woustraat 224H, 1073 NB Amsterdam',
        4.90356032, 52.35001905, '+31685068014', 'https://sushi-misaki.com/', 'ChIJt3QPDKwJxkcRpkvhJSvR_D8'),
    (2, 'Tewatashi Sushi', '3736b37d-e6b0-4786-b427-e85f5a47be16'::uuid, 'Govert Flinckstraat 326H, 1073 CJ Amsterdam',
        4.89943786, 52.35653623, '+31626237172', 'https://tewatashi.nl/', 'ChIJbzUXDQAJxkcRw9PEwl7wze4'),
    (3, 'Bar Berta', '645bfdfe-2b16-4abe-8d62-c3304b0ab9cc'::uuid, 'Calandstraat 6B, 3016 CB Rotterdam',
        4.47764042, 51.90707689, '+31648443933', 'https://barberta.nl/bar-berta/', 'ChIJTS_mNwUzxEcRxJ-fGLUFSeI'),
    (4, 'Louise Petit', '645bfdfe-2b16-4abe-8d62-c3304b0ab9cc'::uuid, 'Veerhaven 12-13b, 3016 CJ Rotterdam',
        4.47796595, 51.90707689, '+31102800980', 'https://www.louisepetitrestaurant.com/', 'ChIJf0lGXbYzxEcRiV8tgUdypOU')
),
inserted as (
  insert into public.restaurants
    (restaurant_code, name, michelin_stars, inclusion_reason, city_id,
     country_code, address, location, google_place_id, website_url, phone, status)
  select 'rest_' || lpad((base.n + c.ord)::text, 4, '0'), c.name, null,
         'editorial_selection', c.city_id, 'NL', c.address,
         st_setsrid(st_makepoint(c.lon, c.lat), 4326)::geography,
         c.google_place_id, c.website_url, c.phone, 'open'
  from candidates c cross join base
  order by c.ord
  returning id
)
insert into public.editorial_selections (restaurant_id, selected_on)
select id, date '2026-11-29' from inserted
returning restaurant_id;

-- ============================================================
-- 2. Verify
-- ============================================================

select r.restaurant_code, r.name, c.name as city, r.address, r.phone, es.selected_on
from public.restaurants r
join public.cities c on c.id = r.city_id
join public.editorial_selections es on es.restaurant_id = r.id
where es.removed_on is null and r.restaurant_code between 'rest_4256' and 'rest_4259'
order by r.restaurant_code;
