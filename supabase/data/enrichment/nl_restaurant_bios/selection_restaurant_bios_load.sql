-- Load the Mantelier Selection bios outside the Netherlands into
-- venue_about_starting_values.
--
-- PREPARED 2026-11-29, NOT APPLIED. Needs the product owner's go-ahead.
-- Apply migration 20261101960000_add_venue_about_starting_values.sql
-- first. The Selection's Dutch restaurants are already in
-- nl_restaurant_bios.csv and nl_restaurant_bios_load.sql. This file covers
-- only the 3 outside NL; source and review file:
-- selection_restaurant_bios.csv.
--
-- Same guards as the NL load. Each row resolves on restaurant_code AND its
-- own country_code, never on name, and the transaction stops without
-- writing if any code fails to resolve to exactly one restaurant, if any
-- already has a starting value, if a bio has a dash or an award word, or
-- if the loaded count is not 3.

begin;

create temp table _bios (restaurant_code text primary key, country_code text not null, about_text text not null, source_url text not null, read_on date not null) on commit drop;

insert into _bios (restaurant_code, country_code, about_text, source_url, read_on) values
  ($b$rest_4216$b$, $b$ES$b$, $b$Candeal is the personal project of chef Pablo Rebollo, from Valladolid, who opened it in June 2023 in the old town of Marbella. His cooking reworks the recipes of Castile, with fire, fermentation and slow stocks underpinning homages to traditional stews, escabeches and the flavours of game. The kitchen bakes its own bread, a candeal loaf and a seeded torta de aceite from Peñafiel, learned from the master baker who once supplied it, and makes a point of using trimmings that would usually be thrown away.$b$, $b$https://restaurantecandeal.com/$b$, date $b$2026-11-29$b$),
  ($b$rest_4226$b$, $b$FR$b$, $b$Chez Hugo has served French cooking in the village of Seillans, in the Var, since 2012. Chef Hugo, a Dutchman born in France, spent many years in fine dining kitchens before cooking here with a Mediterranean accent, building dishes around fish, meat, seasonal vegetables, aromatic herbs and fragrant oils. The menu changes with the seasons and with what comes in, and the terrace looks out over the Estérel massif.$b$, $b$https://www.chezhugo.fr/$b$, date $b$2026-11-29$b$),
  ($b$rest_4225$b$, $b$PT$b$, $b$Ofício Wine & Dining Room, on Rua Nova da Trindade in Lisbon, is an intimate room built around wine and an unhurried evening of shared plates and bottles. Chef Maurício Varela leads a creative, seasonal kitchen with the soul of a Portuguese bistro, valuing Portuguese produce and technical precision. The wine list takes a central role, chosen to converse with each dish.$b$, $b$https://www.paradigma.pt/venues/oficio-lisboa$b$, date $b$2026-11-29$b$);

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
  where about_text ~ '[\u2010-\u2015\u2212]' or about_text ~ '[a-z]-[a-z]'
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
      where s.about_text = b.about_text) <> 3
  then raise exception 'expected 3 loaded starting values'; end if;
end $cnt$;

commit;
