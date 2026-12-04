-- Bios for Benelux restaurants without one (2026-12-04)
--
-- From staging/bios_benelux.csv: 2 to 4 sentences in English, from each venue's
-- own site, as starting values the venue may replace (venue_about_starting_values;
-- CLAUDE.md, venue-supplied content). No award words, no sentence-break dashes.
-- Only restaurants with no about text at all.
-- Restaurants: Ogst, Philippe Meyers, Sense, Zet'Joe by Geert Van Hecke, 't Lansink, Bistro de la Mer, Brut172, Restaurant 212, Restaurant Calva, Ron Gastrobar, Rozewied, Sabero, Studio, Vista.
--
-- Apply only after review, from the repo root:
--   supabase db query --linked --yes --file supabase/data/enrichment/concierge/benelux/prepared_bios_benelux_20261204.sql
-- One transaction; every guard raises, which rolls the whole file back.

begin;

create temp table _s (restaurant_code text, country_code text, about_text text, source_url text) on commit drop;

insert into _s values
  ('rest_0855', 'BE', 'Ogst is a restaurant in Hasselt serving lunch and dinner from a set menu of three to six courses, with matching wines, alongside a short à la carte. The current menu includes Gobetto prawn with sudachi and kohlrabi, Dieppe scallop with Chantenay carrot and capers, and Ardennes venison with quince and sauce grand veneur. The menu is served for the whole table.', 'https://www.ogst.be/'),
  ('rest_0885', 'BE', 'Restaurant Philippe Meyers in Braine-l''Alleud cooks from a menu carte with a choice at each course, and the same dishes can also be ordered à la carte. The current card includes duck liver in two preparations, one warm and one cold, a carpaccio of roast doe with hand-peeled grey shrimp and fig, and crisp veal sweetbreads with parsnip and juniper jus.', 'https://www.philippe-meyers.be/menu-carte'),
  ('rest_0810', 'BE', 'Sense is a restaurant in Waasmunster. At lunch it offers a three or four course menu, and its carte blanche menu is a five or six course walk through the card chosen by the chef, beside seasonal classics à la carte such as langoustine with Oscietra caviar, lobster open ravioli and turbot on the bone. On the first Sunday of each month the restaurant serves a four-course Sunday lunch.', 'https://www.restaurantsense.be/menu'),
  ('rest_0843', 'BE', 'Restaurant Zet''joe in Bruges is the restaurant of chef Geert Van Hecke. It serves set menus per table alongside an à la carte, with dishes such as scallops from the plancha with leek velouté, curry and coconut, langoustine royale with aubergine and goose liver, and venison with poivrade sauce and red cabbage. Bistro Refter, around the corner, belongs to the same house.', 'https://zetjoe.be/'),
  ('rest_0790', 'NL', '''t Lansink in Hengelo is a hotel and restaurant in the former tea house that C.T. Stork built in 1916 as the social centre of Het Tuindorp, the garden village he had built for his workers. The building gained an extra storey in 1921, has been unchanged since, and is now a Rijksmonument. Since 2016 the hotel-restaurant has held the title of Purveyor to the Royal Household.', 'https://hotellansink.nl/'),
  ('rest_0013', 'NL', 'Bistro de la Mer in Amsterdam belongs to Richard van Oostenbrugge and Thomas Groot, whose group also runs Restaurant 212 and De Juwelier. It serves lunch and dinner from a menu built mostly on fish and shellfish, from North Sea crab cocktail with avocado and jalapeño to monkfish ''Rossini'' with duck liver and turbot roasted on the bone with vin jaune sauce.', 'https://www.bistrodelamer.com/bistrodelamer'),
  ('rest_0018', 'NL', 'Brut172 is in Reijmerstok, in the hills of the South Limburg Mergelland, and also has rooms for a stay. The restaurant takes its ingredients from the region: meat, bread, fresh vegetables and herbs from local craftspeople who raise, bake, grow and harvest them. Its own phrase for this is a return to basics, back to the source.', 'https://brut172.com/story'),
  ('rest_0085', 'NL', 'Restaurant 212 in Amsterdam is run by Richard van Oostenbrugge and Thomas Groot, whose group also includes De Juwelier and Bistro de la Mer. It offers a chef''s menu or a choice of three or four courses from the card, with dishes such as potato ''os à moelle'' with smoked herring, veal marrow and caviar, seabass puffed on its scales with sauerkraut beurre blanc, and Anjou pigeon roasted with olives under the skin.', 'https://www.212.amsterdam/restaurant-212'),
  ('rest_0088', 'NL', 'Restaurant Calva is run by its owner Tom, who carries on the restaurant''s culinary tradition at a new location in the centre of Nootdorp. The name Calva comes from the Latin word for nut, a nod to Nootdorp. The seasonal specialities menu ''De Belevenis'' comes with chosen wines and alternatives for dietary wishes, and a private dining room takes business meetings and celebrations.', 'https://restaurantcalva.nl/'),
  ('rest_0095', 'NL', 'Ron Gastrobar is Ron Blaauw''s restaurant in Amsterdam-Zuid, a few minutes'' walk from the Vondelpark, with a bar, a dining room, a stage and a summer terrace. The menu is built from many small dishes, about half of them vegetables, with a separate chapter for barbecue and long-standing favourites such as the original spareribs.', 'https://rongastrobar.nl/restaurants/ron-gastrobar'),
  ('rest_1402', 'NL', 'Restaurant Rozewied serves a set menu of four to six courses at lunch and dinner. Its sample menu runs from Oosterschelde eel with leek and dill and North Sea lobster with whiting to hare from the local hunt and apples grown by the Zuidweg family. Cheese from affineur Frederic Van Tricht can be added.', 'https://www.rozewied.nl/menu/'),
  ('rest_0096', 'NL', 'Sabero is the restaurant of Sonja and Nico Boreas, who opened restaurant Boreas in Heeze in 2001 and then Sabero, an anagram of their surname, in 2018. Nico''s contemporary cooking looks to the seasons and to international flavours, combining classic and modern techniques. Sonja leads the dining room and chooses the wines for each dish, and the couple serve guests at their own chef''s table.', 'https://www.sabero.nl/'),
  ('rest_0101', 'NL', 'Studio in Maastricht serves a menu of five to eight courses, with a vegetarian version when asked for at booking. Dishes such as Balfegó bluefin toro with duck liver and sesame vinaigrette, veal sweetbread with birria sauce and tomatillo salsa, and a donburi of Black Angus short rib with unagi draw on Japanese, Korean and Mexican flavours. A chef''s table at the bar gives guests more contact with the cooks and the service.', 'https://www.studio.restaurant/menu'),
  ('rest_0115', 'NL', 'VISTA stands on the point of the Havenhoofd in Willemstad, with a wide view over the Hollands Diep and the marina. Hostess Ingrid van der Heijden and chef Henrie van der Heijden, who ran ''t Raadhuis in Heinenoord from 2011 to 2016, opened the restaurant in March 2016. It serves lunch and dinner in a relaxed setting, with a large terrace and a private dining room that shares the view over the water.', 'https://www.vistawillemstad.nl/');

do $$
declare n int;
begin
  if (select count(*) from _s) <> 14 then raise exception 'expected 14 rows'; end if;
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
