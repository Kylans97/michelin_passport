-- Menu prices for Selection restaurants (2026-12-04)
--
-- From staging/prices_*.csv: set menus and pairings from each venue's own site
-- and menus. Only confirmed rows. A bare amount counts as euros only in NL and BE
-- (PRICE_CATEGORIES_PLAN.md decision 7). per_person stays NULL where the venue
-- is silent (read as per person by the view, decision 4). Held back: Cafe
-- Binnenvisser ("5 courses | 49/56", no currency and no explanation) and Familjen
-- (Lisbon, no currency sign). Restaurants: Bono Lisboa, Bottleshop, Candeal, Gioia, Haku, Hatsune, Karak, Xanglot.
--
-- Apply only after review, from the repo root:
--   supabase db query --linked --yes --file supabase/data/enrichment/concierge/prepared_menu_prices_selection_20261204.sql
-- One transaction; every guard raises, which rolls the whole file back.

begin;

create temp table _p (restaurant_code text, country_code text, kind text, menu_name text, amount numeric, currency text,
  per_person boolean, includes_drinks boolean, courses smallint, source_url text) on commit drop;

insert into _p values
  ('rest_4244', 'ES', 'dinner_menu', 'NESSO', 85, 'EUR', true, NULL, NULL, 'https://www.esgioia.es/degustacion-essentia/'),
  ('rest_4244', 'ES', 'dinner_menu', 'NESSO en Mesa Visual', 95, 'EUR', true, NULL, NULL, 'https://www.esgioia.es/degustacion-essentia/'),
  ('rest_4244', 'ES', 'pairing', 'Maridaje de Vinos (NESSO)', 45, 'EUR', NULL, true, NULL, 'https://www.esgioia.es/degustacion-essentia/'),
  ('rest_4244', 'ES', 'pairing', 'Menu Liquido (NESSO)', 39, 'EUR', NULL, true, NULL, 'https://www.esgioia.es/degustacion-essentia/'),
  ('rest_4244', 'ES', 'dinner_menu', 'TUBER WHITE (trufa blanca de Alba)', 250, 'EUR', true, false, NULL, 'https://www.esgioia.es/tuber/'),
  ('rest_4244', 'ES', 'dinner_menu', 'TUBER (same menu with black truffle)', 95, 'EUR', true, false, NULL, 'https://www.esgioia.es/tuber/'),
  ('rest_4216', 'ES', 'dinner_menu', 'Menu degustacion', 100, 'EUR', NULL, NULL, 11, 'https://restaurantecandeal.com/gastronomia'),
  ('rest_4216', 'ES', 'pairing', 'Seleccion de vinos (Menu degustacion)', 80, 'EUR', NULL, true, NULL, 'https://restaurantecandeal.com/gastronomia'),
  ('rest_4216', 'ES', 'dinner_menu', 'Gran Menu', 140, 'EUR', NULL, NULL, 14, 'https://restaurantecandeal.com/gastronomia'),
  ('rest_4216', 'ES', 'pairing', 'Seleccion de vinos (Gran Menu)', 95, 'EUR', NULL, true, NULL, 'https://restaurantecandeal.com/gastronomia'),
  ('rest_4252', 'ES', 'dinner_menu', 'Bohan', 75, 'EUR', true, false, 14, 'https://hakuvalencia.es/omakase/'),
  ('rest_4252', 'ES', 'dinner_menu', 'Honbo', 88, 'EUR', true, false, 18, 'https://hakuvalencia.es/omakase/'),
  ('rest_4252', 'ES', 'dinner_menu', 'Haku', 125, 'EUR', true, false, 22, 'https://hakuvalencia.es/omakase/'),
  ('rest_4252', 'ES', 'dinner_menu', 'Maguro', 75, 'EUR', true, false, 9, 'https://hakuvalencia.es/omakase/'),
  ('rest_4253', 'ES', 'dinner_menu', 'SMALL', 90, 'EUR', true, NULL, 7, 'https://www.restaurantekarak.com/'),
  ('rest_4253', 'ES', 'dinner_menu', 'MEDIUM', 105, 'EUR', true, NULL, 9, 'https://www.restaurantekarak.com/'),
  ('rest_4253', 'ES', 'dinner_menu', 'LARGE', 120, 'EUR', true, NULL, 11, 'https://www.restaurantekarak.com/'),
  ('rest_4254', 'ES', 'dinner_menu', 'Collita', 105, 'EUR', true, NULL, NULL, 'https://xanglotrestaurant.com/'),
  ('rest_4254', 'ES', 'dinner_menu', 'Brot', 70, 'EUR', true, NULL, NULL, 'https://xanglotrestaurant.com/'),
  ('rest_4254', 'ES', 'dinner_menu', 'Sembra', 50, 'EUR', true, NULL, NULL, 'https://xanglotrestaurant.com/'),
  ('rest_4254', 'ES', 'lunch_menu', 'Tardor (mediodia)', 48, 'EUR', NULL, false, NULL, 'https://xanglotrestaurant.com/'),
  ('rest_4254', 'ES', 'dinner_menu', 'Tardor (noche)', 56, 'EUR', NULL, false, NULL, 'https://xanglotrestaurant.com/'),
  ('rest_4286', 'NL', 'other', 'Shared dining menu (groups of 8 to 12)', 59, 'EUR', true, NULL, NULL, 'https://bottleshopams.nl/group-diners'),
  ('rest_4222', 'NL', 'dinner_menu', 'Selection Kaiseki', 85, 'EUR', NULL, NULL, NULL, 'https://hatsune-ams.nl/menu/dinner'),
  ('rest_4222', 'NL', 'dinner_menu', 'Shojin-Inspired Course', 90, 'EUR', NULL, NULL, NULL, 'https://hatsune-ams.nl/menu/dinner'),
  ('rest_4222', 'NL', 'dinner_menu', 'Hatsune Kaiseki', 120, 'EUR', NULL, NULL, NULL, 'https://hatsune-ams.nl/menu/dinner'),
  ('rest_4222', 'NL', 'dinner_menu', 'Premium Kaiseki', 150, 'EUR', NULL, NULL, NULL, 'https://hatsune-ams.nl/menu/dinner'),
  ('rest_4222', 'NL', 'pairing', 'Alcoholic Pairing', 45, 'EUR', NULL, NULL, NULL, 'https://hatsune-ams.nl/menu/dinner'),
  ('rest_4222', 'NL', 'pairing', 'Non-Alcoholic Pairing', 35, 'EUR', NULL, NULL, NULL, 'https://hatsune-ams.nl/menu/dinner'),
  ('rest_4222', 'NL', 'lunch_menu', 'Business Lunch', 50, 'EUR', NULL, NULL, NULL, 'https://hatsune-ams.nl/menu/lunch'),
  ('rest_4243', 'PT', 'dinner_menu', 'Menu Fogo Bono (Fire Bono Menu)', 58.5, 'EUR', true, NULL, NULL, 'https://www.bonolisboa.com/_files/ugd/484bbd_95dcb643ff054993a3b80ee69ad32b6c.pdf');

do $$
declare n int;
begin
  if (select count(*) from _p) <> 31 then raise exception 'expected 31 rows'; end if;
  select count(distinct t.restaurant_code) into n from _p t
    left join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code
   where r.id is null;
  if n <> 0 then raise exception '% codes do not resolve to a restaurant in their country', n; end if;
  if exists (select 1 from _p t join public.restaurants r on r.restaurant_code = t.restaurant_code
              join public.restaurant_prices rp on rp.restaurant_id = r.id)
  then raise exception 'one of these restaurants already has prices: this file has run before, or a venue set its own'; end if;
end $$;

insert into public.restaurant_prices
  (restaurant_id, kind, menu_name, amount, currency, per_person, includes_drinks,
   courses, source_url, checked_on, certainty, set_by, set_at)
select r.id, t.kind, t.menu_name, t.amount, t.currency, t.per_person, t.includes_drinks,
       t.courses, t.source_url, date '2026-12-04', 'confirmed', null, now()
  from _p t join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code;

commit;
