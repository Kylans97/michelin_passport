-- APPLIED to production 2026-12-02 with the product owner's approval; read back:
-- 20 restaurants with cuisines, Omakase in the Japanese family, 13 left blank.
-- Cuisines for 20 Mantelier Selection restaurants that had none
-- (product owner, 2026-12-02). Built by build_cuisines_20261202.py from
-- cuisines_20261202.csv (each row's source, the restaurant's own phrase and the
-- independent source that agrees). MICHELIN's label where the restaurant has a
-- MICHELIN page; otherwise 'editorial'. Unclear and blank rows are left out.
-- Also sets restaurants.cuisine_id to the first cuisine where it is empty, as
-- every earlier Selection addition did.
--
--   supabase db query --linked --file prepared_cuisines_20261202.sql

begin;

insert into public.cuisines (name, family_id)
select 'Omakase', f.id from public.cuisine_families f where f.name = 'Japanese'
   and not exists (select 1 from public.cuisines c where c.name = 'Omakase');

create temp table _c0 (code text, cuisine_name text, position smallint, source text, source_url text, source_label text) on commit drop;
insert into _c0 values
  ('rest_4218', 'Seafood', 1, 'editorial', 'https://johndory.nl/', 'Dagverse vis speelt vaak een hoofdrol, aangevuld met lokaal vlees en seizoensgroenten'),
  ('rest_4223', 'Japanese', 1, 'editorial', 'https://www.restaurant-umeno.com/', 'Japanese Omakase · Amsterdam · Since 1978'),
  ('rest_4223', 'Omakase', 2, 'editorial', 'https://www.restaurant-umeno.com/', 'Japanese Omakase · Amsterdam · Since 1978'),
  ('rest_4226', 'French', 1, 'editorial', 'https://www.chezhugo.fr/', 'Notre restaurant de cuisine française à Seillans'),
  ('rest_4227', 'Omakase', 1, 'editorial', 'https://sushioodo.com/', 'Welcome to Sushi Oodo in Amsterdam by Kazuya Matsumoto'),
  ('rest_4227', 'Sushi', 2, 'editorial', 'https://sushioodo.com/', 'Welcome to Sushi Oodo in Amsterdam by Kazuya Matsumoto'),
  ('rest_4229', 'Teppanyaki', 1, 'editorial', 'https://kaiamsterdam.nl/', 'Bij KAI ontmoet de Japanse keuken een wereld aan culinaire invloeden'),
  ('rest_4229', 'Japanese', 2, 'editorial', 'https://kaiamsterdam.nl/', 'Bij KAI ontmoet de Japanse keuken een wereld aan culinaire invloeden'),
  ('rest_4230', 'Italian', 1, 'editorial', 'https://restauranttoscanini.nl/', 'De gerechten komen uit de regionale keukens van Italië'),
  ('rest_4232', 'French', 1, 'editorial', 'https://cafedeklepel.nl/', 'een Bourgondisch wijncafé met een Franse bistrokeuken'),
  ('rest_4236', 'Italian', 1, 'editorial', 'https://enotecacapri.nl/', 'spuntini, klassieke Italiaanse snacks, en kleine gerechten, en pasta'),
  ('rest_4240', 'Mediterranean Cuisine', 1, 'editorial', 'https://www.skizzolisboa.com/', 'Wood fired Mediterranean contemporary menu cooked majorly over fire'),
  ('rest_4242', 'Mediterranean Cuisine', 1, 'editorial', 'https://www.danoilisboa.com/', 'We serve a Mediterranean-inspired menu'),
  ('rest_4248', 'Fusion', 1, 'editorial', 'https://labullagastrobar.com/', 'Cocina fusión de Asia y el Mediterráneo'),
  ('rest_4254', 'Creative', 1, 'editorial', 'https://xanglotrestaurant.com/', 'una cocina creativa, viva y sorprendente'),
  ('rest_4256', 'Omakase', 1, 'editorial', 'https://sushi-misaki.com/', 'Omakase sushi in Amsterdam.'),
  ('rest_4256', 'Sushi', 2, 'editorial', 'https://sushi-misaki.com/', 'Omakase sushi in Amsterdam.'),
  ('rest_4257', 'Omakase', 1, 'editorial', 'https://tewatashi.nl/', 'TEWATASHI specializes in Edo-mae sushi, a traditional style from Tokyo'),
  ('rest_4257', 'Sushi', 2, 'editorial', 'https://tewatashi.nl/', 'TEWATASHI specializes in Edo-mae sushi, a traditional style from Tokyo'),
  ('rest_4258', 'Spanish', 1, 'editorial', 'https://barberta.nl/bar-berta/', 'Spaans georiënteerde tapas bar'),
  ('rest_4259', 'French', 1, 'editorial', 'https://www.louisepetitrestaurant.com/', 'Louise brengt de franse keuken tot leven met pure smaken en traditionele gerechten.'),
  ('rest_4262', 'Seasonal Cuisine', 1, 'editorial', 'https://www.restaurantveranda.be/', 'Zijn seizoensgebonden keuken werkt als vanouds met één menu.'),
  ('rest_4263', 'Seasonal Cuisine', 1, 'editorial', 'https://restaurantblossem.nl/', 'Seizoensgebonden, puur en eerlijk eten'),
  ('rest_4265', 'Scandinavian', 1, 'editorial', 'https://rozegastro.no/', 'Everything is based on seasonal Norwegian ingredients.'),
  ('rest_4408', 'French', 1, 'editorial', 'https://www.jusenpepper.nl/', 'waar de Franse keuken centraal staat en wordt verrijkt met subtiele Aziatische accenten'),
  ('rest_4408', 'Asian Influences', 2, 'editorial', 'https://www.jusenpepper.nl/', 'waar de Franse keuken centraal staat en wordt verrijkt met subtiele Aziatische accenten');

create temp table _c on commit drop as
select c0.code, cu.id as cuisine_id, c0.position, c0.source, c0.source_url, c0.source_label, c0.cuisine_name
  from _c0 c0 left join public.cuisines cu on cu.name = c0.cuisine_name;

do $$ begin
  if (select count(distinct c.code) from _c c join public.restaurants r on r.restaurant_code = c.code
        join public.editorial_selections e on e.restaurant_id = r.id and e.removed_on is null) <> 20 then
    raise exception 'a code is not a current Selection restaurant'; end if;
  if exists (select 1 from _c c join public.restaurants r on r.restaurant_code = c.code
               join public.restaurant_cuisines rc on rc.restaurant_id = r.id) then
    raise exception 'a restaurant already has a cuisine -- this file has run before'; end if;
  if exists (select 1 from _c where cuisine_id is null) then
    raise exception 'a cuisine name does not resolve'; end if;
  if (select count(*) from public.cuisines c join public.cuisine_families f on f.id = c.family_id
       where c.name = 'Omakase' and f.name = 'Japanese') <> 1 then raise exception 'Omakase is not in the Japanese family'; end if;
end $$;

insert into public.restaurant_cuisines (restaurant_id, cuisine_id, position, source, source_url, source_label, verified_on)
select r.id, c.cuisine_id, c.position, c.source, c.source_url, c.source_label, date '2026-12-02'
  from _c c join public.restaurants r on r.restaurant_code = c.code;

update public.restaurants r set cuisine_id = c.cuisine_id
  from _c c where c.code = r.restaurant_code and c.position = 1 and r.cuisine_id is null;

do $$ begin
  if (select count(distinct r.restaurant_code) from public.restaurants r
        join public.restaurant_cuisines_effective x on x.restaurant_id = r.id
       where r.restaurant_code in ('rest_4218', 'rest_4223', 'rest_4226', 'rest_4227', 'rest_4229', 'rest_4230', 'rest_4232', 'rest_4236', 'rest_4240', 'rest_4242', 'rest_4248', 'rest_4254', 'rest_4256', 'rest_4257', 'rest_4258', 'rest_4259', 'rest_4262', 'rest_4263', 'rest_4265', 'rest_4408')) <> 20 then
    raise exception 'post-check failed'; end if;
end $$;

commit;
