-- Load the bios of sixteen Mantelier Selection restaurants added on
-- 2026-11-29 (rest_4240 to rest_4255: Lisbon, Madrid, Andalusia,
-- Valencia, Amsterdam). 13 are written; Fismuler, Sala de Despiece and
-- Cávala are blank, with reasons in selection_restaurant_bios_3.csv, and
-- are not loaded.
--
-- PREPARED 2026-11-29, NOT APPLIED. Needs the product owner's go-ahead.
-- Independent of selection_restaurant_bios_2_load.sql (InVINcible, Boon &
-- de Koot, Wolf Atelier): either can be applied on its own, in any order.
-- Migration 20261102110000_add_venue_about_starting_values.sql must be in
-- production (it is, since 2026-11-29).
--
-- Same guards as the earlier loads. Each row resolves on restaurant_code
-- AND its own country_code, never on name, and the transaction stops
-- without writing if any code fails to resolve to exactly one restaurant,
-- if any of them already has a starting value, if a bio has a sentence
-- break dash (en or em dash, or a spaced hyphen; hyphenated words are
-- fine) or an award word, or if the loaded count is not 13.

begin;

create temp table _bios (restaurant_code text primary key, country_code text not null, about_text text not null, source_url text not null, read_on date not null) on commit drop;

insert into _bios (restaurant_code, country_code, about_text, source_url, read_on) values
  ($b$rest_4240$b$, $b$PT$b$, $b$Skizzo, on Rua das Trinas in Lisbon, is the older sibling of Da Noi, and its name means draft. The kitchen works mostly over fire, cooking a contemporary Mediterranean menu of generous, seasonal plates from a wood oven, made from scratch and served to share. The mood takes its cue from the newer Parisian wine bars and bistros, with music and a relaxed but careful service. The wine list, put together by co-owner Michael, mixes natural wines with old classics and is arranged by style.$b$, $b$https://www.skizzolisboa.com/$b$, date $b$2026-11-29$b$),
  ($b$rest_4241$b$, $b$PT$b$, $b$Familjen is a relaxed neighbourhood restaurant in Madragoa, the old fishing quarter of Lisbon. It is run by Swedish-born chef Petter Nyström, who spent more than 25 years in Nordic kitchens, including Holzweiler Platz in Oslo, before settling in Lisbon. His cooking starts from a Nordic way of thinking but borrows freely from elsewhere, built on spice, heat, acidity and contrast, using peak-season produce from Portuguese farms. Natural wine sits alongside the food.$b$, $b$https://www.familjen.pt/$b$, date $b$2026-11-29$b$),
  ($b$rest_4242$b$, $b$PT$b$, $b$Da Noi, whose name means from us, is a neighbourhood restaurant in Madragoa, Lisbon, started by two friends who wanted a place that felt like an extension of their own living room. The menu is Mediterranean in inspiration, with everything made by hand from scratch and dishes meant for sharing. The drinks list leans on natural and organic wines from small local winemakers, alongside classic varietals and Portuguese staples, plus cocktails that rework the classics.$b$, $b$https://www.danoilisboa.com/$b$, date $b$2026-11-29$b$),
  ($b$rest_4243$b$, $b$PT$b$, $b$Bono Lisboa, on Calçada Ferragial in Lisbon, is the restaurant of chef Robson Oliveira. His cooking draws on an international career and on influences from across the Atlantic, bringing memories and flavours of Brazil together with the ingredients he finds in Portugal. Rather than following one tradition, the kitchen aims for a contemporary, creative style of its own, using fire and technique to add texture and depth. It is meant as a place to share food and good drinks and let the evening unfold.$b$, $b$https://www.bonolisboa.com/$b$, date $b$2026-11-29$b$),
  ($b$rest_4244$b$, $b$ES$b$, $b$Gioia, on Calle San Bartolomé in Madrid, is run by Daniela and chef Davide Bonato, whose career began in London at 16 and led from the rice fields of Piedmont through more than 25 years in kitchens in Italy, the UK and Japan to Gioia in 2015. He reinterprets traditional Italian flavours with new forms, colours and textures. Pasta, bread and desserts are all made in house, and truffle has long been the signature ingredient. The name means both joy and jewel in Italian.$b$, $b$https://www.esgioia.es/$b$, date $b$2026-11-29$b$),
  ($b$rest_4247$b$, $b$ES$b$, $b$Tramo occupies a former garage of 466 square metres in the Prosperidad district of Madrid, reworked by the architects Selgascano and designer Andreu Carulla with as little intervention as possible, reused materials and the kitchen at the visual centre. Executive chef Raúl Sánchez cooks with produce from small and mid-sized Spanish growers and fishers who favour regenerative methods. The building runs largely on its own solar power with a natural climate control system, and the restaurant trains people who face barriers to work, with several non-profit partners.$b$, $b$https://www.espaciotramo.com/$b$, date $b$2026-11-29$b$),
  ($b$rest_4248$b$, $b$ES$b$, $b$La Bulla is a gastrobar on Avenida España in Estepona, looking out over Playa de la Cala. The kitchen fuses Asian and Mediterranean cooking, setting fresh local seafood against spices from further east. Cocktails get as much attention as the food, with a creative list built to accompany the fusion menu, and the setting suits both a relaxed lunch in the sun and drinks late into the evening.$b$, $b$https://labullagastrobar.com/$b$, date $b$2026-11-29$b$),
  ($b$rest_4249$b$, $b$ES$b$, $b$La Perla in Benalmádena has been running for more than 35 years. Its cooking starts from the product and the seasons, with dishes of traditional roots that keep the flavours of the past while using present-day techniques and close attention to cooking points, finishing with house pastry. Mari Cruz runs the spacious dining room, with Toñi in charge of the wine.$b$, $b$https://www.restaurantelaperla.es/$b$, date $b$2026-11-29$b$),
  ($b$rest_4251$b$, $b$ES$b$, $b$Dynamit was opened in Málaga in August 2020 by head chef Dilan and Devrim, who runs front of house; the D&D in its name stands for the two of them. Both come from restaurant families in Uppsala, Sweden, where they met, and the idea for the restaurant took shape while they were working at a small sushi place in Longyearbyen, Svalbard. The cooking takes Spanish produce somewhere new, in a relaxed setting meant to feel like a second living room, with unpretentious food and wine to match.$b$, $b$https://www.rdynamit.com/$b$, date $b$2026-11-29$b$),
  ($b$rest_4252$b$, $b$ES$b$, $b$Haku, on Gran Vía Marqués del Turia in central Valencia, brings Italian and Japanese cooking together in the hands of chef Bo Jimmy Zhu. Opened in June 2024, it serves dishes ranging from handmade pasta to sushi, mostly through omakase menus in which the chef chooses the sequence, combining fresh local ingredients with produce imported from Italy and Japan. Zhu previously led the kitchen at Kibo in Valencia, worked at Roka Mayfair in London and trained at ALMA, the international school of Italian cooking.$b$, $b$https://hakuvalencia.es/$b$, date $b$2026-11-29$b$),
  ($b$rest_4253$b$, $b$ES$b$, $b$Karak, on Calle Músico Peydró in Valencia, presents itself as an entry into the personal universe of Rakel Cernicharo. The restaurant works only with tasting menus, offered in three lengths of seven, nine and eleven courses, each with an optional wine pairing.$b$, $b$https://www.restaurantekarak.com/$b$, date $b$2026-11-29$b$),
  ($b$rest_4254$b$, $b$ES$b$, $b$Sandra Jorge, born in Benimodo and trained in kitchen management at the Escuela Altaviana in Valencia, owns Xanglot and runs its kitchen on Carrer de l'Almirall in the centre of Valencia. Her cooking is contemporary and creative, reinterpreting tradition through local produce, with nods to the region's culinary heritage and a play of flavours, textures and contrasts. The restaurant serves tasting menus only.$b$, $b$https://xanglotrestaurant.com/$b$, date $b$2026-11-29$b$),
  ($b$rest_4255$b$, $b$NL$b$, $b$Fyr, on Czaar Peterstraat in Amsterdam, describes its cooking as elemental, with fire, water, earth and air shaping each dish. Executive chef Elian Muller combines traditional craft with experimental technique, cooking over open flames and using slow smoking and natural fermentation. Menus are hyperseasonal and hyperlocal, changing periodically with produce from the Low Countries and surrounding regions, sourced through local farmers, foragers and artisans.$b$, $b$https://www.restaurantfyr.nl/$b$, date $b$2026-11-29$b$);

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
      where s.about_text = b.about_text) <> 13
  then raise exception 'expected 13 loaded starting values'; end if;
end $cnt$;

commit;
