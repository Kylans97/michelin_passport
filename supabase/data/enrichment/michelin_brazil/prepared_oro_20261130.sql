-- Adds Oro (Felipe Bronze, Leblon, Rio de Janeiro), two MICHELIN stars.
-- Requested by the product owner on 2026-11-30 ("and we miss this
-- restaurant: https://ororestaurante.com.br/en/"). Written 2026-11-30.
-- QA-603.
--
-- APPLIED 2026-11-30 on the product owner's go ("Yes add Oro"): step 0
-- read clean (highest code 4265, nothing within 150 m), step 1 committed,
-- step 2 read back rest_4266, two stars, current 2026 row, cuisine 308.
--
-- Sources, read 2026-11-30:
--   * MICHELIN: https://guide.michelin.com/en/rio-de-janeiro-region/rio-de-janeiro/restaurant/oro
--     "Two Stars: Excellent cooking", dateAwarded 2026; cuisine Creative;
--     telephone +55 21 3841-6859; coordinates -22.98601, -43.22471
--     (Leblon, so inside Rio as expected).
--   * Oro's own site https://ororestaurante.com.br/en/: "Rua General San
--     Martin, 889, Leblon, Rio de Janeiro, RJ"; (21) 3841-6859 among its
--     three numbers, the one MICHELIN also gives. The site writes "Rua",
--     MICHELIN "Avenida"; the address follows the venue. Postcode
--     22441-015 from MICHELIN.
--   * No Place ID yet; that is the Place ID session's work.
--
-- MICHELIN's Brazil list (guide.michelin.com/en/br/restaurants/all-starred,
-- read 2026-11-30) has 24 starred restaurants; the catalogue had 4 (Tuju,
-- Evvai, Lasai, Oteque). Oro is the one asked for; the other 19 are a
-- separate gap, recorded under QA-603 and not filled here.

-- ============================================================
-- 0. Checks: read before running step 1
-- ============================================================

-- Expect Rio de Janeiro BR, 544b8295-44e6-4cd3-87df-a3de845cef70.
select id, name, country_code from public.cities where id = '544b8295-44e6-4cd3-87df-a3de845cef70';

-- Expect 308 Creative.
select id, name from public.cuisines where id = 308;

-- Expect no rows: nothing within 150 m, nothing with these phones, this
-- website or this MICHELIN page. Read on production 2026-11-30: none.
-- Never matched on name.
select r.restaurant_code, r.name, r.address
from public.restaurants r
where st_dwithin(r.location, st_setsrid(st_makepoint(-43.22471, -22.98601), 4326)::geography, 150)
   or r.phone in ('+552138416859', '+5521985962230', '+552131904091')
   or r.website_url ilike '%ororestaurante%'
   or r.michelin_url ilike '%/restaurant/oro';

-- Expect 4265 (read 2026-11-30), so Oro becomes rest_4266.
select max(substring(restaurant_code from 6)::int) as highest
from public.restaurants where restaurant_code ~ '^rest_[0-9]+$';

-- ============================================================
-- 1. Insert (one transaction; stops if rest_4266 is taken)
-- ============================================================

begin;

do $chk$ begin
  if exists (select 1 from public.restaurants where restaurant_code = 'rest_4266')
  then raise exception 'rest_4266 already exists'; end if;
  if exists (select 1 from public.restaurants
             where st_dwithin(location, st_setsrid(st_makepoint(-43.22471, -22.98601), 4326)::geography, 150))
  then raise exception 'a restaurant already sits within 150 m'; end if;
end $chk$;

with inserted as (
  insert into public.restaurants
    (restaurant_code, name, michelin_stars, inclusion_reason, city_id, country_code,
     address, location, michelin_url, website_url, phone, status)
  values
    ('rest_4266', 'Oro', 2, 'michelin_star', '544b8295-44e6-4cd3-87df-a3de845cef70', 'BR',
     'Rua General San Martin, 889 - Leblon, Rio de Janeiro - RJ, 22441-015',
     st_setsrid(st_makepoint(-43.22471, -22.98601), 4326)::geography,
     'https://guide.michelin.com/en/rio-de-janeiro-region/rio-de-janeiro/restaurant/oro',
     'https://ororestaurante.com.br/', '+552138416859', 'open')
  returning id
),
award as (
  insert into public.award_history
    (entity_type, entity_id, guide_year, award_type, award_value, is_current, announced_on)
  select 'restaurant', id, 2026, 'michelin_stars', 2, true, null from inserted
)
insert into public.restaurant_cuisines
  (restaurant_id, cuisine_id, position, source, source_url, source_label, verified_on)
select id, 308, 1, 'michelin',
       'https://guide.michelin.com/en/rio-de-janeiro-region/rio-de-janeiro/restaurant/oro',
       'Creative', date '2026-11-30'
from inserted;

commit;

-- ============================================================
-- 2. Verify
-- ============================================================

select r.restaurant_code, r.name, r.michelin_stars, r.address, r.phone,
       (select string_agg(ah.guide_year || ':' || ah.award_value, ',')
          from public.award_history ah
         where ah.entity_id = r.id and ah.is_current) as current_award,
       (select string_agg(rc.cuisine_id::text, ',')
          from public.restaurant_cuisines rc where rc.restaurant_id = r.id) as cuisines
from public.restaurants r where r.restaurant_code = 'rest_4266';
