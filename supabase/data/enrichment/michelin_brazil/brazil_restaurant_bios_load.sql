-- Load the bios of the MICHELIN-starred restaurants in Brazil, written from
-- each restaurant's own website (or, for Mee and Tangará Jean-Georges, the
-- hotel's own page about it). Asked by the product owner on 2026-11-30:
-- "also write bio's for all the places in Brazil based on their website".
-- Source and review file: brazil_restaurant_bios.csv; every claim's
-- original wording in brazil_restaurant_bios_evidence.csv.
--
-- 20 of 24 written. Blank: Oseille, Kan Suke and Fame Osteria (no own
-- website found; Oseille has only a Tock booking page), Kazuo (site down,
-- HTTP 522 on 2026-11-30, not evidence of a closure).
--
-- Same guards as the earlier loads: each row resolves on restaurant_code
-- and its own country_code, never on name; the transaction stops if a code
-- does not resolve to exactly one restaurant, if one already has a starting
-- value, if a bio has a sentence break dash or an award word, or if the
-- loaded count is not 20.
--
-- APPLIED 2026-11-30 on the product owner's request: 628 starting values
-- after (608 before), 20 in Brazil.

begin;

create temp table _bios (restaurant_code text primary key, country_code text not null, about_text text not null, source_url text not null, read_on date not null) on commit drop;

insert into _bios (restaurant_code, country_code, about_text, source_url, read_on) values
  ($b$rest_0140$b$, $b$BR$b$, $b$Lasai is the restaurant of chef Rafa Costa e Silva and his wife Malena Cardiel, set in an old Rio house with a modern, welcoming and informally elegant atmosphere. Its name means tranquil in Euskera, the language of the Basque Country, where the chef did much of his training before returning to Brazil. Using modern techniques, Rafa builds dishes around vegetables from the restaurant's two gardens, in Itanhangá and Vale das Videiras, and from small farmers around Rio de Janeiro, alongside the freshest seafood and fine meats. A single tasting menu is served, by reservation only.$b$, $b$https://lasai.com.br/ https://lasai.com.br/english/$b$, date $b$2026-11-30$b$),
  ($b$rest_1379$b$, $b$BR$b$, $b$Tuju is chef Ivan Ralston's restaurant in São Paulo, with a seasonal cooking that reflects the many cultures that meet in the city. Its tasting menus change with the seasons, which the kitchen names after the rainfall that shapes São Paulo's harvests: humidity, rain, wind and drought. Produce comes mostly from close by, from fish the chef chooses at market to fruit and vegetables from local growers and Brazilian meat raised with social and environmental care. Bread is made from agroecological wheat from Paraná, milled in house on a wooden mill.$b$, $b$https://www.tuju.com.br https://www.tuju.com.br/conceito https://www.tuju.com.br/equipe$b$, date $b$2026-11-30$b$),
  ($b$rest_1384$b$, $b$BR$b$, $b$Oteque is the Rio de Janeiro project of chef Alberto Landgraf, built on high-quality ingredients and a service that is elegant yet casual. Alberto and his team take their inspiration from the purity of nature, aiming to express joy, beauty and comfort throughout their work. The restaurant serves a tasting menu of local, fresh ingredients, with quality and ethical farming practices among its core values.$b$, $b$https://www.oteque.com/ https://www.oteque.com/info$b$, date $b$2026-11-30$b$),
  ($b$rest_1393$b$, $b$BR$b$, $b$Evvai is a modern, creative restaurant with Italian roots, led by chef Luiz Filipe Souza. His personal haute cuisine explores his own origins and the cultural exchange born of Italian immigration to Brazil, a style he calls Oriundi cooking. It is served as a tasting menu in several courses.$b$, $b$https://www.evvai.com.br/ https://www.evvai.com.br/sobre-nos$b$, date $b$2026-11-30$b$),
  ($b$rest_4266$b$, $b$BR$b$, $b$Founded in 2010 by chef Felipe Bronze, Oro serves Brazilian avant-garde cuisine in Leblon, with live fire at the centre of its cooking. Two menus are offered: Criatividade, a longer journey built daily around market ingredients and the seasons, and the more concise Afetividade. Head chefs Guilherme Vaz and Antônio Viegas carry the kitchen's vision forward with Felipe Bronze, while sommelier Cecilia Aldaz, born in Mendoza, Argentina, leads the dining room and the wine list. The intimate room of wood, leather and golden light has an open kitchen and a wine cellar under the stairs.$b$, $b$https://ororestaurante.com.br/en/$b$, date $b$2026-11-30$b$),
  ($b$rest_4267$b$, $b$BR$b$, $b$Mee is the pan-Asian restaurant of the Copacabana Palace, offering a journey through the flavours of Asia with a menu that draws on Japan, Korea, Thailand, China and India. Guests can choose between à la carte, tasting menus that include vegan options, and omakase, in which they place their trust in the chefs. An inspired cocktail list and a broad selection of sake complete the offer.$b$, $b$https://www.belmond.com/en/hotels/south-america/brazil/copacabana-palace-rio-de-janeiro/restaurants-and-bars https://www.belmond.com/en/hotels/south-america/brazil/copacabana-palace-rio-de-janeiro/restaurants-and-bars/modal/mee$b$, date $b$2026-11-30$b$),
  ($b$rest_4268$b$, $b$BR$b$, $b$Casa 201 is an intimate restaurant in Jardim Botânico, led by chef João Paulo Frankenfeld, serving a tasting menu. The team likes to receive guests as if at home, so there is a single seating each night, with everyone welcomed at the same time. The dining room also hosts groups for private events, by reservation only.$b$, $b$https://www.casa201.com.br/$b$, date $b$2026-11-30$b$),
  ($b$rest_4270$b$, $b$BR$b$, $b$San Omakase is a space created to honour Japanese gastronomy and culture, with every detail of the setting, from ceramics and utensils to ingredients and drinks, sought out in Japan. Chef André Kawai selects the fish on the day of each omakase, and his dishes, made with fresh fish and Japanese ingredients, come with colourful and distinctive presentations. The menu is conceived specially for each omakase, so every visit brings something new.$b$, $b$https://www.sanomakase.com.br/$b$, date $b$2026-11-30$b$),
  ($b$rest_4271$b$, $b$BR$b$, $b$Madame Olympe celebrates cooking as an art form, valuing ingredients and their seasons and drawing a link between tradition and the contemporary. Chefs Claude Troisgros and Jessica Trindade combine French technique with the freshness of Brazilian produce in a signature cuisine where each dish expresses creativity and each detail is considered. The restaurant serves a tasting menu in Leblon.$b$, $b$https://madameolympe.com.br/ https://madameolympe.com.br/contato/ https://madameolympe.com.br/o-restaurante/$b$, date $b$2026-11-30$b$),
  ($b$rest_4272$b$, $b$BR$b$, $b$Chef Alex Atala opened D.O.M. in 1999 to develop bold, personal cooking that celebrates the richness of Brazil's biodiversity through native ingredients still little known outside their home regions, such as jambu, tucupi, açaí, priprioca and bacuri. Atala and Geovane Carneiro conceive the menus through immersions in the food cultures of Brazil's different regions and biomes, meeting producers and artisans to choose the best products. The restaurant serves tasting menus only, in a discreet, minimalist room of wood, soft lighting and natural elements arranged for privacy at each table.$b$, $b$https://domrestaurante.com.br/ https://domrestaurante.com.br/sobre/$b$, date $b$2026-11-30$b$),
  ($b$rest_4273$b$, $b$BR$b$, $b$KANOE serves an omakase for devotees of Edo-style sushi, prepared in front of guests and joining chef Tadashi Shiraishi's shari with a rigorous selection of fish aged in house. The experience is built around rice, tracing the balance of its temperature, acidity and texture through the seasonal fish served each night. The minimalist room, its palette inspired by washi rice paper, seats its guests facing the kitchen. The restaurant is named for the chef's maternal grandmother, Kanoe, the first person to support his dream of cooking.$b$, $b$https://kanoerestaurant.com/ https://kanoerestaurant.com/sobre/ https://kanoerestaurant.com/omakase/$b$, date $b$2026-11-30$b$),
  ($b$rest_4274$b$, $b$BR$b$, $b$Kuro is an intimate Japanese restaurant conceived by Davide Bernacca and Catalan chef Gerard Barberan, bringing tradition and modernity together. Its tasting menu follows the omakase format at the counter, where guests watch the itamae prepare each course from the best ingredients of the day. Native fish from the Brazilian coast are aged to deepen their flavour and refine their texture, alongside steamed preparations and dishes grilled on a konro over binchotan charcoal. The team chooses its sake list in person from small breweries in Japan.$b$, $b$https://kuroeshiro.com.br/ https://kuroeshiro.com.br/omakase/$b$, date $b$2026-11-30$b$),
  ($b$rest_4275$b$, $b$BR$b$, $b$Picchi is chef Pier Paolo Picchi's personal Italian kitchen, joining tradition and modernity. It revives his family recipes and follows the seasons, combining typical Italian ingredients with Brazilian artisanal products. Pier Paolo worked in kitchens including Mugaritz in Spain and Guido Ristorante in Italy before opening Picchi in 2007, and in 2014 moved it to a new home at Regent Park on Rua Oscar Freire. Tasting menus are served alongside an à la carte menu.$b$, $b$https://restaurantepicchi.com.br/$b$, date $b$2026-11-30$b$),
  ($b$rest_4276$b$, $b$BR$b$, $b$Murakami is a minimalist Japanese restaurant led by chef Tsuyoshi Murakami, whose cooking starts from the precepts of traditional Japanese cuisine and moves with elegance into modern Japanese gastronomy. Its living menu is created anew every night from the best products of the day. Born in Hokkaido, the chef emigrated to Brazil as a child and later returned to Japan to study its cuisine, working at Ozushi in Tokyo, Shabu Shabu in New York and Kiyokata in Barcelona before coming back to Brazil.$b$, $b$https://www.murakamimu.com/$b$, date $b$2026-11-30$b$),
  ($b$rest_4277$b$, $b$BR$b$, $b$Maní serves contemporary Brazilian cooking under chefs Helena Rizzo and Willem Vandeven, with an emphasis on organic ingredients and small producers. It opened in March 2006 in a little white house in Jardim Paulistano, founded by Helena Rizzo with Giovana Baggio, Rafael Lima, Fernanda Lima and Pedro Paulo Diniz. The kitchen pairs the freshest ingredients with technique and flavour, invention and tradition, guided by simplicity, seasonality and respect for small rural producers. A tasting menu is served alongside an à la carte menu.$b$, $b$https://www.restaurantemani.com.br/ https://www.restaurantemani.com.br/o-mani/ https://www.restaurantemani.com.br/gastronomia/ https://www.restaurantemani.com.br/contato/$b$, date $b$2026-11-30$b$),
  ($b$rest_4279$b$, $b$BR$b$, $b$Jun Sakamoto is an omakase restaurant in the Pinheiros district of São Paulo. Its omakase tasting menu is served in two settings: the Jun Sakamoto experience and the tables.$b$, $b$https://www.junsakamoto.com.br$b$, date $b$2026-11-30$b$),
  ($b$rest_4282$b$, $b$BR$b$, $b$Ryo Gastronomia was founded in São Paulo in 2015 by three childhood friends who wanted to offer authentic Japanese experiences in the city; its name means good things and brotherhood in Japanese. Chef Edson Yamashita leads both the sushi counter and the hot kitchen, serving traditional kaiseki cuisine. Guests sit at the counter, served directly by the chef, or at tables for a sequence of small dishes, each finished with natural leaves, flowers and seasonal ingredients on tableware made to measure. Yamashita moved to Japan at 15 and spent eight years studying and working there, including at Sushi Kan in Kawasaki, before returning to Brazil.$b$, $b$https://www.ryogastronomia.com.br https://www.ryogastronomia.com.br/chef-yamashita$b$, date $b$2026-11-30$b$),
  ($b$rest_4283$b$, $b$BR$b$, $b$Kinoshita traces its roots to Liberdade, the heart of São Paulo's Japanese community, where the immigrant Toshio Kinoshita founded the original restaurant in the late 1970s. In 2008 it moved to a new home in Vila Nova Conceição, keeping the memory of Japanese immigration to Brazil while embracing modern Japanese cooking. The menu is kappo cuisine, balancing simplicity and technique with fresh fish, rare seafood and fine ingredients. Its Krug Room is a private space where menus designed by the chef are paired with Champagne Krug.$b$, $b$https://www.restaurantekinoshita.com.br/ https://restaurantekinoshita.com.br/historia/$b$, date $b$2026-11-30$b$),
  ($b$rest_4284$b$, $b$BR$b$, $b$Oizumi Sushi is an omakase restaurant in São Paulo built around jukusei, the Japanese practice of maturing fish. Chef Danilo Maciel developed his own maturation method, combining traditional Japanese techniques with innovations of his own: each fish is chosen individually and aged under closely monitored temperature and humidity. The sushi rice is seasoned with a house-made vinegar, and premium sakes are selected to bring out the flavours of each piece.$b$, $b$https://oizumisushi.com/ https://oizumisushi.com/o-mestre-da-maturacao/$b$, date $b$2026-11-30$b$),
  ($b$rest_4285$b$, $b$BR$b$, $b$Tangará Jean-Georges, at the Palácio Tangará hotel in São Paulo, combines refined French technique, Asian influences and Brazilian ingredients in à la carte and tasting menus built on local produce. The kitchen is led by Executive Chef André Mendes and Chef Filipe Macambyra. Guests dine in the main room or at the Chef's Table in a private dining room, on the hotel's ground floor overlooking the greenery of Burle Marx Park. The restaurant also serves signature cocktails and keeps its wines in its own cellar.$b$, $b$https://www.oetkerhotels.com/hotels/palacio-tangara/restaurants-bars/ https://www.oetkerhotels.com/hotels/palacio-tangara/restaurants-bars/restaurant-tangara-jean-georges/$b$, date $b$2026-11-30$b$);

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
  where about_text ~ '[–—―−]' or about_text ~ '(^|\s)[-‐‑](\s|$)'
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
      where s.about_text = b.about_text) <> 20
  then raise exception 'expected 20 loaded starting values'; end if;
end $cnt$;

commit;
