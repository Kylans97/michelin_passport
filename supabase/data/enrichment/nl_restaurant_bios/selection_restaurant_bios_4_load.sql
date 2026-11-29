-- Load the bios of four Mantelier Selection restaurants added on
-- 2026-11-29: Sushi Misaki (rest_4256) and Tewatashi Sushi (rest_4257) in
-- Amsterdam, Bar Berta (rest_4258) and Louise Petit (rest_4259) in
-- Rotterdam. Source and review file: selection_restaurant_bios_4.csv.
--
-- PREPARED 2026-11-29, NOT APPLIED. Needs the product owner's go-ahead.
-- The migration and the earlier loads are in production (152 starting
-- values on 2026-11-29); this file adds to them.
--
-- Same guards as the earlier loads. Each row resolves on restaurant_code
-- AND its own country_code, never on name, and the transaction stops
-- without writing if any code fails to resolve to exactly one restaurant,
-- if any of them already has a starting value, if a bio has a sentence
-- break dash (en or em dash, or a spaced hyphen; hyphenated words are
-- fine) or an award word, or if the loaded count is not 4.

begin;

create temp table _bios (restaurant_code text primary key, country_code text not null, about_text text not null, source_url text not null, read_on date not null) on commit drop;

insert into _bios (restaurant_code, country_code, about_text, source_url, read_on) values
  ($b$rest_4256$b$, $b$NL$b$, $b$Sushi Misaki is an eight-seat omakase counter on the Van Woustraat in De Pijp, devoted entirely to tuna. The meal works through the fish cut by cut, from lean akami to fatty toro, each served at its own temperature and in its own way: seared, dipped shabu-shabu style or shaped into nigiri and passed across the counter. The chefs behind the counter are glad to explain each cut, how it is prepared and where it comes from.$b$, $b$https://sushi-misaki.com/$b$, date $b$2026-11-29$b$),
  ($b$rest_4257$b$, $b$NL$b$, $b$Tewatashi is an Edo-mae sushi restaurant in Amsterdam whose name means handing over, a nod to sushi passed straight from the chef's hands to the guest at its best. At the counter, sushi chef Yuji, who brings decades of experience in the Edo style, serves a seasonal omakase piece by piece, while at the tables a wagyu chef finishes A5 Japanese wagyu sukiyaki style. A curated sake list, served at the right temperature with a choice of traditional tokkuri, accompanies both.$b$, $b$https://tewatashi.nl/$b$, date $b$2026-11-29$b$),
  ($b$rest_4258$b$, $b$NL$b$, $b$Bar Berta is a small, Spanish-leaning tapas bar in the middle of Rotterdam's Scheepvaartkwartier, set in a long, narrow room where small groups eat at the bar or at high tables. Tapas can be ordered a la carte or left to the chef's choice, with vermut and wine alongside, and in good weather there is a terrace.$b$, $b$https://barberta.nl/bar-berta/$b$, date $b$2026-11-29$b$),
  ($b$rest_4259$b$, $b$NL$b$, $b$Louise Petit is a French restaurant on the Veerhaven in Rotterdam, serving refined bistro classics in an intimate setting. The kitchen keeps to pure flavours and traditional French dishes made from carefully prepared fresh ingredients, for lunch and dinner, and the terrace looks out over the harbour.$b$, $b$https://www.louisepetitrestaurant.com/$b$, date $b$2026-11-29$b$);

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
      where s.about_text = b.about_text) <> 4
  then raise exception 'expected 4 loaded starting values'; end if;
end $cnt$;

commit;
