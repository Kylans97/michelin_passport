-- Adds Peps and Wijnbar Paulus (Amsterdam) to the catalogue and the
-- editorial Selection. Product owner, 2026-12-16 (in Dutch): add Peps
-- (Amsterdam), Bar François (Amsterdam, a wine bar) and wine bar Paulus
-- (Amsterdam) to the Mantelier Selection. Written 2026-12-16. NOT APPLIED.
-- QA id to be assigned when applied.
--
-- Complete under the owner's rule of 2026-12-02 ("Gelijk bio, prijs en
-- openingstijden meenemen als je dingen gaat toevoegen voortaan"). Values
-- and their sources: candidates_20261216_peps_francois_paulus.csv and
-- _evidence.csv. Never matched on name.
--
--   rest_4411 Peps: own site peps-amsterdam.nl; BAG pin for Bilderdijkstraat
--     158-H. Phone and Instagram (peps.amsterdam) from its own site. Cuisine
--     Spanish (editorial, its own "Spaanse Wijn- & Eetbar"). No hours: the
--     page says every day from 16:00 "tot laat"; its schema.org markup says
--     16:00 to 01:00. Held for the owner's call. No prices: tapas a la carte
--     only, no set menu. The only Peps found in Amsterdam.
--   rest_4412 Wijnbar Paulus: own site wijnbarpaulus.nl; BAG pin for
--     Ceintuurbaan 348-H. Instagram wijnbarpaulus from its own site. No
--     phone (its site gives an email only). No hours (no closing time
--     except Sunday). Prices stored as kind 'other', includes_drinks true:
--     Wine Experience 3 to 6 rounds EUR 22.50 to 47.50, Wine Flight EUR 17.50.
--     They set no price band. No cuisine (wine snacks, none stated).
--     Sinne (rest_0099, Ceintuurbaan 342, restaurantsinne.nl) sits 11 m
--     away: a different venue two doors down, excluded by code below.
--
--   HELD BACK, not in this file: Bar François (Douwes Dekkerstraat 22-H,
--     1053 SX). It has no website of its own: barfrancois.nl is a GoDaddy
--     "coming soon" placeholder in Spanish with no venue content, and the
--     only venue-run source is Instagram @bar_francois, which is not a
--     source for bio, hours or prices and cannot be confirmed by a site
--     link. Press says it opened September 2026. Nothing within 150 m of
--     its BAG pin (4.86581299, 52.36860724) on 2026-12-16.
--
-- Proposed Selection categories (no inserts: the table does not exist yet,
-- see docs/Architecture/SELECTION_CATEGORIES_PLAN.md; main first):
--   Peps: small_plates, wine_bar. "Spaanse Wijn- & Eetbar"; "flessen wijn
--     en een tafel vol tapas"; pinchos and sharing tapas on the menu.
--   Wijnbar Paulus: wine_bar. "Wijnen met een persoonlijk verhaal"; the
--     food is snacks to go with the wine.
--   Bar François (held back): wine_bar, to check. Instagram bio "bar à vin,
--     cave à manger" only.
--
-- Checked on production 2026-12-16 (read-only): highest code rest_4410;
-- none of the websites, phones or Instagram handles exists; nothing within
-- 150 m of the Peps pin; only Sinne near Paulus; Amsterdam resolves
-- (NL, region null). None of the three is in the MICHELIN Guide.

begin;

do $chk$ begin
  if exists (select 1 from public.restaurants where restaurant_code in ('rest_4411', 'rest_4412'))
  then raise exception 'a code already exists'; end if;
  if exists (select 1 from public.restaurants
              where website_url ilike any (array['%peps-amsterdam%', '%wijnbarpaulus%'])
                 or replace(phone, ' ', '') in ('+31641937346'))
  then raise exception 'a website or phone already exists'; end if;
  if exists (select 1 from public.venue_instagram_starting_values
              where lower(handle) in ('peps.amsterdam', 'wijnbarpaulus'))
  then raise exception 'an Instagram handle already exists'; end if;
  if exists (select 1 from public.restaurants
              where st_dwithin(location, st_setsrid(st_makepoint(4.87166942, 52.3675274), 4326)::geography, 150)
                 or (st_dwithin(location, st_setsrid(st_makepoint(4.89420695, 52.3530363), 4326)::geography, 150)
                     and restaurant_code <> 'rest_0099'))
  then raise exception 'a restaurant already sits within 150 m'; end if;
  if (select count(*) from public.cities where country_code = 'NL' and name = 'Amsterdam' and region is null) <> 1
  then raise exception 'Amsterdam does not resolve'; end if;
  if (select count(*) from public.cuisines where name = 'Spanish') <> 1
  then raise exception 'Spanish cuisine does not resolve'; end if;
end $chk$;

create temp table _new (code text, name text, city text, address text, lat float8, lon float8,
  website_url text, phone text, bio text, bio_source text, instagram text)
  on commit drop;

insert into _new values
  ('rest_4411', 'Peps', 'Amsterdam', 'Bilderdijkstraat 158H, 1053 LC Amsterdam', 52.3675274, 4.87166942,
   'https://peps-amsterdam.nl/', '+31641937346',
   $b$Peps is a Spanish wine and food bar on the Bilderdijkstraat in Amsterdam, a place where everything is allowed and nothing is required. Step in on a whim for a glass of sangria, or stay on with friends, bottles of wine and a table full of tapas, from the first drink through to dinner. Sit at the food bar, at a table or simply stand with a glass in hand, for five minutes or five hours.$b$,
   'https://peps-amsterdam.nl/', 'peps.amsterdam'),
  ('rest_4412', 'Wijnbar Paulus', 'Amsterdam', 'Ceintuurbaan 348H, 1072 GP Amsterdam', 52.3530363, 4.89420695,
   'https://www.wijnbarpaulus.nl/', null,
   $b$Wijnbar Paulus is a wine bar in the heart of De Pijp in Amsterdam, with a homely atmosphere and wines that each come with a personal story. Paul looks for underappreciated and little-known wines, from Hungarian Bull's Blood to kosher wine from Israel and orange wine from Georgia, beside a list of classic bottles. For a Wine Experience he pours half glasses in rounds, the same wine for the whole table, chosen from the colours you give him. Cheese, Iberico ham, flammkuchen and Paul's luxury plate come with the wine.$b$,
   'https://www.wijnbarpaulus.nl/wijntasting', 'wijnbarpaulus');

insert into public.restaurants
  (restaurant_code, name, michelin_stars, inclusion_reason, city_id, country_code,
   address, location, michelin_url, website_url, phone, cuisine_id, property_name, status)
select n.code, n.name, null, 'editorial_selection', c.id, 'NL', n.address,
       st_setsrid(st_makepoint(n.lon, n.lat), 4326)::geography,
       null, n.website_url, n.phone, null, null, 'open'
  from _new n join public.cities c on c.country_code = 'NL' and c.name = n.city and c.region is null;

insert into public.editorial_selections (restaurant_id, selected_on)
select r.id, date '2026-12-16' from _new n join public.restaurants r on r.restaurant_code = n.code;

insert into public.venue_about_starting_values (venue_type, venue_id, about_text, source_url, read_on)
select 'restaurant', r.id, n.bio, n.bio_source, date '2026-12-16'
  from _new n join public.restaurants r on r.restaurant_code = n.code;

-- Instagram handles, each linked from the venue's own homepage.
insert into public.venue_instagram_starting_values (venue_type, venue_id, handle, source_url, read_on)
select 'restaurant', r.id, n.instagram, n.website_url, date '2026-12-16'
  from _new n join public.restaurants r on r.restaurant_code = n.code;

-- Peps's cuisine, from its own words (editorial, as for Bar Berta).
insert into public.restaurant_cuisines (restaurant_id, cuisine_id, position, source, source_url, source_label, verified_on)
select r.id, cu.id, 1, 'editorial', 'https://peps-amsterdam.nl/', 'Spaanse Wijn- & Eetbar', date '2026-12-16'
  from public.restaurants r join public.cuisines cu on cu.name = 'Spanish'
 where r.restaurant_code = 'rest_4411';

update public.restaurants r set cuisine_id = cu.id
  from public.cuisines cu
 where cu.name = 'Spanish' and r.restaurant_code = 'rest_4411' and r.cuisine_id is null;

-- Wijnbar Paulus's wine tastings, as its own pages print them (euro signs
-- shown). Kind 'other' with drinks included, so they set no price band.
insert into public.restaurant_prices
  (restaurant_id, kind, menu_name, amount, currency, per_person, includes_drinks, courses,
   source_url, checked_on, certainty, set_by, set_at)
select r.id, 'other', p.menu_name, p.amount, 'EUR', null, true, null,
       p.source_url, date '2026-12-16', 'confirmed', null, now()
  from public.restaurants r
  cross join (values
    ('Wine Experience 3 rounds', 22.50, 'https://www.wijnbarpaulus.nl/wijntasting'),
    ('Wine Experience 4 rounds', 30.00, 'https://www.wijnbarpaulus.nl/wijntasting'),
    ('Wine Experience 5 rounds', 38.50, 'https://www.wijnbarpaulus.nl/wijntasting'),
    ('Wine Experience 6 rounds', 47.50, 'https://www.wijnbarpaulus.nl/wijntasting'),
    ('Wine Flight, 3 half glasses', 17.50,
     'https://www.wijnbarpaulus.nl/_files/ugd/bb34d4_2abb46a403424c6d98df266b5ba84631.pdf'))
    as p(menu_name, amount, source_url)
 where r.restaurant_code = 'rest_4412';

do $post$ begin
  if (select count(*) from public.restaurants r
        join public.editorial_selections es on es.restaurant_id = r.id and es.removed_on is null
        join public.venue_about_starting_values s on s.venue_type = 'restaurant' and s.venue_id = r.id
        join public.venue_instagram_starting_values i on i.venue_type = 'restaurant' and i.venue_id = r.id
       where r.restaurant_code in ('rest_4411', 'rest_4412')
         and r.inclusion_reason = 'editorial_selection' and r.michelin_stars is null) <> 2
  then raise exception 'not both complete'; end if;
  if (select count(*) from public.restaurant_cuisines c join public.restaurants r on r.id = c.restaurant_id
       where r.restaurant_code = 'rest_4411' and c.position = 1 and r.cuisine_id = c.cuisine_id) <> 1
  then raise exception 'Peps cuisine missing'; end if;
  if (select count(*) from public.restaurant_prices p join public.restaurants r on r.id = p.restaurant_id
       where r.restaurant_code = 'rest_4412') <> 5 then raise exception 'Paulus prices incomplete'; end if;
  if exists (select 1 from public.restaurant_price_bands b join public.restaurants r on r.id = b.restaurant_id
              where r.restaurant_code in ('rest_4411', 'rest_4412'))
  then raise exception 'a price band appeared'; end if;
  if exists (select 1 from public.venue_about_starting_values s join public.restaurants r on r.id = s.venue_id
              where r.restaurant_code in ('rest_4411', 'rest_4412')
                and (s.about_text ~ '[–—―−]' or s.about_text ~ '(^|\s)[-‐‑](\s|$)'
                     or s.about_text ~* '(michelin|bib gourmand|gault|millau|50 best|\mstarr?ed\M|\mstars?\M)'
                     or s.about_text ~* '\mkitchens?\M'))
  then raise exception 'a bio has a dash, an award word or "kitchen"'; end if;
end $post$;

commit;
