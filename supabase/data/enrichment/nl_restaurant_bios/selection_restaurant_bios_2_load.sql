-- Load the bios of three Mantelier Selection restaurants added on
-- 2026-11-29 after the first two loads: InVINcible (rest_4237, BE),
-- Boon & de Koot (rest_4238, NL) and Wolf Atelier (rest_4239, NL).
--
-- PREPARED 2026-11-29, NOT APPLIED. Needs the product owner's go-ahead.
-- Migration 20261102110000_add_venue_about_starting_values.sql and the
-- two earlier loads (nl_restaurant_bios_load.sql and
-- selection_restaurant_bios_load.sql, 136 starting values) were applied
-- to production on 2026-11-29; this file adds to them. Source and review
-- file: selection_restaurant_bios_2.csv.
--
-- Same guards as the earlier loads. Each row resolves on restaurant_code
-- AND its own country_code, never on name, and the transaction stops
-- without writing if any code fails to resolve to exactly one restaurant,
-- if any of the three already has a starting value, if a bio has a
-- sentence break dash (en or em dash, or a spaced hyphen; hyphenated
-- words are fine) or an award word, or if the loaded count is not 3.

begin;

create temp table _bios (restaurant_code text primary key, country_code text not null, about_text text not null, source_url text not null, read_on date not null) on commit drop;

insert into _bios (restaurant_code, country_code, about_text, source_url, read_on) values
  ($b$rest_4237$b$, $b$BE$b$, $b$InVINcible has welcomed guests in the heart of Antwerp since 2004, in a relaxed setting where seats at the bar look straight onto the chefs at work. The kitchen cooks pure, seasonal dishes built around the product, many of them from the grill or the Molteni rotisserie, and wine takes a more than prominent place alongside them.$b$, $b$https://www.invincible.be/$b$, date $b$2026-11-29$b$),
  ($b$rest_4238$b$, $b$NL$b$, $b$Boon & de Koot opened in May 2025 on the Barentszstraat in Amsterdam's Zeeheldenbuurt, as the newest member of the family behind Zoldering. Tommie, Koen and their team cook dishes meant to be comforting and exciting at once, while Danique and the floor team look after the room. Walk-ins are welcome, the bar serves a beer or a glass of wine with or without a snack, and in good weather there is a terrace.$b$, $b$https://www.boonendekoot.nl/boonendekoot$b$, date $b$2026-11-29$b$),
  ($b$rest_4239$b$, $b$NL$b$, $b$Wolf Atelier opened in 2015 under chef and owner Michael Wolf, inside a monumental railway bridge that reaches out over the IJ, five minutes' walk from Amsterdam Centraal. The industrial interior has eighty tall glass windows looking out over the water. The cooking aims for freshness and a considered balance, served as menus of four or five courses up to fifteen, with wines chosen by the house wine adviser, and the tone is deliberately relaxed rather than formal.$b$, $b$https://www.wolfatelier.nl/$b$, date $b$2026-11-29$b$);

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
      where s.about_text = b.about_text) <> 3
  then raise exception 'expected 3 loaded starting values'; end if;
end $cnt$;

commit;
