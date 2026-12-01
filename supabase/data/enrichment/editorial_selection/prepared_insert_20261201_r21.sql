-- Adds R21 (Peperstraat 23, Amsterdam) to the catalogue and the editorial
-- Selection, with its bio as a starting value and MICHELIN's cuisines.
-- Product owner, 2026-12-01: "Ik wil het restaurant R21 in Amsterdam
-- toevoegen aan de Mantelier selection". Written 2026-12-01. QA-605.
--
-- Values from candidates_20261201_r21.csv (evidence beside it), read
-- 2026-12-01 on R21's own site (https://www.r21.amsterdam/), its MICHELIN
-- page (listed without a star, cuisine "Creative, Seasonal Cuisine") and
-- the BAG (PDOK): Peperstraat 23, 1011 TJ, exact on street, number and
-- postcode (secondary sources' 1011 TZ is wrong). Phone from its own site;
-- MICHELIN gives the same. Listed without a star: no award, both cuisines
-- with source michelin. The bio names chef-owner Orlando David, as the
-- site's about page does; the site's own recognitions are left out.
--
-- Checked on production 2026-12-01: nothing with this phone, website or
-- MICHELIN page, nothing within 150 m, highest code rest_4288. Never
-- matched on name.
--
-- APPLIED 2026-12-01, read back.

begin;

do $chk$ begin
  if exists (select 1 from public.restaurants where restaurant_code = 'rest_4289')
  then raise exception 'rest_4289 already exists'; end if;
  if exists (select 1 from public.restaurants
              where st_dwithin(location, st_setsrid(st_makepoint(4.90771579, 52.37157953), 4326)::geography, 150))
  then raise exception 'a restaurant already sits within 150 m'; end if;
end $chk$;

with inserted as (
  insert into public.restaurants
    (restaurant_code, name, michelin_stars, inclusion_reason, city_id, country_code,
     address, location, michelin_url, website_url, phone, cuisine_id, status)
  values
    ('rest_4289', 'R21', null, 'editorial_selection', '3736b37d-e6b0-4786-b427-e85f5a47be16', 'NL',
     'Peperstraat 23, 1011 TJ Amsterdam',
     st_setsrid(st_makepoint(4.90771579, 52.37157953), 4326)::geography,
     'https://guide.michelin.com/en/noord-holland/amsterdam/restaurant/r21',
     'https://www.r21.amsterdam/', '+31207300066', 308, 'open')
  returning id
),
selected as (
  insert into public.editorial_selections (restaurant_id, selected_on)
  select id, date '2026-12-01' from inserted
),
cuisines as (
  insert into public.restaurant_cuisines (restaurant_id, cuisine_id, position, source, source_url, source_label, verified_on)
  select i.id, v.cuisine_id, v.position, 'michelin',
         'https://guide.michelin.com/en/noord-holland/amsterdam/restaurant/r21', v.label, date '2026-12-01'
  from inserted i cross join (values (308, 1, 'Creative'), (412, 2, 'Seasonal Cuisine')) as v(cuisine_id, position, label)
)
insert into public.venue_about_starting_values (venue_type, venue_id, about_text, source_url, read_on)
select 'restaurant', id,
       $b$R21 is a restaurant in the heart of Amsterdam, housed in a carefully restored monumental building where original features meet a sleek modern interior. Chef-owner Orlando David, born in Amsterdam and of Chilean-Colombian descent, started cooking at 15 and spent many years in kitchens across the Netherlands before opening a place of his own. His cooking is international and ever-changing, built on high-quality produce and a lifelong curiosity about the world's cuisines. Guests can even arrive by boat and moor right at the door.$b$,
       'https://www.r21.amsterdam/', date '2026-12-01'
from inserted;

do $post$ begin
  if (select count(*) from public.restaurants r
        join public.editorial_selections es on es.restaurant_id = r.id and es.removed_on is null
        join public.venue_about_starting_values s on s.venue_type = 'restaurant' and s.venue_id = r.id
       where r.restaurant_code = 'rest_4289'
         and (select count(*) from public.restaurant_cuisines rc where rc.restaurant_id = r.id) = 2) <> 1
  then raise exception 'R21 not complete'; end if;
  if exists (select 1 from public.venue_about_starting_values s join public.restaurants r on r.id = s.venue_id
              where r.restaurant_code = 'rest_4289'
                and (s.about_text ~ '[–—―−]' or s.about_text ~ '(^|\s)[-‐‑](\s|$)'
                     or s.about_text ~* '(michelin|bib gourmand|gault|millau|50 best|\mstarr?ed\M|\mstars?\M)'))
  then raise exception 'the bio has a dash or an award word'; end if;
end $post$;

commit;
