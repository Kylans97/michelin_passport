-- Backfill: Selection categories for the current Selection restaurants.
--
-- Written 2026-12-16. Plan and the reviewed proposals:
-- docs/Architecture/SELECTION_CATEGORIES_PLAN.md (table "Proposed
-- category per current restaurant"). Needs migration
-- 20261102470000_add_selection_categories.sql first, and
-- prepared_insert_20261216_peps_francois_paulus.sql before it (its two
-- venues must be Selection members).
--
-- Covers the 44 restaurants whose proposal is not marked check, plus
-- Peps (rest_4411) and Wijnbar Paulus (rest_4412) from
-- prepared_insert_20261216_peps_francois_paulus.sql: 46 restaurants,
-- 59 category rows. The 21 rows marked check wait for the
-- product owner's decision and are NOT in this file:
--   rest_4237 InVINcible
--   rest_4249 La Perla
--   rest_4245 Fismuler
--   rest_4246 Sala de Despiece
--   rest_4247 Tramo
--   rest_4250 Cávala
--   rest_4251 Dynamit
--   rest_4226 Chez Hugo
--   rest_4238 Boon & de Koot
--   rest_4211 Camarat
--   rest_4287 KID
--   rest_4228 Parea
--   rest_4221 Remouillage
--   rest_4227 Sushi Oodo
--   rest_4209 Troef
--   rest_4263 Blossem
--   rest_4217 Onglet
--   rest_4264 Pikaar
--   rest_4224 Héroine
--   rest_4243 Bono Lisboa
--   rest_4240 Skizzo
--
-- Keyed on restaurant_code (never on name). Guards raise before any
-- write: every code exists and is a current Selection member, every slug
-- exists, and none of these restaurants has a category yet (so a second
-- run is refused). Apply only on the product owner's explicit "apply".

begin;

create temp table _rsc (restaurant_code text, slug text, position smallint) on commit drop;
insert into _rsc values
  ('rest_4260', 'bistro', 1),
  ('rest_4261', 'wine_bar', 1),
  ('rest_4262', 'gastronomic', 1),
  ('rest_4248', 'small_plates', 1),
  ('rest_4244', 'gastronomic', 1),
  ('rest_4216', 'gastronomic', 1),
  ('rest_4252', 'gastronomic', 1),
  ('rest_4253', 'gastronomic', 1),
  ('rest_4254', 'gastronomic', 1),
  ('rest_4286', 'wine_bar', 1),
  ('rest_4286', 'bistro', 2),
  ('rest_4288', 'wine_bar', 1),
  ('rest_4288', 'bistro', 2),
  ('rest_4232', 'wine_bar', 1),
  ('rest_4232', 'bistro', 2),
  ('rest_4210', 'wine_bar', 1),
  ('rest_4210', 'bistro', 2),
  ('rest_4234', 'bistro', 1),
  ('rest_4236', 'wine_bar', 1),
  ('rest_4236', 'bistro', 2),
  ('rest_4255', 'gastronomic', 1),
  ('rest_4222', 'chefs_counter', 1),
  ('rest_4222', 'gastronomic', 2),
  ('rest_4218', 'gastronomic', 1),
  ('rest_4218', 'wine_bar', 2),
  ('rest_4231', 'gastronomic', 1),
  ('rest_4229', 'chefs_counter', 1),
  ('rest_4208', 'gastronomic', 1),
  ('rest_4219', 'wine_bar', 1),
  ('rest_4219', 'bistro', 2),
  ('rest_1841', 'chefs_counter', 1),
  ('rest_1841', 'gastronomic', 2),
  ('rest_4289', 'gastronomic', 1),
  ('rest_4233', 'bistro', 1),
  ('rest_4235', 'bistro', 1),
  ('rest_4256', 'chefs_counter', 1),
  ('rest_1840', 'gastronomic', 1),
  ('rest_4257', 'chefs_counter', 1),
  ('rest_4291', 'bistro', 1),
  ('rest_4230', 'bistro', 1),
  ('rest_4223', 'chefs_counter', 1),
  ('rest_4223', 'gastronomic', 2),
  ('rest_4290', 'gastronomic', 1),
  ('rest_4220', 'bistro', 1),
  ('rest_4239', 'gastronomic', 1),
  ('rest_4410', 'bistro', 1),
  ('rest_4258', 'small_plates', 1),
  ('rest_4259', 'bistro', 1),
  ('rest_4409', 'small_plates', 1),
  ('rest_4409', 'wine_bar', 2),
  ('rest_4408', 'bistro', 1),
  ('rest_4265', 'bistro', 1),
  ('rest_4242', 'bistro', 1),
  ('rest_4241', 'bistro', 1),
  ('rest_4225', 'small_plates', 1),
  ('rest_4225', 'wine_bar', 2),
  ('rest_4411', 'small_plates', 1),
  ('rest_4411', 'wine_bar', 2),
  ('rest_4412', 'wine_bar', 1);

do $$
declare n int;
begin
  select count(*) into n from _rsc x
   where not exists (select 1 from public.restaurants r
                       join public.editorial_selections e on e.restaurant_id = r.id and e.removed_on is null
                      where r.restaurant_code = x.restaurant_code);
  if n > 0 then raise exception '% rows name a code that is not a current Selection restaurant', n; end if;

  select count(*) into n from _rsc x
   where not exists (select 1 from public.selection_categories c where c.slug = x.slug);
  if n > 0 then raise exception '% rows name an unknown category', n; end if;

  select count(*) into n from public.restaurant_selection_categories rsc
    join public.restaurants r on r.id = rsc.restaurant_id
   where r.restaurant_code in (select restaurant_code from _rsc);
  if n > 0 then raise exception 'already applied: % category rows exist for these restaurants', n; end if;
end;
$$;

insert into public.restaurant_selection_categories (restaurant_id, category_id, position)
select r.id, c.id, x.position
  from _rsc x
  join public.restaurants r on r.restaurant_code = x.restaurant_code
  join public.selection_categories c on c.slug = x.slug;

do $$
declare n int;
begin
  select count(*) into n from public.restaurant_selection_categories rsc
    join public.restaurants r on r.id = rsc.restaurant_id
   where r.restaurant_code in (select restaurant_code from _rsc);
  if n <> 59 then raise exception 'post-check: expected 59 rows, found %', n; end if;
  select count(*) into n from (select distinct restaurant_code from _rsc) x
   where not exists (select 1 from public.restaurant_selection_categories rsc
                       join public.restaurants r on r.id = rsc.restaurant_id
                      where r.restaurant_code = x.restaurant_code and rsc.position = 1);
  if n > 0 then raise exception 'post-check: % restaurants without a main category', n; end if;
end;
$$;

commit;
