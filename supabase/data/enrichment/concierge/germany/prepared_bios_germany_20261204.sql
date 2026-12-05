-- Bios for German restaurants without one (2026-12-04)
--
-- From staging/bios_de_*.csv: 2 to 4 sentences in English, from each venue's
-- own site, as starting values the venue may replace (venue_about_starting_values;
-- CLAUDE.md, venue-supplied content). No award words, no sentence-break dashes.
-- Only restaurants with no about text at all.
-- Restaurants: Gourmetrestaurant Berlins Krone, Atelier, Esszimmer im Oberschwäbischen Hof, Hupperts, Le Moissonnier Bistro, elements, Ente Wiesbaden - Pfortenhaus Kloster Eberbach, Eckert | Fine Dining, Kulmeck by Tom Wickboldt, Schwarz Gourmet, Ophelia, La Boucherie.
--
-- Apply only after review, from the repo root:
--   supabase db query --linked --yes --file supabase/data/enrichment/concierge/germany/prepared_bios_germany_20261204.sql
-- One transaction; every guard raises, which rolls the whole file back.

begin;

create temp table _s (restaurant_code text, country_code text, about_text text, source_url text) on commit drop;

insert into _s values
  ('rest_1926', 'DE', 'WEIT. im Kronelamm, called Berlins Krone until November 2026, is the gourmet restaurant of Hotel Kronelamm in Bad Teinach-Zavelstein, in a new dining room with panoramic windows over the Teinach valley. Chef Franz Berlin serves dinner from Wednesday to Saturday as a set menu of four to nine courses, with a separate vegetarian menu. Dishes on the current menu include rollmops with egg yolk and nori, lobster with a crustacean tramezzino, and Kagoshima wagyu A5 with pumpkin.', 'https://www.kronelamm-schwarzwald.de/de/genuss-kulinarik/weit-im-kronelamm.html'),
  ('rest_0210', 'DE', 'Atelier is the gourmet restaurant of the Hotel Bayerischer Hof in Munich, with Kevin Romes as chef de cuisine. Dinner is served Tuesday to Saturday as the seven-course menu Atelier Sieben, or six courses without cheese, with a vegetarian menu on advance notice and no à la carte. The December menu includes Atelier Ramen with carabinero, Dutch zander with soy crystal beurre blanc, and Burgaud duck with coconut and chili cabbage.', 'https://www.bayerischerhof.de/de/erleben-geniessen/restaurants-bars/restaurants/atelier.html|https://www.bayerischerhof.de/media/Hotel_Bayerischer_Hof/Erleben_und_Geniessen/Restaurants_Bars/Restaurants/Atelier/Atelier_Men%C3%BC_Dezember_2026.pdf'),
  ('rest_1911', 'DE', 'Esszimmer is the restaurant of the Oberschwäbischer Hof hotel in Schwendi, where Julius Reisch and Johann Seiringer cook classic, light dishes from regional produce. Since September it has merged with the Lazarus Stube into one restaurant, open Wednesday to Saturday evenings and for Saturday lunch, offering a menu of three to five courses and an à la carte choice. The current menu includes Faroe salmon ceviche, beetroot ricotta ravioli and beef fillet Rossini.', 'https://www.oberschwaebischer-hof.de/|https://www.oberschwaebischer-hof.de/restaurant|https://www.oberschwaebischer-hof.de/rails/active_storage/blobs/redirect/eyJfcmFpbHMiOnsiZGF0YSI6Mjc0NCwicHVyIjoiYmxvYl9pZCJ9fQ==--146ebacb7fa02673ef4e59a34b824df7827a49da/Esszimmer%20Neu-1.pdf?disposition=attachment'),
  ('rest_1947', 'DE', 'Hupperts is a restaurant on Gebelsbergstraße in Stuttgart that cooks with produce from the region. It opens for dinner from Tuesday to Saturday and serves one set menu of five or six courses, starting with house-baked bread. The current menu includes duck liver with fig, brioche and walnut, halibut with lentil, Jerusalem artichoke and hazelnut, and beef with parsley root, shallot and mushroom.', 'https://www.hupperts-restaurant.de/abendkarte.html'),
  ('rest_1984', 'DE', 'Le Moissonnier is a French bistro on Krefelder Straße in Cologne''s Neustadt-Nord that also runs a wine shop. At lunch from Tuesday to Saturday it serves à la carte, a four course menu and, except on Saturdays, a plat du jour, while on Friday evenings Vincent cooks a five course surprise menu. Current dishes include fish soup in the style of Aix-en-Provence with aioli, a Breton crab cocktail with saffron mayonnaise and dry-aged Irish Hereford ribeye with Bordelaise sauce.', 'https://www.lemoissonnier.de/Le-Moissonnier-Bistro/SPEISEKARTE/|https://www.lemoissonnier.de/Le-Moissonnier-Bistro/OEFFNUNGSZEITEN-INFORMATIONEN/'),
  ('rest_1904', 'DE', 'elements is a fine dining restaurant in the Zeitenströmung complex in the north of Dresden, with its own Deli and lounge in the same building. The restaurant serves dinner from Wednesday to Saturday, either à la carte, as a three or four course menu put together from the whole card, or as a fixed price chef''s menu. The current card includes oven-baked celeriac with autumn truffle, saddle and cheeks of lamb with peperonata, and turbot with butternut gnocchi.', 'https://www.restaurant-elements.de/'),
  ('rest_1905', 'DE', 'ENTE is the fine dining restaurant of chef Michael Kammermeier, which moved from Kloster Eberbach back to Webergasse 8 in central Wiesbaden in November 2026. From Wednesday to Saturday evening it serves the Küchenrunde tasting menu and its vegetarian counterpart Querbeet in five to eight courses, with wine pairing on request, as well as à la carte dishes, and a bistro menu at lunch on Friday and Saturday. Current dishes include Kagoshima A5 beef, Challans duck and Icelandic cod.', 'https://nassauer-hof-wiesbaden.hommage-hotels.com/kulinarik/restaurant-ente/|https://nassauer-hof-wiesbaden.hommage-hotels.com/fileadmin/Media/Nassauer-Hof/PDF/Kuechenrunde_18.11.26.pdf'),
  ('rest_1900', 'DE', 'Das Eckert is a restaurant with hotel rooms in Grenzach-Wyhlen, eight minutes from Basel, where Nicolai P. Wiedmer combines French classics, South Baden produce and Asian flavours. In the evening there is a weekly changing à la carte and the six-course Lieblingsmomente menu, each course offered with fish or meat or fully vegan; Wednesday to Friday lunch is a two to four course business lunch. Current dishes include lake trout with butternut and calamansi ponzu, and venison saddle with beetroot and blueberry.', 'https://www.eckert-grenzach.de/restaurant|https://www.eckert-grenzach.de/karte/lieblingsmomente|https://www.eckert-grenzach.de/karte/business-lunch'),
  ('rest_1969', 'DE', 'Kulmeck is Tom Wickboldt''s restaurant on Kulmstraße in Ostseebad Heringsdorf on the island of Usedom, open Wednesday to Saturday from 6 pm. Dinner is a gourmet set menu, with a smaller selection possible, and on some Sundays there is a Sunday roast lunch from noon to 3 pm. The current menu includes tuna with cucumber salad and sea urchin, confit Challans duck with wonton, and saddle of Usedom venison.', 'https://www.kulmeck.de/|https://www.kulmeck.de/menue/gourmetmenue.pdf?v=2026-11-27'),
  ('rest_2058', 'DE', 'Schwarz Restaurant is Manfred Schwarz''s restaurant in Kirchheim an der Weinstraße. From 9 January 2027 it serves themed set menus of four to six courses on selected weekends, on Saturday evenings from 6 pm and at Sunday lunch from noon, and tables for à la carte can also be booked. Menus announced include Meine schöne Pfalz with truffled veal Saumagen, a truffle menu, and Wald und Wiese with saddle of venison.', 'https://schwarz-restaurant.de/|https://schwarz-restaurant.de/themenmenues'),
  ('rest_0206', 'DE', 'Ophelia is the gourmet restaurant of Hotel RIVA on Seestraße in Konstanz, in an Art Nouveau villa looking out over Lake Constance, with Dirk Hoberg as chef. It serves one seven course menu that changes about every three months, from 7 pm Thursday to Monday, and a chef''s table at the pass seats up to four. The current menu includes Breton sardine with caviar, grilled Alpirsbach char with leek and Knöpfle, and étouffée pigeon breast.', 'https://www.restaurant-ophelia.de/|https://www.restaurant-ophelia.de/genuss/|https://www.restaurant-ophelia.de/kontakt/|https://www.restaurant-ophelia.de/wp-content/uploads/2026/11/Menue_ophelia_de-2.pdf'),
  ('rest_1973', 'DE', 'La Boucherie is the fine dining restaurant of the Landgasthof zum Kaffelstein in Kreuzwertheim, near Wertheim, where the house''s roots in butchery meet French cooking. Chef Daniel Schröder serves a five or six course menu with an optional wine pairing, on Thursday to Saturday evenings and for lunch and dinner on Sunday. The current menu includes scallop with pumpkin and mango, monkfish with cauliflower and finger lime, and pigeon with grape and parsley root.', 'https://www.landgasthofzumkaffelstein.de/kulinarik/la-boucherie/|https://storage.e.jimdo.com/file/f7f69ec0-a0de-4126-91d0-13e5ee5cd9d9/MENU%20+%20VIN.pdf');

do $$
declare n int;
begin
  if (select count(*) from _s) <> 12 then raise exception 'expected 12 rows'; end if;
  select count(distinct t.restaurant_code) into n from _s t
    left join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code
   where r.id is null;
  if n <> 0 then raise exception '% codes do not resolve to a restaurant in their country', n; end if;
  if exists (select 1 from _s t join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code
              join public.venue_about_current a on a.venue_type = 'restaurant' and a.venue_id = r.id)
  then raise exception 'one of these restaurants already has an about text: this file has run before, or the venue wrote its own'; end if;
  if exists (select 1 from _s where about_text ~* '(michelin|\mstars?\M|starred|gault|50 best|award)' or about_text ~ ' [-–—] ')
  then raise exception 'a bio holds an award word or a dash'; end if;
end $$;

insert into public.venue_about_starting_values (venue_type, venue_id, about_text, source_url, read_on)
select 'restaurant', r.id, t.about_text, t.source_url, date '2026-12-04'
  from _s t join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code;

commit;
