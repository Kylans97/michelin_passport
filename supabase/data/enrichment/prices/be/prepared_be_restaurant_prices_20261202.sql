-- Belgian Selection prices, first batch (2026-12-02): Veranda and Album in
-- Antwerp, read with Firecrawl from each venue's own site. Every row and its
-- basis is in be_menu_prices_20261202.csv beside this file. InVINcible and
-- Bar Bordell publish no menu prices and are left out.
--
-- Veranda prints euro signs. Album's menu (two page images of a PDF on its
-- site) prints bare amounts, read as euros: the product owner extended
-- PRICE_CATEGORIES_PLAN.md decision 7 (Dutch menus without a currency sign
-- are read as euros) to Belgium on 2026-12-02 ("Yes, count as euros").
-- Neither venue says per
-- person, so per_person stays NULL, as for the Dutch imports.
--
-- Apply explicitly after review:
--   supabase db query --linked --file prepared_be_restaurant_prices_20261202.sql
-- One transaction; every guard raises, which rolls the whole file back.

begin;

create temp table _p (
  restaurant_code text, kind text, menu_name text, amount numeric, currency text,
  per_person boolean, includes_drinks boolean, courses smallint, source_url text,
  checked_on date, certainty text) on commit drop;

insert into _p values
  ('rest_4262', 'lunch_menu', 'Lunch 2 gangen', 45, 'EUR', NULL, NULL, 2, 'https://www.restaurantveranda.be/', '2026-12-02', 'confirmed'),
  ('rest_4262', 'lunch_menu', 'Lunch 3 gangen', 55, 'EUR', NULL, NULL, 3, 'https://www.restaurantveranda.be/', '2026-12-02', 'confirmed'),
  ('rest_4262', 'lunch_menu', 'Lunch 4 gangen', 69, 'EUR', NULL, NULL, 4, 'https://www.restaurantveranda.be/', '2026-12-02', 'confirmed'),
  ('rest_4262', 'lunch_menu', 'Lunch 5 gangen', 82, 'EUR', NULL, NULL, 5, 'https://www.restaurantveranda.be/', '2026-12-02', 'confirmed'),
  ('rest_4262', 'dinner_menu', 'Diner 4 gangen', 69, 'EUR', NULL, NULL, 4, 'https://www.restaurantveranda.be/', '2026-12-02', 'confirmed'),
  ('rest_4262', 'dinner_menu', 'Diner 5 gangen', 82, 'EUR', NULL, NULL, 5, 'https://www.restaurantveranda.be/', '2026-12-02', 'confirmed'),
  ('rest_4260', 'dinner_menu', 'Dinner 5 courses', 85, 'EUR', NULL, false, 5, 'https://albumantwerpen.be/pdf-35a1a747', '2026-12-02', 'confirmed'),
  ('rest_4260', 'lunch_menu', 'Lunch 2 courses', 55, 'EUR', NULL, false, 2, 'https://albumantwerpen.be/pdf-35a1a747', '2026-12-02', 'confirmed'),
  ('rest_4260', 'lunch_menu', 'Lunch 3 courses', 65, 'EUR', NULL, false, 3, 'https://albumantwerpen.be/pdf-35a1a747', '2026-12-02', 'confirmed'),
  ('rest_4260', 'lunch_menu', 'Lunch 4 courses', 75, 'EUR', NULL, false, 4, 'https://albumantwerpen.be/pdf-35a1a747', '2026-12-02', 'confirmed'),
  ('rest_4260', 'pairing', 'Wine arrangement', 48, 'EUR', NULL, true, NULL, 'https://albumantwerpen.be/pdf-35a1a747', '2026-12-02', 'confirmed'),
  ('rest_4260', 'pairing', 'Non alcoholic pairing', 40, 'EUR', NULL, true, NULL, 'https://albumantwerpen.be/pdf-35a1a747', '2026-12-02', 'confirmed');

do $$
declare n int;
begin
  if (select count(*) from _p) <> 12 then raise exception 'expected 12 rows'; end if;
  select count(distinct p.restaurant_code) into n from _p p
    left join public.restaurants r on r.restaurant_code = p.restaurant_code and r.country_code = 'BE'
   where r.id is null;
  if n <> 0 then raise exception '% codes do not resolve to a Belgian restaurant', n; end if;
  if exists (select 1 from _p p join public.restaurants r on r.restaurant_code = p.restaurant_code
               join public.restaurant_prices rp on rp.restaurant_id = r.id)
  then raise exception 'one of these restaurants already has prices -- this file has run before, or a venue set its own'; end if;
end $$;

insert into public.restaurant_prices
  (restaurant_id, kind, menu_name, amount, currency, per_person, includes_drinks,
   courses, source_url, checked_on, certainty, set_by, set_at)
select r.id, p.kind, p.menu_name, p.amount, p.currency, p.per_person, p.includes_drinks,
       p.courses, p.source_url, p.checked_on, p.certainty, null, now()
  from _p p join public.restaurants r on r.restaurant_code = p.restaurant_code and r.country_code = 'BE';

commit;
