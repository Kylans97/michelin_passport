-- Adds Bar François (Amsterdam) to the catalogue and the Mantelier
-- Selection, with its Selection category. Written and applied 2026-12-16.
--
-- Request: product owner, 2026-12-16, first "Bar Francois ook in
-- Amsterdam, dit is een wijnbar", then, after it was held back for
-- having no website of its own, "bar francois wel toepassen".
--
-- This entry is thinner than the usual complete addition, on purpose:
--   Address and pin: Douwes Dekkerstraat 22-H, 1053 SX Amsterdam, from the
--     PDOK BAG locatieserver, POINT(4.86581299 52.36860724).
--   Bio: built only from what Het Parool's own headline states (a chef
--     from Bordeaux, a French wine bar in a residential neighbourhood):
--     https://www.parool.nl/uit-in-amsterdam/deze-chef-uit-bordeaux-staat-in-de-keuken-van-bar-francois-komt-er-ineens-een-franse-kerel-met-een-wijnbar-in-zo-n-woonwijk~ba9f8df9/
--     The article body sits behind a consent gate and was not read, so
--     its other details (the chef's name and earlier restaurants, the
--     opening month, the number of seats) are left out. The venue may
--     replace this starting value once it claims its page.
--   Left blank: website (barfrancois.nl is a "coming soon" placeholder
--     that cannot be confirmed as theirs), phone, Instagram (@bar_francois
--     is not linked from any site of theirs), cuisine, prices, opening
--     hours (only "from 16:00" seen, in a search snippet, no closing time).
--   Category: wine_bar, from the press headline ("een wijnbar").
--
-- Checked on production 2026-12-16 (read-only): rest_4413 free, nothing
-- within 150 m of the pin, Amsterdam resolves, not in the MICHELIN Guide.

begin;

do $chk$ begin
  if exists (select 1 from public.restaurants where restaurant_code = 'rest_4413')
  then raise exception 'the code already exists'; end if;
  if exists (select 1 from public.restaurants
              where st_dwithin(location, st_setsrid(st_makepoint(4.86581299, 52.36860724), 4326)::geography, 150))
  then raise exception 'a restaurant already sits within 150 m'; end if;
  if (select count(*) from public.cities where country_code = 'NL' and name = 'Amsterdam' and region is null) <> 1
  then raise exception 'Amsterdam does not resolve'; end if;
  if not exists (select 1 from public.selection_categories where slug = 'wine_bar')
  then raise exception 'the wine_bar category does not exist'; end if;
end $chk$;

insert into public.restaurants
  (restaurant_code, name, michelin_stars, inclusion_reason, city_id, country_code,
   address, location, michelin_url, website_url, phone, cuisine_id, property_name, status)
select 'rest_4413', 'Bar François', null, 'editorial_selection', c.id, 'NL',
       'Douwes Dekkerstraat 22H, 1053 SX Amsterdam',
       st_setsrid(st_makepoint(4.86581299, 52.36860724), 4326)::geography,
       null, null, null, null, null, 'open'
  from public.cities c where c.country_code = 'NL' and c.name = 'Amsterdam' and c.region is null;

insert into public.editorial_selections (restaurant_id, selected_on)
select r.id, date '2026-12-16' from public.restaurants r where r.restaurant_code = 'rest_4413';

insert into public.venue_about_starting_values (venue_type, venue_id, about_text, source_url, read_on)
select 'restaurant', r.id,
       $b$Bar François is a French wine bar on the Douwes Dekkerstraat in Amsterdam, set in a quiet residential neighbourhood rather than a nightlife street. The food is cooked by a chef from Bordeaux.$b$,
       'https://www.parool.nl/uit-in-amsterdam/deze-chef-uit-bordeaux-staat-in-de-keuken-van-bar-francois-komt-er-ineens-een-franse-kerel-met-een-wijnbar-in-zo-n-woonwijk~ba9f8df9/',
       date '2026-12-16'
  from public.restaurants r where r.restaurant_code = 'rest_4413';

insert into public.restaurant_selection_categories (restaurant_id, category_id, position)
select r.id, c.id, 1
  from public.restaurants r join public.selection_categories c on c.slug = 'wine_bar'
 where r.restaurant_code = 'rest_4413';

do $post$ begin
  if (select count(*) from public.restaurants r
        join public.editorial_selections es on es.restaurant_id = r.id and es.removed_on is null
        join public.venue_about_starting_values s on s.venue_type = 'restaurant' and s.venue_id = r.id
        join public.restaurant_selection_categories k on k.restaurant_id = r.id and k.position = 1
       where r.restaurant_code = 'rest_4413'
         and r.inclusion_reason = 'editorial_selection' and r.michelin_stars is null) <> 1
  then raise exception 'Bar François incomplete'; end if;
  if exists (select 1 from public.venue_about_starting_values s join public.restaurants r on r.id = s.venue_id
              where r.restaurant_code = 'rest_4413'
                and (s.about_text ~ '[–—―−]' or s.about_text ~ '(^|\s)[-‐‑](\s|$)'
                     or s.about_text ~* '(michelin|bib gourmand|gault|millau|50 best|\mstarr?ed\M|\mstars?\M)'
                     or s.about_text ~* '\mkitchens?\M'))
  then raise exception 'the bio has a dash, an award word or "kitchen"'; end if;
end $post$;

commit;
