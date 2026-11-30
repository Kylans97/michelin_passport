-- Load the bios of six Mantelier Selection restaurants added on
-- 2026-11-30: Album (rest_4260), Bar Bordell (rest_4261) and Veranda
-- (rest_4262) in Antwerp, Blossem (rest_4263) in Breda, Pikaar (rest_4264)
-- in Riethoven and Roze Gastro (rest_4265) in Oslo. Source and review
-- file: selection_restaurant_bios_5.csv.
--
-- APPLIED 2026-11-30 on the product owner's go ("Yes, load them"):
-- 162 starting values after, all six read back.
-- Earlier loads are in production; this file adds to them.
--
-- Same guards as the earlier loads. Each row resolves on restaurant_code
-- AND its own country_code, never on name, and the transaction stops
-- without writing if any code fails to resolve to exactly one restaurant,
-- if any of them already has a starting value, if a bio has a sentence
-- break dash (en or em dash, or a spaced hyphen; hyphenated words are
-- fine) or an award word, or if the loaded count is not 6.

begin;

create temp table _bios (restaurant_code text primary key, country_code text not null, about_text text not null, source_url text not null, read_on date not null) on commit drop;

insert into _bios (restaurant_code, country_code, about_text, source_url, read_on) values
  ($b$rest_4260$b$, $b$BE$b$, $b$Album is a gastro bistro on the Vlaamsekaai in Antwerp's Zuid, run by chef Joris Gielen, once sous-chef at Veranda, and host Toon Craen. The kitchen cooks playful, seasonal menus: two to four courses at lunch and five at dinner, with an adventurous list of drinks alongside.$b$, $b$https://albumantwerpen.be/$b$, date $b$2026-11-30$b$),
  ($b$rest_4261$b$, $b$BE$b$, $b$Bar Bordell is a wine bar and bottle shop on the corner of the Sint-Paulusplaats in Antwerp, started by two friends, Nick and Nerea. They pour wines with character in a warm, slightly unruly setting, and any bottle can be opened at the bar or taken home at shop price. The name is a nod to the old red-light district around it.$b$, $b$https://barbordell.be/$b$, date $b$2026-11-30$b$),
  ($b$rest_4262$b$, $b$BE$b$, $b$Veranda is chef Davy Schellemans' restaurant in a former youth centre in Antwerp's old slaughterhouse district, where it moved in 2016. One seasonal menu comes from the open kitchen, two to five courses at lunch and four or five at dinner, with a walk-in wine cabinet and a city garden.$b$, $b$https://www.restaurantveranda.be/$b$, date $b$2026-11-30$b$),
  ($b$rest_4263$b$, $b$NL$b$, $b$Blossem cooks seasonal, pure dishes from fresh regional produce in the former boiler house of the old Nibb-it factory in Breda. Chef Roel van Druten keeps a compact menu that changes with the seasons, served at lunch and dinner as a three, four or five course menu, with culinary events through the year.$b$, $b$https://restaurantblossem.nl/$b$, date $b$2026-11-30$b$),
  ($b$rest_4264$b$, $b$NL$b$, $b$Pikaar is chef Cas Pikaar's restaurant in Riethoven, his home village, in a building that was once the village pub and later the restaurant where he trained. With Kelly Pikaar as host, the kitchen serves generous classics with Brabant conviviality: classic French cooking with subtle Asian touches, in a spacious, warm room.$b$, $b$https://www.restaurantpikaar.nl/$b$, date $b$2026-11-30$b$),
  ($b$rest_4265$b$, $b$NO$b$, $b$Roze Gastro is a neighbourhood restaurant on Thereses gate in Oslo, opened by Leopold Roze in August 2024. It cooks with seasonal Norwegian ingredients and is meant for everyone: a glass of wine with snacks, dishes a la carte or a multi-course menu.$b$, $b$https://rozegastro.no/$b$, date $b$2026-11-30$b$);

do $chk$
declare n_unresolved int; n_existing int; n_bad int;
begin
  select count(*) into n_unresolved from _bios b
  where (select count(*) from public.restaurants r
         where r.restaurant_code = b.restaurant_code and r.country_code = b.country_code) <> 1;
  if n_unresolved > 0 then raise exception '% codes do not resolve to exactly one restaurant in their country', n_unresolved; end if;

  select count(*) into n_existing from _bios b
  join public.restaurants r on r.restaurant_code = b.restaurant_code and r.country_code = b.country_code
  join public.venue_about_starting_values s on s.venue_type = 'restaurant' and s.venue_id = r.id;
  if n_existing > 0 then raise exception '% restaurants already have a starting value', n_existing; end if;

  select count(*) into n_bad from _bios
  where about_text ~ '[\u2013\u2014\u2015\u2212]' or about_text ~ '(^|\s)[-\u2010\u2011](\s|$)'
     or about_text ~* '(michelin|bib gourmand|gault|millau|50 best|\mstarr?ed\M|\mstars?\M)';
  if n_bad > 0 then raise exception '% bios contain a dash or an award word', n_bad; end if;
end $chk$;

insert into public.venue_about_starting_values (venue_type, venue_id, about_text, source_url, read_on)
select 'restaurant', r.id, b.about_text, b.source_url, b.read_on
from _bios b
join public.restaurants r on r.restaurant_code = b.restaurant_code and r.country_code = b.country_code;

do $cnt$ begin
  if (select count(*) from _bios b
      join public.restaurants r on r.restaurant_code = b.restaurant_code and r.country_code = b.country_code
      join public.venue_about_starting_values s on s.venue_type = 'restaurant' and s.venue_id = r.id
      where s.about_text = b.about_text) <> 6
  then raise exception 'expected 6 loaded starting values'; end if;
end $cnt$;

commit;
