-- Adds Bottleshop, KID and Cafe Binnenvisser (all Amsterdam) to the
-- catalogue and to the editorial Selection, with their bios as starting
-- values. Requested by the product owner on 2026-11-30: "Kan je
-- bottleshop, KID en Binnenvisser toevoegen aan de mantelier selection?
-- Alle 3 in Amsterdam". Written 2026-11-30. QA-604.
--
-- Values from candidates_20261130b.csv (evidence in
-- candidates_20261130b_evidence.csv), each read on the venue's own site
-- 2026-11-30 and pinned on the BAG address (PDOK), which matched street,
-- number and postcode exactly for all three. None is listed by MICHELIN,
-- so no cuisine rows and no award. Names as the venues write them on
-- their own sites (Bottleshop, KID, Cafe Binnenvisser without the accent).
-- KID's address from its own site (Frederik Hendrikplantsoen 36);
-- secondary sources also name Oosterdoksstraat (its earlier home) and
-- Ruysdaelkade. KID and Cafe Binnenvisser give no phone on their sites.
-- Cafe Binnenvisser's postcode comes from the BAG; its site gives none.
--
-- Checks read on production 2026-11-30: nothing with the same phone or
-- website domain, nothing within 150 m, highest code rest_4285. Never
-- matched on name. One transaction; it stops if a code is taken.
--
-- APPLIED 2026-11-30 on the product owner's request: rest_4286 to rest_4288,
-- all three in the Selection from 2026-11-30 with their bios, read back.

begin;

do $chk$ begin
  if exists (select 1 from public.restaurants where restaurant_code in ('rest_4286', 'rest_4287', 'rest_4288'))
  then raise exception 'a code is already taken'; end if;
  if exists (select 1 from public.restaurants r
              where exists (select 1 from (values
                (st_setsrid(st_makepoint(4.91153484, 52.35460231), 4326)::geography),
                (st_setsrid(st_makepoint(4.87703337, 52.37988178), 4326)::geography),
                (st_setsrid(st_makepoint(4.87040422, 52.37152142), 4326)::geography)) p(pt)
                where st_dwithin(r.location, p.pt, 150)))
  then raise exception 'a restaurant already sits within 150 m'; end if;
end $chk$;

with inserted as (
  insert into public.restaurants
    (restaurant_code, name, michelin_stars, inclusion_reason, city_id, country_code,
     address, location, website_url, phone, status)
  values
    ('rest_4286', 'Bottleshop', null, 'editorial_selection', '3736b37d-e6b0-4786-b427-e85f5a47be16', 'NL',
     'Wibautstraat 130, 1091 GP Amsterdam',
     st_setsrid(st_makepoint(4.91153484, 52.35460231), 4326)::geography,
     'https://bottleshopams.nl/', '+31202339511', 'open'),
    ('rest_4287', 'KID', null, 'editorial_selection', '3736b37d-e6b0-4786-b427-e85f5a47be16', 'NL',
     'Frederik Hendrikplantsoen 36, 1052 XS Amsterdam',
     st_setsrid(st_makepoint(4.87703337, 52.37988178), 4326)::geography,
     'https://kidamsterdam.com/', null, 'open'),
    ('rest_4288', 'Cafe Binnenvisser', null, 'editorial_selection', '3736b37d-e6b0-4786-b427-e85f5a47be16', 'NL',
     'Bilderdijkstraat 36, 1052 NB Amsterdam',
     st_setsrid(st_makepoint(4.87040422, 52.37152142), 4326)::geography,
     'https://binnenvisser.nl/', null, 'open')
  returning id, restaurant_code
),
selected as (
  insert into public.editorial_selections (restaurant_id, selected_on)
  select id, date '2026-11-30' from inserted
  returning restaurant_id
)
insert into public.venue_about_starting_values (venue_type, venue_id, about_text, source_url, read_on)
select 'restaurant', i.id, b.about_text, b.source_url, date '2026-11-30'
from inserted i
join (values
  ('rest_4286', $b$Bottleshop is a wine bar and modern neighbourhood restaurant on Wibautstraat in Amsterdam, working from a food menu and a bottle list under its own motto of being conventionally incorrect. Larger parties share a menu of several courses drawn from the best of the regular menu, and the first floor can be taken over for groups.$b$, 'https://bottleshopams.nl/'),
  ('rest_4287', $b$KID is an Amsterdam restaurant on Frederik Hendrikplantsoen built around a taste of childhood: comfort and the feelings people grow up with, nostalgic at heart yet shaped by the present. It serves coffee, lunch and dinner, with a separate drinks menu.$b$, 'https://kidamsterdam.com/'),
  ('rest_4288', $b$Cafe Binnenvisser is a buzzing café on Bilderdijkstraat that pairs natural wines with comfort food and leaves the formality of a traditional dining room behind. Music plays, the lights stay low, and the kitchen serves a seasonal à la carte and set menu centred on vegetable-forward dishes. The wine selection favours small producers who farm sustainably and work with little or no intervention in the cellar, and some cuvées are aged in the café's own climate-controlled cellar before release.$b$, 'https://binnenvisser.nl/')
) as b(code, about_text, source_url) on b.code = i.restaurant_code;

do $post$ begin
  if (select count(*) from public.restaurants r
        join public.editorial_selections es on es.restaurant_id = r.id and es.removed_on is null
        join public.venue_about_starting_values s on s.venue_type = 'restaurant' and s.venue_id = r.id
       where r.restaurant_code in ('rest_4286', 'rest_4287', 'rest_4288')) <> 3
  then raise exception 'expected 3 selected restaurants with a bio'; end if;
  if exists (select 1 from public.venue_about_starting_values s join public.restaurants r on r.id = s.venue_id
              where r.restaurant_code in ('rest_4286', 'rest_4287', 'rest_4288')
                and (s.about_text ~ '[–—―−]' or s.about_text ~ '(^|\s)[-‐‑](\s|$)'
                     or s.about_text ~* '(michelin|bib gourmand|gault|millau|50 best|\mstarr?ed\M|\mstars?\M)'))
  then raise exception 'a bio has a dash or an award word'; end if;
end $post$;

commit;
