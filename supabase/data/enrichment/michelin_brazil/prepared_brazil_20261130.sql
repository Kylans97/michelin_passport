-- Adds the 19 MICHELIN-starred restaurants in Brazil the catalogue was
-- missing besides Oro (rest_4266, prepared_oro_20261130.sql). Requested by
-- the product owner on 2026-11-30: "Yes add Oro and after that add the full
-- Brazil set". Written 2026-11-30. QA-603.
--
-- Source: MICHELIN's own Brazil list
-- (guide.michelin.com/en/br/restaurants/all-starred, read 2026-11-30, 24
-- restaurants, every page dateAwarded 2026) and each restaurant's MICHELIN
-- page (its schema.org block: address, postcode, telephone, latitude,
-- longitude, servesCuisine, starRating). Websites as MICHELIN links them,
-- or found on the venue's own site where MICHELIN links none (see
-- candidates in README.md). The four already in the catalogue (Tuju, Evvai,
-- Lasai, Oteque) keep their stars; MICHELIN gives the same values.
--
-- Mee is inside Copacabana Palace (hotel_195, a Key hotel at the same
-- address, Avenida Atlântica 1702), so it gets a hotel_restaurants link.
-- Tangará Jean-Georges is inside Palácio Tangará, which is not in hotels,
-- so the property goes in property_name, with no link.
--
-- No Place IDs yet. Codes rest_4267 to rest_4285, in MICHELIN's list order.
-- One transaction; the guards abort it if anything clashes.
--
-- APPLIED 2026-11-30 on the product owner's go ("add the full Brazil set").
-- The first run stopped on the cuisine guard (expected 8, there are 10
-- distinct); nothing was written; the guard now counts distinct ids. The
-- second run committed and its post-conditions passed. Ryo Gastronomia
-- carries the address its own site gives (665, 04531-001), not MICHELIN's
-- (667, 04531-011); the pin is MICHELIN's.

begin;

create temp table _newr (
  code text primary key, name text, city_id uuid, address text, lat float8, lon float8,
  stars smallint, cuisine_id int, cuisine_label text, michelin_url text,
  website_url text, phone text, property_name text) on commit drop;

insert into _newr values
  ('rest_4267', 'Mee', '544b8295-44e6-4cd3-87df-a3de845cef70', 'Avenida Atlântica 1702, Copacabana, Rio de Janeiro - RJ, 22021-001',
   -22.9671007, -43.179147, 1, 329, 'Asian Influences',
   'https://guide.michelin.com/en/rio-de-janeiro-region/rio-de-janeiro/restaurant/mee',
   'https://www.belmond.com/en/hotels/south-america/brazil/copacabana-palace-rio-de-janeiro/restaurants-and-bars', '+552125487070', null),
  ('rest_4268', 'Casa 201', '544b8295-44e6-4cd3-87df-a3de845cef70', 'Rua Lopes Quintas, 201, Jardim Botânico, Rio de Janeiro - RJ, 22460-010',
   -22.964603, -43.220451, 1, 204, 'French Contemporary',
   'https://guide.michelin.com/en/rio-de-janeiro-region/rio-de-janeiro/restaurant/casa-201',
   'https://www.casa201.com.br/', '+5521967070201', null),
  ('rest_4269', 'Oseille', '544b8295-44e6-4cd3-87df-a3de845cef70', 'Rua Joana Angélica, 155, Ipanema, Rio de Janeiro - RJ, 22420-030',
   -22.9830324, -43.2049864, 1, 395, 'Modern Cuisine',
   'https://guide.michelin.com/en/rio-de-janeiro-region/rio-de-janeiro/restaurant/oseille',
   '', '+552138541819', null),
  ('rest_4270', 'San Omakase', '544b8295-44e6-4cd3-87df-a3de845cef70', 'Rua Conde de Bernadotte, 26, loja 103, Leblon, Rio de Janeiro - RJ, 22430-200',
   -22.98085, -43.22252, 1, 226, 'Japanese',
   'https://guide.michelin.com/en/rio-de-janeiro-region/rio-de-janeiro/restaurant/san-omakase-room',
   'https://www.sanomakase.com.br/', '+552121125199', null),
  ('rest_4271', 'Madame Olympe', '544b8295-44e6-4cd3-87df-a3de845cef70', 'Rua Conde de Bernadotte, 26, loja 101, Leblon, Rio de Janeiro - RJ, 22430-200',
   -22.9810638, -43.2227631, 1, 350, 'Creative French',
   'https://guide.michelin.com/en/rio-de-janeiro-region/rio-de-janeiro/restaurant/madame-olympe',
   'https://madameolympe.com.br/', '+5521994830075', null),
  ('rest_4272', 'D.O.M.', 'a01e6e40-cac2-431c-bcd0-d4abbc0eca3d', 'Rua Barão de Capanema, 549, Jardins, São Paulo - SP, 01411-011',
   -23.5661451, -46.667572, 2, 308, 'Creative',
   'https://guide.michelin.com/en/sao-paulo-region/sao-paulo/restaurant/d-o-m',
   'https://domrestaurante.com.br/', '+5511969189947', null),
  ('rest_4273', 'KANOE', 'a01e6e40-cac2-431c-bcd0-d4abbc0eca3d', 'Alameda Itu, 1578, Jardins, São Paulo - SP, 01421-004',
   -23.5578032, -46.6660508, 1, 226, 'Japanese',
   'https://guide.michelin.com/en/sao-paulo-region/sao-paulo/restaurant/kanoe',
   'https://kanoerestaurant.com/', '+5511975052173', null),
  ('rest_4274', 'Kuro', 'a01e6e40-cac2-431c-bcd0-d4abbc0eca3d', 'Rua Padre João Manuel, 712, Jardins, São Paulo - SP, 01411-000',
   -23.5636428, -46.6641507, 1, 226, 'Japanese',
   'https://guide.michelin.com/en/sao-paulo-region/sao-paulo/restaurant/kuro',
   'https://kuroeshiro.com.br/', '+5511912550906', null),
  ('rest_4275', 'Picchi', 'a01e6e40-cac2-431c-bcd0-d4abbc0eca3d', 'Rua Oscar Freire, 533, Jardins, São Paulo - SP, 01426-001',
   -23.5653892, -46.6666262, 1, 223, 'Italian',
   'https://guide.michelin.com/en/sao-paulo-region/sao-paulo/restaurant/picchi',
   'https://restaurantepicchi.com.br/', '+551130655560', null),
  ('rest_4276', 'Murakami', 'a01e6e40-cac2-431c-bcd0-d4abbc0eca3d', 'Alameda Lorena, 1186, Jardins, São Paulo - SP, 01424-004',
   -23.5660139, -46.6634795, 1, 384, 'Japanese Contemporary',
   'https://guide.michelin.com/en/sao-paulo-region/sao-paulo/restaurant/murakami',
   'https://www.murakamimu.com/', '+5511971031186', null),
  ('rest_4277', 'Maní', 'a01e6e40-cac2-431c-bcd0-d4abbc0eca3d', 'Rua Joaquim Antunes, 210, Pinheiros, São Paulo - SP, 05415-000',
   -23.5663215, -46.6797249, 1, 308, 'Creative',
   'https://guide.michelin.com/en/sao-paulo-region/sao-paulo/restaurant/mani',
   'https://www.restaurantemani.com.br/', '+551130854148', null),
  ('rest_4278', 'Kan Suke', 'a01e6e40-cac2-431c-bcd0-d4abbc0eca3d', 'Rua Manoel da Nóbrega, 76, loja 12, Paraíso, São Paulo - SP, 01401-000',
   -23.5684, -46.64936, 1, 226, 'Japanese',
   'https://guide.michelin.com/en/sao-paulo-region/sao-paulo/restaurant/kan-suke',
   '', '+5511928125885', null),
  ('rest_4279', 'Jun Sakamoto', 'a01e6e40-cac2-431c-bcd0-d4abbc0eca3d', 'Rua Lisboa, 55, Pinheiros, São Paulo - SP, 05413-000',
   -23.563121, -46.6771879, 1, 226, 'Japanese',
   'https://guide.michelin.com/en/sao-paulo-region/sao-paulo/restaurant/jun-sakamoto',
   'https://www.junsakamoto.com.br/', '+551130886019', null),
  ('rest_4280', 'Fame Osteria', 'a01e6e40-cac2-431c-bcd0-d4abbc0eca3d', 'Rua Oscar Freire, 216, Jardins, São Paulo - SP, 01426-001',
   -23.5673009, -46.6641133, 1, 224, 'Italian Contemporary',
   'https://guide.michelin.com/en/sao-paulo-region/sao-paulo/restaurant/fame-osteria',
   '', '+5511993644442', null),
  ('rest_4281', 'Kazuo', 'a01e6e40-cac2-431c-bcd0-d4abbc0eca3d', 'Rua Prudente Correia, 432, Jardim Europa, São Paulo - SP, 01450-030',
   -23.5768215, -46.6865408, 1, 329, 'Asian Influences',
   'https://guide.michelin.com/en/sao-paulo-region/sao-paulo/restaurant/kazuo',
   'https://kazuorestaurante.com.br/', '+5511966407596', null),
  ('rest_4282', 'Ryo Gastronomia', 'a01e6e40-cac2-431c-bcd0-d4abbc0eca3d', 'Rua Pedroso Alvarenga, 665, Itaim Bibi, São Paulo - SP, 04531-001',
   -23.5814487, -46.6769049, 1, 226, 'Japanese',
   'https://guide.michelin.com/en/sao-paulo-region/sao-paulo/restaurant/ryo-gastronomia',
   'https://www.ryogastronomia.com.br/', '+5511992212525', null),
  ('rest_4283', 'Kinoshita', 'a01e6e40-cac2-431c-bcd0-d4abbc0eca3d', 'Rua Jacques Félix, 405, Vila Nova Conceição, São Paulo - SP, 04509-000',
   -23.5918216, -46.6712197, 1, 226, 'Japanese',
   'https://guide.michelin.com/en/sao-paulo-region/sao-paulo/restaurant/kinoshita',
   'https://www.restaurantekinoshita.com.br/', '+551138496940', null),
  ('rest_4284', 'Oizumi Sushi', 'a01e6e40-cac2-431c-bcd0-d4abbc0eca3d', 'Rua Califórnia, 785, Brooklin, São Paulo - SP, 04566-061',
   -23.6115894, -46.6837962, 1, 226, 'Japanese',
   'https://guide.michelin.com/en/sao-paulo-region/sao-paulo/restaurant/oizumi-sushi',
   'https://oizumisushi.com/', '+5511937245388', null),
  ('rest_4285', 'Tangará Jean-Georges', 'a01e6e40-cac2-431c-bcd0-d4abbc0eca3d', 'Rua Deputado Laércio Corte, 1501, Panamby, São Paulo - SP, 05706-290',
   -23.6319967, -46.7228448, 1, 170, 'Contemporary',
   'https://guide.michelin.com/en/sao-paulo-region/sao-paulo/restaurant/tangara-jean-georges',
   'https://www.oetkerhotels.com/hotels/palacio-tangara/restaurants-bars/restaurant-tangara-jean-georges/', '+551140944040', 'Palácio Tangará');

-- Guards: 19 rows; none of the codes, MICHELIN pages or phones exists yet;
-- nothing already in the catalogue within 50 m of a new pin (Maní is
-- about 107 m from Evvai on the same street, a different venue); the two
-- cities resolve to Brazil. Never matched on name.
do $$
declare n int;
begin
  if (select count(*) from _newr) <> 19 then raise exception 'expected 19 rows'; end if;
  if exists (select 1 from _newr where website_url like '{{%') then raise exception 'a website placeholder is left'; end if;
  select count(*) into n from public.cities
   where id in ('544b8295-44e6-4cd3-87df-a3de845cef70', 'a01e6e40-cac2-431c-bcd0-d4abbc0eca3d') and country_code = 'BR';
  if n <> 2 then raise exception 'Rio and São Paulo do not both resolve to BR'; end if;
  select count(*) into n from public.restaurants r
   where r.restaurant_code in (select code from _newr)
      or r.michelin_url in (select michelin_url from _newr)
      or replace(replace(replace(r.phone, ' ', ''), '-', ''), '(', '') in (select phone from _newr)
      or exists (select 1 from _newr x
                  where st_dwithin(r.location, st_setsrid(st_makepoint(x.lon, x.lat), 4326)::geography, 50));
  if n <> 0 then raise exception '% existing rows clash with the new ones', n; end if;
  if (select count(*) from public.cuisines where id in (select cuisine_id from _newr)) <> (select count(distinct cuisine_id) from _newr) then
    raise exception 'a cuisine id does not resolve'; end if;
end $$;

insert into public.restaurants (restaurant_code, name, michelin_stars, inclusion_reason, city_id, country_code,
                                address, location, michelin_url, website_url, phone, property_name, status)
select x.code, x.name, x.stars, 'michelin_star', x.city_id, 'BR', x.address,
       st_setsrid(st_makepoint(x.lon, x.lat), 4326)::geography,
       x.michelin_url, nullif(x.website_url, ''), x.phone, x.property_name, 'open'
  from _newr x;

insert into public.award_history (entity_type, entity_id, guide_year, award_type, award_value, is_current, announced_on)
select 'restaurant', r.id, 2026, 'michelin_stars', x.stars, true, null
  from _newr x join public.restaurants r on r.restaurant_code = x.code;

insert into public.restaurant_cuisines (restaurant_id, cuisine_id, position, source, source_url, source_label, verified_on)
select r.id, x.cuisine_id, 1, 'michelin', x.michelin_url, x.cuisine_label, date '2026-11-30'
  from _newr x join public.restaurants r on r.restaurant_code = x.code;

insert into public.hotel_restaurants (hotel_id, restaurant_id, link_confidence, evidence, verified_at)
select h.id, r.id, 'exact',
       'MICHELIN places Mee at Avenida Atlântica 1702, Copacabana, and links the Belmond Copacabana Palace page; hotel_195 is at the same address, 2026-11-30.',
       now()
  from public.hotels h, public.restaurants r
 where h.hotel_code = 'hotel_195' and h.country_code = 'BR' and r.restaurant_code = 'rest_4267'
on conflict (hotel_id, restaurant_id) do nothing;

-- Post-conditions: MICHELIN's Brazil list exactly (2 three-star: Evvai,
-- Tuju; 3 two-star: Lasai, Oro, D.O.M.; 19 one-star), one current 2026
-- star row each.
do $$
declare n int;
begin
  if (select count(*) from public.restaurants where country_code = 'BR' and michelin_stars = 3) <> 2
    then raise exception 'expected 2 BR three-stars'; end if;
  if (select count(*) from public.restaurants where country_code = 'BR' and michelin_stars = 2) <> 3
    then raise exception 'expected 3 BR two-stars'; end if;
  if (select count(*) from public.restaurants where country_code = 'BR' and michelin_stars = 1) <> 19
    then raise exception 'expected 19 BR one-stars'; end if;
  select count(*) into n from public.award_history ah join public.restaurants r on r.id = ah.entity_id
   where ah.entity_type = 'restaurant' and ah.award_type = 'michelin_stars' and ah.is_current
     and r.country_code = 'BR' and ah.guide_year = 2026 and ah.award_value = r.michelin_stars;
  if n <> 24 then raise exception 'expected 24 current 2026 BR star rows, found %', n; end if;
  if (select count(*) from public.hotel_restaurants hr join public.restaurants r on r.id = hr.restaurant_id
       where r.restaurant_code = 'rest_4267') <> 1 then raise exception 'Mee hotel link missing'; end if;
end $$;

commit;
