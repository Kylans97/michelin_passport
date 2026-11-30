-- Cuisines for two of the three Amsterdam Selection additions of
-- 2026-11-30 (QA-604). Product owner, the same day: "zoek apart de keukens
-- op en voeg die nog toe". Same rule as selection_cuisines.sql: the
-- restaurant's own site plus one independent editorial source, words from
-- our own cuisine list, source 'editorial'. Sources per restaurant in
-- selection_cuisines_20261130_sources.csv.
--   KID (rest_4287): Asian Influences. Own dinner menu (bakar, sambal
--     merah, char siu, dashi) and AmsterdamNow ("Asian influences").
--   Cafe Binnenvisser (rest_4288): Seasonal Cuisine. Own site ("a
--     seasonal a la carte and set menu") and Roadbook Amsterdam ("seasonal
--     cooking"). Not Vegetarian: its menu has meat and fish.
--   Bottleshop (rest_4286): left without a cuisine. Its current menu
--     (guest chef) leans Mexican with Asian and French touches and names
--     no cuisine; AmsterdamNow says French-Japanese and Amsterdam Foodie
--     European. No label is supported twice. Product owner to decide.
-- Fills only restaurants with no cuisine yet; stops as a whole otherwise.
--
-- APPLIED 2026-11-30, read back below.

begin;

do $$ begin
  if exists (select 1 from public.restaurant_cuisines rc
               join public.restaurants r on r.id = rc.restaurant_id
              where r.restaurant_code in ('rest_4287', 'rest_4288'))
  then raise exception 'KID or Cafe Binnenvisser already has a cuisine'; end if;
end $$;

insert into public.restaurant_cuisines (restaurant_id, cuisine_id, position, source, source_url, source_label, verified_on)
select r.id, v.cuisine_id, 1, 'editorial', v.url, v.label, date '2026-11-30'
from (values
  ('rest_4287', 329, 'https://kidamsterdam.com/', 'Asian influences, with his own twist'),
  ('rest_4288', 412, 'https://binnenvisser.nl/', 'a seasonal a la carte and set menu')
) as v(code, cuisine_id, url, label)
join public.restaurants r on r.restaurant_code = v.code and r.country_code = 'NL';

-- The single cuisine column older builds read, set only where empty.
update public.restaurants set cuisine_id = 329 where restaurant_code = 'rest_4287' and country_code = 'NL' and cuisine_id is null;
update public.restaurants set cuisine_id = 412 where restaurant_code = 'rest_4288' and country_code = 'NL' and cuisine_id is null;

do $$ begin
  if (select count(*) from public.restaurant_cuisines rc join public.restaurants r on r.id = rc.restaurant_id
       where r.restaurant_code in ('rest_4287', 'rest_4288') and rc.source = 'editorial') <> 2
  then raise exception 'expected 2 cuisine rows'; end if;
end $$;

commit;
