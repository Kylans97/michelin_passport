-- Cuisines for four more Selection restaurants from their own words alone,
-- on the product owner's word, 2026-12-02 ("and if you can pull something
-- from the websites of the rest, I checked Elan but can't find a kitchen
-- type there"). Read the same day from each own site; source_label is the
-- site's own phrase. The other seven describe a format or their produce,
-- not a cuisine, and stay blank (see README.md).
-- APPLIED 2026-12-02, read back.

begin;

create temp table _c0 (code text, cuisine_name text, position smallint, source_url text, source_label text) on commit drop;
insert into _c0 values
  ('rest_4241', 'Scandinavian', 1, 'https://www.familjen.pt/', 'Rooted in Nordic culinary philosophy yet infused with global flavors'),
  ('rest_4243', 'Creative', 1, 'https://www.bonolisboa.com/', 'A contemporary, creative cuisine guided by flavour'),
  ('rest_4243', 'Contemporary', 2, 'https://www.bonolisboa.com/', 'A contemporary, creative cuisine guided by flavour'),
  ('rest_4255', 'Contemporary', 1, 'https://www.restaurantfyr.nl/', 'Contemporary Dining Experience in Amsterdam'),
  ('rest_4409', 'Seasonal Cuisine', 1, 'https://bar-bet.nl/', 'we koken met het seizoen, dus de kaart verandert regelmatig');

create temp table _c on commit drop as
select c0.*, cu.id as cuisine_id from _c0 c0 left join public.cuisines cu on cu.name = c0.cuisine_name;

do $$ begin
  if exists (select 1 from _c where cuisine_id is null) then raise exception 'a cuisine does not resolve'; end if;
  if exists (select 1 from _c c join public.restaurants r on r.restaurant_code = c.code
               join public.restaurant_cuisines rc on rc.restaurant_id = r.id) then
    raise exception 'a restaurant already has a cuisine -- this file has run before'; end if;
  if (select count(distinct c.code) from _c c join public.restaurants r on r.restaurant_code = c.code
        join public.editorial_selections e on e.restaurant_id = r.id and e.removed_on is null) <> 4 then
    raise exception 'not four current Selection restaurants'; end if;
end $$;

insert into public.restaurant_cuisines (restaurant_id, cuisine_id, position, source, source_url, source_label, verified_on)
select r.id, c.cuisine_id, c.position, 'editorial', c.source_url, c.source_label, date '2026-12-02'
  from _c c join public.restaurants r on r.restaurant_code = c.code;

update public.restaurants r set cuisine_id = c.cuisine_id
  from _c c where c.code = r.restaurant_code and c.position = 1 and r.cuisine_id is null;

commit;
