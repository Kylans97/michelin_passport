-- APPLIED to production 2026-12-04 with `supabase db query --linked --yes --file`.
-- Read back afterwards: 14 events, 31/5/1 links, 23 tags, 0 notifications.
--
-- European event batch 2: 14 events approved by the product owner on 2026-12-04
-- ("Apply recommended rows"), from european_event_candidates_batch_2_20261204.csv
-- rows E2-01..08, E2-10, E2-11, E2-12, E2-14, E2-15, E2-16. Not in this file:
-- E2-09, E2-13, E2-17, E2-19 (not recommended or left to the product owner).
--
-- Times only where the source page states them; start_at/end_at are left null
-- for date-only events. Catalogue links are resolved by code + country, never
-- by name, and no UUID is written literally. Host venues had 0 followers on
-- 2026-12-04, so the publish fan-out sends no notifications.
--
-- The guards make a second run fail: it aborts if any of these events already
-- exists (same official_url and start_date, or same name and start_date).

begin;

do $$
declare n int;
begin
  select count(*) into n from public.events e
   join (values
     ('https://hambledonvineyard.co.uk/pages/phil-howard-x-hambledon', 'Phil Howard x Hambledon', date '2027-02-05'),
     ('https://northcoteobsession.com/', 'Obsession27', date '2027-01-22'),
     ('https://essenciadovinho.com/', 'Essência do Vinho Porto 2027', date '2027-02-18'),
     ('https://eventos.theyeatman.com/en/events/sogrape-wine-dinner-632', 'Sogrape Wine Dinner', date '2026-12-10'),
     ('https://www.sevenrooms.com/experiences/legabrielparis/le-gabriel-x-odette-6062733919502336', 'Partitions Etoilées | Le Gabriel x Odette', date '2027-01-15'),
     ('https://caudalie-restaurant.be/en/evenements/four-hands-dinner-caudalie-x-ma-langue-sourit/', 'Four hands dinner Caudalie x Ma Langue Sourit (lunch)', date '2027-01-18'),
     ('https://caudalie-restaurant.be/en/evenements/four-hands-dinner-caudalie-x-ma-langue-sourit/', 'Four hands dinner Caudalie x Ma Langue Sourit (dinner)', date '2027-01-18'),
     ('https://www.baumaniere.com/actualites/pas-de-mains-que-des-copains-2/', 'Pas de mains… Que des copains', date '2027-01-18'),
     ('https://12monate-12sterne.de/produkt/gourmet-gala-2027-starnberg/', 'Gourmet-Gala 2027', date '2027-01-24'),
     ('https://www.schloss-elmau.de/en/restaurants/culinary-events/', 'HERitage of Taste', date '2027-02-07'),
     ('https://jre.eu/en-gb/events/2027/jre-and-friends-charity-kitchen-party-2027', 'JRE and Friends Charity Kitchen Party 2027', date '2027-04-18'),
     ('https://www.excelsiorhotelernst.com/kulinarik/kulinarische-highlights/', 'Excelsior Kitchenparty', date '2027-07-11'),
     ('https://fondazioneatlas.it/en/charity-gala-dinner-2027/', 'Charity Gala Dinner 2027', date '2027-02-09'),
     ('https://www.identitagolose.it/sito/it/406/congresso-identita-milano.html', 'Identità Milano 2027', date '2027-03-07')
   ) v(url, name, sd) on e.start_date = v.sd and (e.official_url = v.url or e.name = v.name);
  if n > 0 then raise exception 'batch 2: % event(s) already present, nothing written', n; end if;
end $$;

create temp table b2_map (k text primary key, event_id uuid not null) on commit drop;

with ins as (
  insert into public.events (name, description, start_date, end_date, start_time, end_time, start_at, end_at, timezone,
    country_code, city, venue_name, address, latitude, longitude, official_url, ticket_url, event_type, status,
    admission_type, admission_note, moderation_status, availability_status, external_host_name, external_host_url, announcement_status)
  values ('Phil Howard x Hambledon', 'Phil Howard of Elystan Street in London cooks with Hambledon head chef Odhrán Murray, who learned his craft at Elystan Street. Five courses, each paired with a Hambledon wine, at a long communal table. Guests arrive from 18:30, dinner is at 19:00.', date '2027-02-05', date '2027-02-05', '18:30', '23:00', (timestamp '2027-02-05 18:30' at time zone 'Europe/London'), (timestamp '2027-02-05 23:00' at time zone 'Europe/London'), 'Europe/London',
    'GB', 'Hambledon', 'The Restaurant at Hambledon Wine Estate', null, null, null, 'https://hambledonvineyard.co.uk/pages/phil-howard-x-hambledon', 'https://www.exploretock.com/hambledon-vineyard-hambledon/event/private/046e9376-9762-4ba2-93f5-ad336bc53d79', 'dinner', 'upcoming',
    'paid', 'GBP 150 per person, five courses with paired Hambledon wines. Communal table. 10% off for wine club members.', 'published', 'available', 'Hambledon Vineyard', 'https://hambledonvineyard.co.uk/', 'official')
  returning id)
insert into b2_map select 'E2-01', id from ins;

with ins as (
  insert into public.events (name, description, start_date, end_date, start_time, end_time, start_at, end_at, timezone,
    country_code, city, venue_name, address, latitude, longitude, official_url, ticket_url, event_type, status,
    admission_type, admission_note, moderation_status, availability_status, external_host_name, external_host_url, announcement_status)
  values ('Obsession27', 'Northcote''s Obsession festival in Lancashire: 19 chefs over 17 nights. The line-up is not public yet.', date '2027-01-22', date '2027-02-07', null, null, null, null, 'Europe/London',
    'GB', 'Langho', 'Northcote', 'Northcote Road, Langho BB6 8BE', 53.809141, -2.447423, 'https://northcoteobsession.com/', null, 'festival', 'upcoming',
    'unknown', null, 'published', 'unknown', null, null, 'official')
  returning id)
insert into b2_map select 'E2-02', id from ins;

with ins as (
  insert into public.events (name, description, start_date, end_date, start_time, end_time, start_at, end_at, timezone,
    country_code, city, venue_name, address, latitude, longitude, official_url, ticket_url, event_type, status,
    admission_type, admission_note, moderation_status, availability_status, external_host_name, external_host_url, announcement_status)
  values ('Essência do Vinho Porto 2027', 'Portugal''s wine gathering at the Palácio da Bolsa in Porto: about 4,000 wines from 500 producers, with commented tastings over four days.', date '2027-02-18', date '2027-02-21', null, null, null, null, 'Europe/Lisbon',
    'PT', 'Porto', 'Palácio da Bolsa', null, null, null, 'https://essenciadovinho.com/', 'https://thebluehub.pt/event/essencia-do-vinho-porto-2027', 'festival', 'upcoming',
    'paid', 'Tickets via the organiser''s ticket partner.', 'published', 'unknown', 'Essência Company (Revista de Vinhos)', 'https://essenciadovinho.com/', 'official')
  returning id)
insert into b2_map select 'E2-03', id from ins;

with ins as (
  insert into public.events (name, description, start_date, end_date, start_time, end_time, start_at, end_at, timezone,
    country_code, city, venue_name, address, latitude, longitude, official_url, ticket_url, event_type, status,
    admission_type, admission_note, moderation_status, availability_status, external_host_name, external_host_url, announcement_status)
  values ('Sogrape Wine Dinner', 'The Yeatman wine team and Sogrape choose the wines for a menu by two-star chef Ricardo Costa. Welcome cocktail at 19:30, dinner at 20:00 in the events room overlooking Porto and the Douro.', date '2026-12-10', date '2026-12-10', '19:30', null, (timestamp '2026-12-10 19:30' at time zone 'Europe/Lisbon'), null, 'Europe/Lisbon',
    'PT', 'Vila Nova de Gaia', 'The Yeatman', 'Rua do Choupelo, Santa Marinha, 4400-088 Vila Nova de Gaia', 41.1337, -8.61309, 'https://eventos.theyeatman.com/en/events/sogrape-wine-dinner-632', 'https://eventos.theyeatman.com/en/events/sogrape-wine-dinner-632', 'dinner', 'upcoming',
    'paid', 'EUR 120 per person.', 'published', 'available', null, null, 'official')
  returning id)
insert into b2_map select 'E2-04', id from ins;

with ins as (
  insert into public.events (name, description, start_date, end_date, start_time, end_time, start_at, end_at, timezone,
    country_code, city, venue_name, address, latitude, longitude, official_url, ticket_url, event_type, status,
    admission_type, admission_note, moderation_status, availability_status, external_host_name, external_host_url, announcement_status)
  values ('Partitions Etoilées | Le Gabriel x Odette', 'Jérôme Banctel of Le Gabriel welcomes Julien Royer of Odette in Singapore for a four-hands menu, in partnership with Château Cos d''Estournel. Their second meeting, after a first dinner at Odette in June. Lunch and dinner on both days.', date '2027-01-15', date '2027-01-16', null, null, null, null, 'Europe/Paris',
    'FR', 'Paris', 'Le Gabriel, La Réserve Paris', '42 Avenue Gabriel, 75008 Paris', 48.869699, 2.313245, 'https://www.sevenrooms.com/experiences/legabrielparis/le-gabriel-x-odette-6062733919502336', 'https://www.sevenrooms.com/experiences/legabrielparis/le-gabriel-x-odette-6062733919502336', 'dinner', 'upcoming',
    'unknown', 'Lunch and dinner on both days. Price not stated.', 'published', 'available', null, null, 'official')
  returning id)
insert into b2_map select 'E2-05', id from ins;

with ins as (
  insert into public.events (name, description, start_date, end_date, start_time, end_time, start_at, end_at, timezone,
    country_code, city, venue_name, address, latitude, longitude, official_url, ticket_url, event_type, status,
    admission_type, admission_note, moderation_status, availability_status, external_host_name, external_host_url, announcement_status)
  values ('Four hands dinner Caudalie x Ma Langue Sourit (lunch)', 'Simon Poletto of Caudalie cooks six courses with Cyril Molard of two-star Ma langue sourit in Luxembourg. Lunch service from 12:00.', date '2027-01-18', date '2027-01-18', '12:00', null, (timestamp '2027-01-18 12:00' at time zone 'Europe/Brussels'), null, 'Europe/Brussels',
    'BE', 'Liège', 'Caudalie', 'Rue Saint-Jean-en-Isle 6, 4000 Liège', null, null, 'https://caudalie-restaurant.be/en/evenements/four-hands-dinner-caudalie-x-ma-langue-sourit/', null, 'lunch', 'upcoming',
    'paid', 'EUR 190 per person, six courses, drinks not included. Book by email or phone; a deposit is required.', 'published', 'unknown', 'Caudalie', 'https://caudalie-restaurant.be/en/', 'official')
  returning id)
insert into b2_map select 'E2-06', id from ins;

with ins as (
  insert into public.events (name, description, start_date, end_date, start_time, end_time, start_at, end_at, timezone,
    country_code, city, venue_name, address, latitude, longitude, official_url, ticket_url, event_type, status,
    admission_type, admission_note, moderation_status, availability_status, external_host_name, external_host_url, announcement_status)
  values ('Four hands dinner Caudalie x Ma Langue Sourit (dinner)', 'Simon Poletto of Caudalie cooks six courses with Cyril Molard of two-star Ma langue sourit in Luxembourg. Dinner service from 19:00.', date '2027-01-18', date '2027-01-18', '19:00', null, (timestamp '2027-01-18 19:00' at time zone 'Europe/Brussels'), null, 'Europe/Brussels',
    'BE', 'Liège', 'Caudalie', 'Rue Saint-Jean-en-Isle 6, 4000 Liège', null, null, 'https://caudalie-restaurant.be/en/evenements/four-hands-dinner-caudalie-x-ma-langue-sourit/', null, 'dinner', 'upcoming',
    'paid', 'EUR 190 per person, six courses, drinks not included. Book by email or phone; a deposit is required.', 'published', 'unknown', 'Caudalie', 'https://caudalie-restaurant.be/en/', 'official')
  returning id)
insert into b2_map select 'E2-07', id from ins;

with ins as (
  insert into public.events (name, description, start_date, end_date, start_time, end_time, start_at, end_at, timezone,
    country_code, city, venue_name, address, latitude, longitude, official_url, ticket_url, event_type, status,
    admission_type, admission_note, moderation_status, availability_status, external_host_name, external_host_url, announcement_status)
  values ('Pas de mains… Que des copains', 'Jean-André Charial, Glenn Viel and Brandon Dehan host seven chefs for one evening: Christophe Bacquié, Alexandre Mazzia, Stéphanie Le Quellec, Gérald Passédat, David Toutain, Franck Putelat and pastry chef Christophe Michalak. A ten-course menu cooked by all of them.', date '2027-01-18', date '2027-01-18', null, null, null, null, 'Europe/Paris',
    'FR', 'Les Baux-de-Provence', 'L''Oustau de Baumanière', '500 route de Baumanière, 13520 Les Baux-de-Provence, France', 43.747021, 4.795548, 'https://www.baumaniere.com/actualites/pas-de-mains-que-des-copains-2/', 'https://bookings.zenchef.com/results?rid=rpid_NPRNYQKQ&pid=1001', 'dinner', 'upcoming',
    'paid', 'EUR 650 per person, ten courses, drinks not included. Optional night at Baumanière with breakfast, EUR 180 for two.', 'published', 'available', null, null, 'official')
  returning id)
insert into b2_map select 'E2-08', id from ins;

with ins as (
  insert into public.events (name, description, start_date, end_date, start_time, end_time, start_at, end_at, timezone,
    country_code, city, venue_name, address, latitude, longitude, official_url, ticket_url, event_type, status,
    admission_type, admission_note, moderation_status, availability_status, external_host_name, external_host_url, announcement_status)
  values ('Gourmet-Gala 2027', 'A walking gala with starred chefs at their own stations, among them Maximilian Moser of Aubergine, the hotel''s own restaurant. Twelve courses with Champagne, oysters and wine, from 18:00.', date '2027-01-24', date '2027-01-24', '18:00', null, (timestamp '2027-01-24 18:00' at time zone 'Europe/Berlin'), null, 'Europe/Berlin',
    'DE', 'Starnberg', 'Hotel Vier Jahreszeiten Starnberg', null, null, null, 'https://12monate-12sterne.de/produkt/gourmet-gala-2027-starnberg/', 'https://12monate-12sterne.de/produkt/gourmet-gala-2027-starnberg/', 'gala', 'upcoming',
    'paid', 'EUR 295 per person, including all food, Champagne, wine and drinks.', 'published', 'available', '12 Monate 12 Sterne', 'https://12monate-12sterne.de/', 'official')
  returning id)
insert into b2_map select 'E2-10', id from ins;

with ins as (
  insert into public.events (name, description, start_date, end_date, start_time, end_time, start_at, end_at, timezone,
    country_code, city, venue_name, address, latitude, longitude, official_url, ticket_url, event_type, status,
    admission_type, admission_note, moderation_status, availability_status, external_host_name, external_host_url, announcement_status)
  values ('HERitage of Taste', 'For one evening IKIGAI takes over Fidelio. Former members of Christoph Rainer''s IKIGAI team cook together, joined by Swiss pastry chef Stephanie Mittler of Mammertsberg. Katharina and Rebecca Heger of Weingut Dr. Heger pour their wines.', date '2027-02-07', date '2027-02-07', null, null, null, null, 'Europe/Berlin',
    'DE', 'Krün', 'Schloss Elmau, restaurant Fidelio', 'In Elmau 2, 82493 Krün', 47.462056, 11.186486, 'https://www.schloss-elmau.de/en/restaurants/culinary-events/', null, 'dinner', 'upcoming',
    'paid', 'EUR 199 per person: canapés, a four-course menu with wine pairing, petit fours and coffee.', 'published', 'unknown', null, null, 'official')
  returning id)
insert into b2_map select 'E2-11', id from ins;

with ins as (
  insert into public.events (name, description, start_date, end_date, start_time, end_time, start_at, end_at, timezone,
    country_code, city, venue_name, address, latitude, longitude, official_url, ticket_url, event_type, status,
    admission_type, admission_note, moderation_status, availability_status, external_host_name, external_host_url, announcement_status)
  values ('JRE and Friends Charity Kitchen Party 2027', 'Matthias Pietsch of Redüttchen and nine fellow JRE chefs cook at La Redoute for the JRE-Deutschland Foundation, which supports food education for children. Wines from Lobenberg''s and Südtirol Wein.', date '2027-04-18', date '2027-04-18', '15:00', null, (timestamp '2027-04-18 15:00' at time zone 'Europe/Berlin'), null, 'Europe/Berlin',
    'DE', 'Bonn', 'La Redoute', 'Kurfürstenallee 1, 53177 Bonn', null, null, 'https://jre.eu/en-gb/events/2027/jre-and-friends-charity-kitchen-party-2027', 'https://shop.e-guma.ch/jre/en/events/jre-and-friends-charity-kitchen-party-2027-2700289', 'party', 'upcoming',
    'paid', 'EUR 250 per person. Doors open 14:00; the afternoon ends around 19:00.', 'published', 'available', 'JRE-Germany', 'https://jre.eu/en-gb/events', 'official')
  returning id)
insert into b2_map select 'E2-12', id from ins;

with ins as (
  insert into public.events (name, description, start_date, end_date, start_time, end_time, start_at, end_at, timezone,
    country_code, city, venue_name, address, latitude, longitude, official_url, ticket_url, event_type, status,
    admission_type, admission_note, moderation_status, availability_status, external_host_name, external_host_url, announcement_status)
  values ('Excelsior Kitchenparty', 'Head chef Lars Wolf opens the Hanse Stube kitchen and the hotel''s ballrooms to guest chefs, partners and sommeliers cooking at stations, with a DJ. Guest chefs still to be announced.', date '2027-07-11', date '2027-07-11', '17:00', null, (timestamp '2027-07-11 17:00' at time zone 'Europe/Berlin'), null, 'Europe/Berlin',
    'DE', 'Cologne', 'Excelsior Hotel Ernst', 'Trankgasse 1-5, 50667 Köln', 50.941928, 6.956518, 'https://www.excelsiorhotelernst.com/kulinarik/kulinarische-highlights/', 'https://shop.e-guma.ch/excelsiorhotelernst/de/events/excelsior-kitchen-party-1429077', 'party', 'upcoming',
    'paid', 'EUR 212 per person.', 'published', 'available', null, null, 'official')
  returning id)
insert into b2_map select 'E2-14', id from ins;

with ins as (
  insert into public.events (name, description, start_date, end_date, start_time, end_time, start_at, end_at, timezone,
    country_code, city, venue_name, address, latitude, longitude, official_url, ticket_url, event_type, status,
    admission_type, admission_note, moderation_status, availability_status, external_host_name, external_host_url, announcement_status)
  values ('Charity Gala Dinner 2027', 'Fondazione ATLAS Italia''s charity gala at the national car museum in Turin, cooked by starred chefs Gian Piero Vivalda, Massimo Camia and Davide Palluda with gelato maker Marco Venturino. Proceeds fund two research scholarships.', date '2027-02-09', date '2027-02-09', null, null, null, null, 'Europe/Rome',
    'IT', 'Turin', 'MAUTO – Museo Nazionale dell''Automobile', null, null, null, 'https://fondazioneatlas.it/en/charity-gala-dinner-2027/', null, 'gala', 'upcoming',
    'unknown', null, 'published', 'unknown', 'Fondazione ATLAS Italia ETS', 'https://fondazioneatlas.it/en/', 'official')
  returning id)
insert into b2_map select 'E2-15', id from ins;

with ins as (
  insert into public.events (name, description, start_date, end_date, start_time, end_time, start_at, end_at, timezone,
    country_code, city, venue_name, address, latitude, longitude, official_url, ticket_url, event_type, status,
    admission_type, admission_note, moderation_status, availability_status, external_host_name, external_host_url, announcement_status)
  values ('Identità Milano 2027', 'Identità Golose''s international chef congress at Allianz MiCo: three days with more than 155 speakers and over 80 masterclasses.', date '2027-03-07', date '2027-03-09', null, null, null, null, 'Europe/Rome',
    'IT', 'Milan', 'Allianz MiCo', null, null, null, 'https://www.identitagolose.it/sito/it/406/congresso-identita-milano.html', 'https://shop.identitagolose.it/negozio/#iscrizione', 'festival', 'upcoming',
    'paid', 'Tickets through the Identità Golose shop.', 'published', 'unknown', 'Identità Golose', 'https://www.identitagolose.it/', 'official')
  returning id)
insert into b2_map select 'E2-16', id from ins;

insert into public.event_restaurants (event_id, restaurant_id, is_host, is_venue)
select m.event_id, x.id, v.h, v.ven
from (values
  ('E2-01', 'rest_2491', 'GB', false, false),
  ('E2-02', 'rest_2548', 'GB', true, true),
  ('E2-04', 'rest_3806', 'PT', false, false),
  ('E2-05', 'rest_0060', 'FR', true, true),
  ('E2-05', 'rest_0125', 'SG', false, false),
  ('E2-06', 'rest_0285', 'LU', false, false),
  ('E2-07', 'rest_0285', 'LU', false, false),
  ('E2-08', 'rest_1261', 'FR', true, true),
  ('E2-08', 'rest_1248', 'FR', false, false),
  ('E2-08', 'rest_1326', 'FR', false, false),
  ('E2-08', 'rest_0974', 'FR', false, false),
  ('E2-08', 'rest_1321', 'FR', false, false),
  ('E2-08', 'rest_0980', 'FR', false, false),
  ('E2-08', 'rest_1342', 'FR', false, false),
  ('E2-10', 'rest_1862', 'DE', false, false),
  ('E2-10', 'rest_1901', 'DE', false, false),
  ('E2-10', 'rest_2070', 'DE', false, false),
  ('E2-10', 'rest_2069', 'DE', false, false),
  ('E2-10', 'rest_1944', 'DE', false, false),
  ('E2-10', 'rest_2080', 'DE', false, false),
  ('E2-10', 'rest_1965', 'DE', false, false),
  ('E2-11', 'rest_0207', 'DE', false, false),
  ('E2-11', 'rest_2083', 'DE', false, false),
  ('E2-11', 'rest_0246', 'CH', false, false),
  ('E2-12', 'rest_2115', 'DE', false, false),
  ('E2-12', 'rest_2096', 'DE', false, false),
  ('E2-12', 'rest_0213', 'DE', false, false),
  ('E2-12', 'rest_1900', 'DE', false, false),
  ('E2-15', 'rest_0398', 'IT', false, false),
  ('E2-15', 'rest_2335', 'IT', false, false),
  ('E2-15', 'rest_2137', 'IT', false, false)
) v(k, code, cc, h, ven)
join b2_map m on m.k = v.k
join public.restaurants x on x.restaurant_code = v.code and x.country_code = v.cc;

insert into public.event_hotels (event_id, hotel_id, is_host, is_venue)
select m.event_id, x.id, v.h, v.ven
from (values
  ('E2-04', 'hotel_2859', 'PT', true, true),
  ('E2-05', 'hotel_711', 'FR', false, true),
  ('E2-08', 'hotel_2003', 'FR', false, true),
  ('E2-11', 'hotel_25', 'DE', true, true),
  ('E2-14', 'hotel_162', 'DE', true, true)
) v(k, code, cc, h, ven)
join b2_map m on m.k = v.k
join public.hotels x on x.hotel_code = v.code and x.country_code = v.cc;

insert into public.event_vineyards (event_id, vineyard_id, is_host, is_venue)
select m.event_id, x.id, v.h, v.ven
from (values
  ('E2-05', 'vine_0220', 'FR', false, false)
) v(k, code, cc, h, ven)
join b2_map m on m.k = v.k
join public.vineyards x on x.vineyard_code = v.code and x.country_code = v.cc;

insert into public.event_tag_assignments (event_id, tag_id)
select m.event_id, t.id
from (values
  ('E2-01', 'wine'),
  ('E2-01', 'guest_chef'),
  ('E2-01', 'four_hands'),
  ('E2-02', 'guest_chef'),
  ('E2-03', 'wine'),
  ('E2-04', 'wine'),
  ('E2-05', 'four_hands'),
  ('E2-05', 'guest_chef'),
  ('E2-05', 'wine'),
  ('E2-06', 'four_hands'),
  ('E2-06', 'guest_chef'),
  ('E2-07', 'four_hands'),
  ('E2-07', 'guest_chef'),
  ('E2-08', 'guest_chef'),
  ('E2-10', 'guest_chef'),
  ('E2-11', 'guest_chef'),
  ('E2-11', 'wine'),
  ('E2-11', 'winemaker'),
  ('E2-12', 'guest_chef'),
  ('E2-12', 'charity'),
  ('E2-14', 'guest_chef'),
  ('E2-15', 'charity'),
  ('E2-15', 'guest_chef')
) v(k, slug)
join b2_map m on m.k = v.k
join public.event_tags t on t.slug = v.slug;

do $$
declare a int; b int; c int; d int; e int;
begin
  select count(*) into a from b2_map;
  select count(*) into b from public.event_restaurants where event_id in (select event_id from b2_map);
  select count(*) into c from public.event_hotels where event_id in (select event_id from b2_map);
  select count(*) into d from public.event_vineyards where event_id in (select event_id from b2_map);
  select count(*) into e from public.event_tag_assignments where event_id in (select event_id from b2_map);
  if (a, b, c, d, e) is distinct from (14, 31, 5, 1, 23) then
    raise exception 'batch 2 counts wrong: events % restaurants % hotels % vineyards % tags %', a, b, c, d, e;
  end if;
end $$;

commit;
