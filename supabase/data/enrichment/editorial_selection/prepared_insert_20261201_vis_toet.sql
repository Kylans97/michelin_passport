-- Adds Vis aan de Schelde (Scheldeplein 4) and Toet (Europaplein 67), both
-- Amsterdam Zuid, to the catalogue and the editorial Selection, with bios as
-- starting values and MICHELIN's cuisines. Product owner, 2026-12-01: "Ik
-- wil vis aan de schelde uit Amsterdam ook toevoegen aan de Mantelier
-- selection" and "En Toet ook in Amsterdam". Written 2026-12-01. QA-606.
--
-- Values from candidates_20261201_visaandeschelde.csv and
-- candidates_20261201_toet.csv (evidence beside each), read 2026-12-01 on
-- each venue's own site, its MICHELIN page and the BAG (PDOK), exact on
-- street, number and postcode for both. Both are listed by MICHELIN without
-- a star: no award, cuisines with source michelin.
--   Vis aan de Schelde: its site writes both "Visaandeschelde" (body, and
--     MICHELIN) and "Vis aan de Schelde" (page title); stored as the latter,
--     the way people search for it. Fish and Seafood. Phone from its own
--     site, the same as MICHELIN's. Its blog says it holds no star; nothing
--     found says it ever did, so nothing is recorded about a past star.
--   Toet: Mediterranean Cuisine and Modern Cuisine per MICHELIN; its own
--     site calls it a bistro with French influences, which the bio follows.
--     Postcode 1078 GW from the BAG and MICHELIN (its site shows none in
--     text). Its link to Troef is not stated on its own site, so not in the
--     bio.
--
-- Checked on production 2026-12-01: nothing with these phones, websites or
-- MICHELIN pages, nothing within 150 m, highest code rest_4289. Never
-- matched on name.
--
-- APPLIED 2026-12-01, read back.

begin;

do $chk$ begin
  if exists (select 1 from public.restaurants where restaurant_code in ('rest_4290', 'rest_4291'))
  then raise exception 'a code is already taken'; end if;
  if exists (select 1 from public.restaurants r
              where exists (select 1 from (values
                (st_setsrid(st_makepoint(4.89038158, 52.34467068), 4326)::geography),
                (st_setsrid(st_makepoint(4.89257969, 52.34264353), 4326)::geography)) p(pt)
                where st_dwithin(r.location, p.pt, 150)))
  then raise exception 'a restaurant already sits within 150 m'; end if;
end $chk$;

with inserted as (
  insert into public.restaurants
    (restaurant_code, name, michelin_stars, inclusion_reason, city_id, country_code,
     address, location, michelin_url, website_url, phone, cuisine_id, status)
  values
    ('rest_4290', 'Vis aan de Schelde', null, 'editorial_selection', '3736b37d-e6b0-4786-b427-e85f5a47be16', 'NL',
     'Scheldeplein 4, 1078 GR Amsterdam', st_setsrid(st_makepoint(4.89038158, 52.34467068), 4326)::geography,
     'https://guide.michelin.com/en/noord-holland/amsterdam/restaurant/visaandeschelde', 'https://visaandeschelde.nl/', '+31206751583', 366, 'open'),
    ('rest_4291', 'Toet', null, 'editorial_selection', '3736b37d-e6b0-4786-b427-e85f5a47be16', 'NL',
     'Europaplein 67, 1078 GW Amsterdam', st_setsrid(st_makepoint(4.89257969, 52.34264353), 4326)::geography,
     'https://guide.michelin.com/en/noord-holland/amsterdam/restaurant/toet-amsterdam', 'https://www.toetamsterdam.nl/', '+31625453120', 392, 'open')
  returning id, restaurant_code
),
selected as (
  insert into public.editorial_selections (restaurant_id, selected_on)
  select id, date '2026-12-01' from inserted
),
cuisines as (
  insert into public.restaurant_cuisines (restaurant_id, cuisine_id, position, source, source_url, source_label, verified_on)
  select i.id, c.cuisine_id, c.position, 'michelin', c.url, c.label, date '2026-12-01'
  from inserted i
  join (values
    ('rest_4290', 366, 1, 'Fish and Seafood', 'https://guide.michelin.com/en/noord-holland/amsterdam/restaurant/visaandeschelde'),
    ('rest_4291', 392, 1, 'Mediterranean Cuisine', 'https://guide.michelin.com/en/noord-holland/amsterdam/restaurant/toet-amsterdam'),
    ('rest_4291', 395, 2, 'Modern Cuisine', 'https://guide.michelin.com/en/noord-holland/amsterdam/restaurant/toet-amsterdam')
  ) as c(code, cuisine_id, position, label, url) on c.code = i.restaurant_code
)
insert into public.venue_about_starting_values (venue_type, venue_id, about_text, source_url, read_on)
select 'restaurant', i.id, b.about_text, b.source_url, date '2026-12-01'
from inserted i
join (values
  ('rest_4290', $b$Vis aan de Schelde is a seafood restaurant on the Scheldeplein in the Rivierenbuurt of Amsterdam Zuid, next to the RAI, and takes its name from the square. Under restaurateur Michiel Deenik the kitchen works with daily fresh fish and seasonal produce; almost all of the fish comes from the North Sea and arrives whole, to be cut up in house so that nothing goes to waste. The menu changes with the seasons and brings oysters, lobster and fruits de mer alongside signature dishes that never leave the card, with a wine list in which the Old World leads. In the summer months guests can sit outside on the terrace on the Scheldeplein.$b$, 'https://visaandeschelde.nl/'),
  ('rest_4291', $b$Toet is a bistro on Europaplein in Amsterdam, where an à la carte menu from chef Raymond Plat brings together French influences and creative flavours. The room is built around an open kitchen and its own wine room, with a relaxed atmosphere and dishes such as eel from Giethoorn. Groups can share a menu of the house's signature dishes, upstairs in a private dining room on the first floor or at Entre Nous, a more intimate private dining room just around the corner.$b$, 'https://www.toetamsterdam.nl/')
) as b(code, about_text, source_url) on b.code = i.restaurant_code;

do $post$ begin
  if (select count(*) from public.restaurants r
        join public.editorial_selections es on es.restaurant_id = r.id and es.removed_on is null
        join public.venue_about_starting_values s on s.venue_type = 'restaurant' and s.venue_id = r.id
       where r.restaurant_code in ('rest_4290', 'rest_4291')) <> 2
  then raise exception 'expected 2 selected restaurants with a bio'; end if;
  if (select count(*) from public.restaurant_cuisines rc join public.restaurants r on r.id = rc.restaurant_id
       where r.restaurant_code in ('rest_4290', 'rest_4291')) <> 3
  then raise exception 'expected 3 cuisine rows'; end if;
  if exists (select 1 from public.venue_about_starting_values s join public.restaurants r on r.id = s.venue_id
              where r.restaurant_code in ('rest_4290', 'rest_4291')
                and (s.about_text ~ '[\u2013\u2014\u2015\u2212]' or s.about_text ~ '(^|\s)[-\u2010\u2011](\s|$)'
                     or s.about_text ~* '(michelin|bib gourmand|gault|millau|50 best|\mstarr?ed\M|\mstars?\M)'))
  then raise exception 'a bio has a dash or an award word'; end if;
end $post$;

commit;
