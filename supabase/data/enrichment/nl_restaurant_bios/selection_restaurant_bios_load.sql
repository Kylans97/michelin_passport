-- Load the Mantelier Selection bios not covered by the NL file into
-- venue_about_starting_values.
--
-- PREPARED 2026-11-29, NOT APPLIED. Needs the product owner's go-ahead.
-- Apply migration 20261102110000_add_venue_about_starting_values.sql
-- first. The 15 Dutch Selection restaurants in the first read are in
-- nl_restaurant_bios.csv and nl_restaurant_bios_load.sql. This file covers
-- the 3 outside NL and the 9 Amsterdam restaurants added on 2026-11-29
-- (rest_4228 to rest_4236), 12 in all; source and review file:
-- selection_restaurant_bios.csv.
--
-- Same guards as the NL load. Each row resolves on restaurant_code AND its
-- own country_code, never on name, and the transaction stops without
-- writing if any code fails to resolve to exactly one restaurant, if any
-- already has a starting value, if a bio has a sentence break dash (en or em dash, or a
-- spaced hyphen; hyphenated words are fine) or an award word, or
-- if the loaded count is not 12.

begin;

create temp table _bios (restaurant_code text primary key, country_code text not null, about_text text not null, source_url text not null, read_on date not null) on commit drop;

insert into _bios (restaurant_code, country_code, about_text, source_url, read_on) values
  ($b$rest_4216$b$, $b$ES$b$, $b$Candeal is the personal project of chef Pablo Rebollo, from Valladolid, who opened it in June 2023 in the old town of Marbella. His cooking reworks the recipes of Castile, with fire, fermentation and slow stocks underpinning homages to traditional stews, escabeches and the flavours of game. The kitchen bakes its own bread, a candeal loaf and a seeded torta de aceite from Peñafiel, learned from the master baker who once supplied it, and makes a point of using trimmings that would usually be thrown away.$b$, $b$https://restaurantecandeal.com/$b$, date $b$2026-11-29$b$),
  ($b$rest_4226$b$, $b$FR$b$, $b$Chez Hugo has served French cooking in the village of Seillans, in the Var, since 2012. Chef Hugo, a Dutchman born in France, spent many years in fine dining kitchens before cooking here with a Mediterranean accent, building dishes around fish, meat, seasonal vegetables, aromatic herbs and fragrant oils. The menu changes with the seasons and with what comes in, and the terrace looks out over the Estérel massif.$b$, $b$https://www.chezhugo.fr/$b$, date $b$2026-11-29$b$),
  ($b$rest_4225$b$, $b$PT$b$, $b$Ofício Wine & Dining Room, on Rua Nova da Trindade in Lisbon, is an intimate room built around wine and an unhurried evening of shared plates and bottles. Chef Maurício Varela leads a creative, seasonal kitchen with the soul of a Portuguese bistro, valuing Portuguese produce and technical precision. The wine list takes a central role, chosen to converse with each dish.$b$, $b$https://www.paradigma.pt/venues/oficio-lisboa$b$, date $b$2026-11-29$b$),
  ($b$rest_4228$b$, $b$NL$b$, $b$Parea, on the Eerste van der Helststraat in De Pijp, takes its name from a word for a close group of friends who gather to eat, talk and stay longer than planned. The menu is built around dishes served on sticks, with a raw bar, flatbreads from the barbecue and seasonal specials, all made for sharing. It runs from lunch through dinner to cocktails until late.$b$, $b$https://www.parea.amsterdam/$b$, date $b$2026-11-29$b$),
  ($b$rest_4229$b$, $b$NL$b$, $b$Kai is a teppanyaki restaurant on the De Clercqstraat in Amsterdam Oud-West, where every dish is cooked on the hot plate in front of the guests. Chef Yasha Makarov draws on her personal background for a contemporary Asian fusion kitchen in which Japanese cooking meets influences from around the world, pairing seasonal ingredients with rich flavours.$b$, $b$https://kaiamsterdam.nl/$b$, date $b$2026-11-29$b$),
  ($b$rest_4230$b$, $b$NL$b$, $b$Maud Moody opened Toscanini in 1985 in the Goudsbloemstraat in the Jordaan, and in 1990 it moved to the Lindengracht, where it still is. Since 1999 the kitchen has been led by chef Leonardo Pacenti, a South African with an Italian father, who cooks by intuition from whatever is at hand. The dishes come from Italy's regional kitchens, often classic and often with a twist of their own, and apart from the champagnes the wine list is entirely Italian, with many finds from small producers. Susan van der Sande and Bobby Oudshoorn, who have looked after the room and the wine for decades, now also share in the ownership.$b$, $b$https://restauranttoscanini.nl/$b$, date $b$2026-11-29$b$),
  ($b$rest_4231$b$, $b$NL$b$, $b$Kaagman & Kortekaas occupies an industrial building on the Sint Nicolaasstraat in Amsterdam, run by chef Giel Kaagman and host Bram Kortekaas, whose paths crossed at Bordewijk. Kaagman cooks with whatever nature offers, foraging in Het Twiske and building a chef's menu of four to six courses around game, fish and vegetables, from wild ice plant picked on Texel to deer from the Oostvaardersplassen. The open kitchen is the heart of the room, and walk-in guests can take a seat at the bar for a glass of wine with charcuterie or oysters. Kortekaas favours wines from traditional growers with a strong sense of place.$b$, $b$https://kaagmanenkortekaas.nl/$b$, date $b$2026-11-29$b$),
  ($b$rest_4232$b$, $b$NL$b$, $b$Café de Klepel, on the Prinsenstraat in Amsterdam, is a wine cafe with a French bistro kitchen. The wine list is entirely French, with more than 300 bottles in stock and around 25 changing wines poured by the glass each evening. The chefs work only with fresh seasonal produce, cooking a menu of three or four courses that changes daily, and small dishes from the grignoter card are served at the start and end of the evening.$b$, $b$https://cafedeklepel.nl/$b$, date $b$2026-11-29$b$),
  ($b$rest_4233$b$, $b$NL$b$, $b$Restobar Massalia, on the Beukenplein in Amsterdam, takes its name from the Greek name for Marseille. Owner and chef Angelo Kremmydas brings Greek influences from his own roots to brasserie-style dishes, served a la carte and made for sharing. The drinks list runs from French-Greek cocktails and classic ouzo to older cuvées from the Jura and Burgundy and natural wines from Ikaria, and a large sunny terrace seats 120.$b$, $b$https://www.restobarmassalia.nl/$b$, date $b$2026-11-29$b$),
  ($b$rest_4234$b$, $b$NL$b$, $b$Élan is a neighbourhood restaurant on the Frans Halsstraat in De Pijp, opened by Allon, Sebastiano and Roos; Allon and Roos are also behind Roux in the Jordaan. The kitchen is refined and attentive to detail, serving dishes to start, to follow and to share with a good glass of wine, in a room meant to feel like sitting down at a friend's table.$b$, $b$https://elanamsterdam.nl/elan/$b$, date $b$2026-11-29$b$),
  ($b$rest_4235$b$, $b$NL$b$, $b$Roux, on the Westerstraat in the Jordaan, is the restaurant of two friends, Roos Bierhoff and Allon Niesen, named after the butter and flour base of classic French sauces. The menu is French at heart, but chefs Sebastiano Guglielmucci and Teun Daemen bring in influences from cuisines around the world and bold, creative flavour combinations. It is served a la carte, from bites through starters, middle courses and mains to desserts, with no obligation to take a tasting menu or wine pairing.$b$, $b$https://www.restaurantroux.nl/$b$, date $b$2026-11-29$b$),
  ($b$rest_4236$b$, $b$NL$b$, $b$Enoteca Capri is the wine bar with a kitchen of restaurant Toscanini, on a corner of the Lindengracht that has carried the name Capri for more than half a century, first as an ice cream parlour and then as a pizzeria. It serves aperitivo, cocktails and wine with a simple menu of spuntini, classic Italian snacks, small plates and pasta, eaten at the open kitchen, at a table or at the large bar. The wine list is kept short and ready to drink, and the cellar list is shared with Toscanini.$b$, $b$https://enotecacapri.nl/$b$, date $b$2026-11-29$b$);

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
      where s.about_text = b.about_text) <> 12
  then raise exception 'expected 12 loaded starting values'; end if;
end $cnt$;

commit;
