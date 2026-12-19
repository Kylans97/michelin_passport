-- Adds Ikaria Park, Wijnbar Clos and Barlotta (Amsterdam) to the catalogue
-- and the editorial Selection. Product owner, 2026-12-19 (in Dutch): add
-- Ikaria Park, restaurant Wolf Atelier, wijnbar Clos, Barlotta Amsterdam and
-- Roest Amsterdam. Written 2026-12-19. NOT APPLIED. QA id to be assigned
-- when applied.
--
-- Complete under the owner's rule of 2026-12-02. Values and their sources:
-- candidates_20261219_amsterdam_ikaria_clos_barlotta.csv and _evidence.csv.
-- Never matched on name.
--
--   rest_4414 Ikaria Park: own site ikariafood.com/park; BAG pin for
--     Bilderdijkpark 1A. Phone, hours (Wed to Sun, visible text and JSON-LD
--     agree) and Instagram ikariafood (the group's account, linked from its
--     own site) from its own pages. Cuisine Greek (editorial, its own "a
--     modern Greek restaurant"). No prices: a la carte only. Cafe
--     Binnenvisser (rest_4288, Bilderdijkstraat 36) sits 78 m away: a
--     different venue, excluded by code below. The sister coffee bar Ikaria
--     Kiosk is not added.
--   rest_4415 Wijnbar Clos: own site closamsterdam.nl; BAG pin for
--     Beukenplein 50. Phone, hours (Tue to Sun) and Instagram closamsterdam
--     from its own site. Prices: its "Najaars menu", a set menu ordered per
--     table, 3, 4 and 5 courses at 45, 55 and 65 (bare amounts, NL, euros).
--     No cuisine (none stated). Restobar Massalia (rest_4233, Beukenplein 21)
--     sits 53 m away: a different venue across the square, excluded by code.
--   rest_4416 Barlotta: own site barlotta.nl (images only) and the Zenchef
--     booking page it embeds, for name, address and the words of the bio;
--     BAG pin for Conradstraat 142. Hours from its own hours image (Tue to
--     Sat 17:00 to 00:00). Phone from its tel: link, shared with its sister
--     Café Barlotta (Czaar Peterstraat 173, not added). Instagram
--     barlotta.amsterdam from its own site. No prices: a la carte only. No
--     cuisine: "Mediterranean" is its own word but the catalogue has no such
--     cuisine.
--
--   NOT ADDED:
--   Wolf Atelier is already in the catalogue and the Selection: rest_4239,
--     selected 2026-11-29, with bio, hours, prices, Modern French and the
--     gastronomic category. Nothing to add.
--   Roest (roest-amsterdam.nl), held back: its own site prints "Jacob
--     Bontiusplaats 1, 1018 LG", which the BAG does not hold (Jacob
--     Bontiusplaats runs 2 to 52, postcode 1018LL; 1018LG is VOC-kade), and
--     an old Facebook page says 1018 PL. No pin without a confirmed address.
--
-- Selection categories (main first): Ikaria Park small_plates, bistro
-- ("mezze and sharing plates", a la carte, brunch); Wijnbar Clos wine_bar,
-- bistro (a wine bar with a la carte and a set menu); Barlotta small_plates
-- ("zet de tafel vol met lekkere gerechten om te delen").
--
-- Checked on production 2026-12-19 (read-only): highest code rest_4413;
-- none of the websites, phones or Instagram handles exists; only the two
-- neighbours above within 150 m; Amsterdam resolves (NL, region null);
-- Greek resolves. None of the three is in the MICHELIN Guide.

begin;

do $chk$ begin
  if exists (select 1 from public.restaurants where restaurant_code in ('rest_4414', 'rest_4415', 'rest_4416'))
  then raise exception 'a code already exists'; end if;
  if exists (select 1 from public.restaurants
              where website_url ilike any (array['%ikariafood%', '%ikariapark%', '%closamsterdam%', '%barlotta%'])
                 or replace(phone, ' ', '') in ('+31683456887', '+31207733043', '+31202331257'))
  then raise exception 'a website or phone already exists'; end if;
  if exists (select 1 from public.venue_instagram_starting_values
              where lower(handle) in ('ikariafood', 'closamsterdam', 'barlotta.amsterdam'))
  then raise exception 'an Instagram handle already exists'; end if;
  if exists (select 1 from public.restaurants
              where (st_dwithin(location, st_setsrid(st_makepoint(4.87013196, 52.3722033), 4326)::geography, 150)
                     and restaurant_code <> 'rest_4288')
                 or (st_dwithin(location, st_setsrid(st_makepoint(4.91803442, 52.35671026), 4326)::geography, 150)
                     and restaurant_code <> 'rest_4233')
                 or st_dwithin(location, st_setsrid(st_makepoint(4.93099823, 52.37145364), 4326)::geography, 150))
  then raise exception 'a restaurant already sits within 150 m'; end if;
  if (select count(*) from public.cities where country_code = 'NL' and name = 'Amsterdam' and region is null) <> 1
  then raise exception 'Amsterdam does not resolve'; end if;
  if (select count(*) from public.cuisines where name = 'Greek') <> 1
  then raise exception 'Greek cuisine does not resolve'; end if;
  if (select count(*) from public.selection_categories where slug in ('small_plates', 'bistro', 'wine_bar')) <> 3
  then raise exception 'a Selection category does not resolve'; end if;
end $chk$;

create temp table _new (code text, name text, city text, address text, lat float8, lon float8,
  website_url text, phone text, bio text, bio_source text, instagram text)
  on commit drop;

insert into _new values
  ('rest_4414', 'Ikaria Park', 'Amsterdam', 'Bilderdijkpark 1A, 1052 RZ Amsterdam', 52.3722033, 4.87013196,
   'https://www.ikariafood.com/park', '+31683456887',
   $b$Ikaria Park is a modern Greek restaurant at the Bilderdijkpark in Amsterdam Oud-West, named after the Greek island known for the long lives of its people. Its menu is built on what sustains the islanders: seasonal vegetables, ancient grains, olive oil and wild-caught fish, with produce from local farmers and Greek makers. Mezze and sharing plates, saganaki and slow-cooked Greek classics come to the table at dinner and weekend brunch, with natural wines and a terrace in the park.$b$,
   'https://www.ikariafood.com/park', 'ikariafood'),
  ('rest_4415', 'Wijnbar Clos', 'Amsterdam', 'Beukenplein 50, 1091 ML Amsterdam', 52.35671026, 4.91803442,
   'https://closamsterdam.nl/', '+31207733043',
   $b$Wijnbar Clos is a wine bar and restaurant on the Beukenplein in Amsterdam Oost. A clos is a walled vineyard, and at the heart of the bar a walled wine room holds more than a hundred wines, all from small winegrowers and family estates. The changing menu takes its cue from the regions those growers work in, with creative dishes à la carte or a set menu ordered for the whole table, and a large terrace with more than sixty seats.$b$,
   'https://closamsterdam.nl/ons-verhaal', 'closamsterdam'),
  ('rest_4416', 'Barlotta', 'Amsterdam', 'Conradstraat 142, 1018 NM Amsterdam', 52.37145364, 4.93099823,
   'https://barlotta.nl/home/', '+31202331257',
   $b$Barlotta is a Mediterranean restaurant and bar on the Conradstraat in Amsterdam, a place where everything is allowed and nothing is required. Come for a good glass of wine with bar bites, or stay for dinner and fill the table with dishes to share, from charcuterie and antipasti to North Sea sole and entrecôte. End the evening with a cocktail at the bar or an affogato.$b$,
   'https://bookings.zenchef.com/results?rid=382164', 'barlotta.amsterdam');

insert into public.restaurants
  (restaurant_code, name, michelin_stars, inclusion_reason, city_id, country_code,
   address, location, michelin_url, website_url, phone, cuisine_id, property_name, status)
select n.code, n.name, null, 'editorial_selection', c.id, 'NL', n.address,
       st_setsrid(st_makepoint(n.lon, n.lat), 4326)::geography,
       null, n.website_url, n.phone, null, null, 'open'
  from _new n join public.cities c on c.country_code = 'NL' and c.name = n.city and c.region is null;

insert into public.editorial_selections (restaurant_id, selected_on)
select r.id, date '2026-12-19' from _new n join public.restaurants r on r.restaurant_code = n.code;

insert into public.venue_about_starting_values (venue_type, venue_id, about_text, source_url, read_on)
select 'restaurant', r.id, n.bio, n.bio_source, date '2026-12-19'
  from _new n join public.restaurants r on r.restaurant_code = n.code;

-- Instagram handles, each linked from the venue's own site.
insert into public.venue_instagram_starting_values (venue_type, venue_id, handle, source_url, read_on)
select 'restaurant', r.id, n.instagram, n.website_url, date '2026-12-19'
  from _new n join public.restaurants r on r.restaurant_code = n.code;

-- Ikaria Park's cuisine, from its own words (editorial).
insert into public.restaurant_cuisines (restaurant_id, cuisine_id, position, source, source_url, source_label, verified_on)
select r.id, cu.id, 1, 'editorial', 'https://www.ikariafood.com/park', 'a modern Greek restaurant', date '2026-12-19'
  from public.restaurants r join public.cuisines cu on cu.name = 'Greek'
 where r.restaurant_code = 'rest_4414';

update public.restaurants r set cuisine_id = cu.id
  from public.cuisines cu
 where cu.name = 'Greek' and r.restaurant_code = 'rest_4414' and r.cuisine_id is null;

-- Opening hours as each venue prints them (weekday 1 = Monday). A closing
-- time at or after midnight is stored as that clock time.
insert into public.restaurant_opening_hours (restaurant_id, weekday, slot, opens_at, closes_at, updated_at, updated_by)
select r.id, h.weekday, 1, h.opens_at, h.closes_at, now(), null
  from public.restaurants r
  join (values
    ('rest_4414', 3, time '17:00', time '23:00'), ('rest_4414', 4, time '17:00', time '23:00'),
    ('rest_4414', 5, time '17:00', time '00:00'), ('rest_4414', 6, time '12:00', time '00:00'),
    ('rest_4414', 7, time '12:00', time '21:00'),
    ('rest_4415', 2, time '17:00', time '23:00'), ('rest_4415', 3, time '17:00', time '23:00'),
    ('rest_4415', 4, time '17:00', time '00:00'), ('rest_4415', 5, time '15:00', time '01:00'),
    ('rest_4415', 6, time '15:00', time '01:00'), ('rest_4415', 7, time '15:00', time '22:00'),
    ('rest_4416', 2, time '17:00', time '00:00'), ('rest_4416', 3, time '17:00', time '00:00'),
    ('rest_4416', 4, time '17:00', time '00:00'), ('rest_4416', 5, time '17:00', time '00:00'),
    ('rest_4416', 6, time '17:00', time '00:00'))
    as h(code, weekday, opens_at, closes_at) on h.code = r.restaurant_code;

-- Wijnbar Clos's autumn set menu, as its own page prints it (bare amounts:
-- NL, so euros). Per person and drinks not stated.
insert into public.restaurant_prices
  (restaurant_id, kind, menu_name, amount, currency, per_person, includes_drinks, courses,
   source_url, checked_on, certainty, set_by, set_at)
select r.id, 'dinner_menu', p.menu_name, p.amount, 'EUR', null, null, p.courses,
       'https://closamsterdam.nl/menu/diner', date '2026-12-19', 'confirmed', null, now()
  from public.restaurants r
  cross join (values
    ('Najaars menu, 3 gangen', 45.00, 3),
    ('Najaars menu, 4 gangen', 55.00, 4),
    ('Najaars menu, 5 gangen (inclusief kaas)', 65.00, 5))
    as p(menu_name, amount, courses)
 where r.restaurant_code = 'rest_4415';

-- Selection categories, main first.
insert into public.restaurant_selection_categories (restaurant_id, category_id, position)
select r.id, c.id, x.position
  from (values ('rest_4414', 'small_plates', 1), ('rest_4414', 'bistro', 2),
               ('rest_4415', 'wine_bar', 1), ('rest_4415', 'bistro', 2),
               ('rest_4416', 'small_plates', 1)) as x(code, slug, position)
  join public.restaurants r on r.restaurant_code = x.code
  join public.selection_categories c on c.slug = x.slug;

do $post$ begin
  if (select count(*) from public.restaurants r
        join public.editorial_selections es on es.restaurant_id = r.id and es.removed_on is null
        join public.venue_about_starting_values s on s.venue_type = 'restaurant' and s.venue_id = r.id
        join public.venue_instagram_starting_values i on i.venue_type = 'restaurant' and i.venue_id = r.id
       where r.restaurant_code in ('rest_4414', 'rest_4415', 'rest_4416')
         and r.inclusion_reason = 'editorial_selection' and r.michelin_stars is null) <> 3
  then raise exception 'not all three complete'; end if;
  if (select count(*) from public.restaurant_cuisines c join public.restaurants r on r.id = c.restaurant_id
       where r.restaurant_code = 'rest_4414' and c.position = 1 and r.cuisine_id = c.cuisine_id) <> 1
  then raise exception 'Ikaria Park cuisine missing'; end if;
  if (select count(*) from public.restaurant_opening_hours h join public.restaurants r on r.id = h.restaurant_id
       where r.restaurant_code in ('rest_4414', 'rest_4415', 'rest_4416')) <> 16
  then raise exception 'opening hours incomplete'; end if;
  if (select count(*) from public.restaurant_prices p join public.restaurants r on r.id = p.restaurant_id
       where r.restaurant_code = 'rest_4415') <> 3 then raise exception 'Clos prices incomplete'; end if;
  if (select count(*) from public.restaurant_selection_categories x join public.restaurants r on r.id = x.restaurant_id
       where r.restaurant_code in ('rest_4414', 'rest_4415', 'rest_4416')) <> 5
  then raise exception 'Selection categories incomplete'; end if;
  if exists (select 1 from public.venue_about_starting_values s join public.restaurants r on r.id = s.venue_id
              where r.restaurant_code in ('rest_4414', 'rest_4415', 'rest_4416')
                and (s.about_text ~ '[–—―−]' or s.about_text ~ '(^|\s)[-‐‑](\s|$)'
                     or s.about_text ~* '(michelin|bib gourmand|gault|millau|50 best|\mstarr?ed\M|\mstars?\M)'
                     or s.about_text ~* '\mkitchens?\M'))
  then raise exception 'a bio has a dash, an award word or "kitchen"'; end if;
end $post$;

commit;
