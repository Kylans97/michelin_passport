-- Adds Jus & Pepper and Bar Bet (Utrecht) and Bistro LOF (Leersum) to the
-- catalogue and the editorial Selection. Product owner, 2026-12-02: "kan je
-- de restaurants Jus & Pepper en Bar Bet kunnen toevoegen aan de Mantelier
-- selection, zitten in Utrecht" and "kan je bistro Lof ook toevoegen, zit in
-- Leersum op hetzelfde landgoed als Voltaire". Written 2026-12-02. QA-609.
--
-- First additions under the owner's rule of the same day ("Gelijk bio, prijs
-- en openingstijden meenemen als je dingen gaat toevoegen voortaan"): each
-- comes with its bio as a starting value, its prices and its hours where the
-- venue's own site gives them. Values and their sources:
-- candidates_20261202_utrecht_leersum.csv and _evidence.csv.
--
--   rest_4408 Jus & Pepper: own site; BAG pin. Hours from the site footer
--     (the contact page says Wednesday instead of Tuesday; the current menu
--     sells Tuesday dinner). Prices held: its menu prints amounts with no
--     currency sign (QA-609).
--   rest_4409 Bar Bet: own site; BAG pin for Wed 1-1. No hours (it gives no
--     closing times). Prices held, same reason.
--   rest_4410 Bistro LOF: own page on the estate's site; MICHELIN cuisine
--     Modern French and MICHELIN's pin (BAG's Broekhuizerlaan 2 is the main
--     house, Voltaire's pin). property_name Parc Broekhuizen (not in hotels).
--     No hours (no closing time; MICHELIN differs). Prices stored: surprise
--     menu 3 courses EUR 57.50, 4 courses EUR 75.
--
-- Checked on production 2026-12-02: none of the websites or phones exists;
-- nothing within 150 m of the Utrecht pins; Voltaire about 150 m from
-- LOF's; highest code rest_4407. Neither Utrecht venue is in MICHELIN.
-- Never matched on name.
--
-- APPLIED 2026-12-02, read back: three rows in the Selection with bios,
-- seven hour rows for rest_4408, LOF's cuisine and band 1.

begin;

do $chk$ begin
  if exists (select 1 from public.restaurants where restaurant_code in ('rest_4408', 'rest_4409', 'rest_4410'))
  then raise exception 'a code already exists'; end if;
  if exists (select 1 from public.restaurants
              where website_url ilike any (array['%jusenpepper%', '%bar-bet.nl%', '%bistro-lof%'])
                 or replace(phone, ' ', '') in ('+31302021036', '+31302023443', '+31343745868'))
  then raise exception 'a website or phone already exists'; end if;
  if exists (select 1 from public.restaurants
              where st_dwithin(location, st_setsrid(st_makepoint(5.12384452, 52.08660768), 4326)::geography, 150)
                 or st_dwithin(location, st_setsrid(st_makepoint(5.12143727, 52.08979939), 4326)::geography, 150)
                 or (st_dwithin(location, st_setsrid(st_makepoint(5.4019787, 52.0080239), 4326)::geography, 150)
                     and restaurant_code <> 'rest_0116'))
  then raise exception 'a restaurant already sits within 150 m'; end if;
  if (select count(*) from public.cities where country_code = 'NL' and name in ('Utrecht', 'Leersum') and region is null) <> 2
  then raise exception 'Utrecht or Leersum does not resolve'; end if;
end $chk$;

create temp table _new (code text, name text, city text, address text, lat float8, lon float8,
  website_url text, phone text, michelin_url text, cuisine_id int, property_name text, bio text, bio_source text)
  on commit drop;

insert into _new values
  ('rest_4408', 'Jus & Pepper', 'Utrecht', 'Lange Nieuwstraat 71, 3512 PE Utrecht', 52.08660768, 5.12384452,
   'https://www.jusenpepper.nl/', '+31302021036', null, null, null,
   $b$Jus & Pepper is an accessible fine dining bistro in the centre of Utrecht, where French cooking is at the heart of the menu, refined with subtle Asian accents. In a warm, living room atmosphere the focus is on quality, personal service and long, unhurried dinners, with attention to flavour and to wasting nothing. The seasonal surprise menu comes with carefully chosen, affordable wines. Chef Tjade and host Patty met at Hotel De L'Europe and cooked together for guests at home during the pandemic before opening a restaurant of their own.$b$,
   'https://www.jusenpepper.nl/'),
  ('rest_4409', 'Bar Bet', 'Utrecht', 'Wed 1, 3512 JH Utrecht', 52.08979939, 5.12143727,
   'https://bar-bet.nl/', '+31302023443', null, null, null,
   $b$Bar Bet is a bar and restaurant with plenty of wine and small dishes on the Wed in Utrecht: upstairs by the open kitchen, downstairs at the bar, or outside on 't Wed. The kitchen cooks with the season, so the menu changes often; order freely or let the chef choose four or five courses for the table. The wine list holds around 250 bottles and 30 wines by the glass, from classics to natural and biodynamic producers and unexpected finds. Come for a glass of wine, a full dinner or anything in between; booking is possible, and walking in is too.$b$,
   'https://bar-bet.nl/'),
  ('rest_4410', 'Bistro LOF', 'Leersum', 'Broekhuizerlaan 2, 3956 NS Leersum', 52.0080239, 5.4019787,
   'https://parcbroekhuizen.nl/eten-drinken/bistro-lof/', '+31343745868',
   'https://guide.michelin.com/en/utrecht/leersum/restaurant/bistro-lof', 241, 'Parc Broekhuizen',
   $b$Bistro LOF, short for Local Organic Farm, is the relaxed restaurant of the Parc Broekhuizen estate in Leersum, beside the kitchen garden. It serves lunch, drinks and dinner, with a seasonal surprise menu and an à la carte menu built on local, pure ingredients. Since the summer of 2025 chef Zoë Jonker has led the kitchen, after years in fine dining kitchens including Ciel Bleu, The Jane and Oud Sluis, and after running her own restaurant, Sal do Mar in Rhenen, with her husband Ralph.$b$,
   'https://parcbroekhuizen.nl/eten-drinken/bistro-lof/');

insert into public.restaurants
  (restaurant_code, name, michelin_stars, inclusion_reason, city_id, country_code,
   address, location, michelin_url, website_url, phone, cuisine_id, property_name, status)
select n.code, n.name, null, 'editorial_selection', c.id, 'NL', n.address,
       st_setsrid(st_makepoint(n.lon, n.lat), 4326)::geography,
       n.michelin_url, n.website_url, n.phone, n.cuisine_id, n.property_name, 'open'
  from _new n join public.cities c on c.country_code = 'NL' and c.name = n.city and c.region is null;

insert into public.editorial_selections (restaurant_id, selected_on)
select r.id, date '2026-12-02' from _new n join public.restaurants r on r.restaurant_code = n.code;

insert into public.venue_about_starting_values (venue_type, venue_id, about_text, source_url, read_on)
select 'restaurant', r.id, n.bio, n.bio_source, date '2026-12-02'
  from _new n join public.restaurants r on r.restaurant_code = n.code;

insert into public.restaurant_cuisines (restaurant_id, cuisine_id, position, source, source_url, source_label, verified_on)
select r.id, 241, 1, 'michelin', 'https://guide.michelin.com/en/utrecht/leersum/restaurant/bistro-lof',
       'Modern French', date '2026-12-02'
  from public.restaurants r where r.restaurant_code = 'rest_4410';

-- Jus & Pepper's week, from its own site: dinner Tuesday to Saturday
-- 17:30 to 22:00, lunch Friday and Saturday 12:00 to 17:00.
insert into public.restaurant_opening_hours (restaurant_id, weekday, slot, opens_at, closes_at, updated_at, updated_by)
select r.id, h.weekday, h.slot, h.opens_at, h.closes_at, now(), null
  from public.restaurants r
  cross join (values (2, 1, time '17:30', time '22:00'),
                     (3, 1, time '17:30', time '22:00'),
                     (4, 1, time '17:30', time '22:00'),
                     (5, 1, time '12:00', time '17:00'), (5, 2, time '17:30', time '22:00'),
                     (6, 1, time '12:00', time '17:00'), (6, 2, time '17:30', time '22:00'))
              as h(weekday, slot, opens_at, closes_at)
 where r.restaurant_code = 'rest_4408';

-- Bistro LOF's surprise menu, as its own page prints it (euro signs shown).
insert into public.restaurant_prices
  (restaurant_id, kind, menu_name, amount, currency, per_person, includes_drinks, courses,
   source_url, checked_on, certainty, set_by, set_at)
select r.id, 'dinner_menu', p.menu_name, p.amount, 'EUR', null, null, p.courses,
       'https://parcbroekhuizen.nl/eten-drinken/bistro-lof/', date '2026-12-02', 'confirmed', null, now()
  from public.restaurants r
  cross join (values ('Verrassingsmenu 3 gangen', 57.50, 3), ('Verrassingsmenu 4 gangen', 75.00, 4))
              as p(menu_name, amount, courses)
 where r.restaurant_code = 'rest_4410';

do $post$ begin
  if (select count(*) from public.restaurants r
        join public.editorial_selections es on es.restaurant_id = r.id and es.removed_on is null
        join public.venue_about_starting_values s on s.venue_type = 'restaurant' and s.venue_id = r.id
       where r.restaurant_code in ('rest_4408', 'rest_4409', 'rest_4410')) <> 3
  then raise exception 'not all three complete'; end if;
  if (select count(*) from public.restaurant_opening_hours h join public.restaurants r on r.id = h.restaurant_id
       where r.restaurant_code = 'rest_4408') <> 7 then raise exception 'Jus & Pepper hours incomplete'; end if;
  if (select band from public.restaurant_price_bands b join public.restaurants r on r.id = b.restaurant_id
       where r.restaurant_code = 'rest_4410') is distinct from 1 then raise exception 'Bistro LOF band is not 1'; end if;
  if exists (select 1 from public.venue_about_starting_values s join public.restaurants r on r.id = s.venue_id
              where r.restaurant_code in ('rest_4408', 'rest_4409', 'rest_4410')
                and (s.about_text ~ '[–—―−]' or s.about_text ~ '(^|\s)[-‐‑](\s|$)'
                     or s.about_text ~* '(michelin|bib gourmand|gault|millau|50 best|\mstarr?ed\M|\mstars?\M)'))
  then raise exception 'a bio has a dash or an award word'; end if;
end $post$;

commit;
