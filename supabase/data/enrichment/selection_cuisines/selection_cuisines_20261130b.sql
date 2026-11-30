-- Bottleshop (rest_4286): Mexican, then Fusion. The product owner decided
-- on 2026-11-30, after selection_cuisines_20261130.sql left it open: "It's
-- Mexican Fusion". Our list has no "Mexican Fusion", so both words, in that
-- order. Supported by its own current menu (https://bottleshopams.nl/menu,
-- "michelada oyster ... tuna tostada ... bbq dorade, guajillo adobo", with
-- Asian and French touches). QA-604.
--
-- APPLIED 2026-11-30, read back.

begin;

do $$ begin
  if exists (select 1 from public.restaurant_cuisines rc join public.restaurants r on r.id = rc.restaurant_id
              where r.restaurant_code = 'rest_4286')
  then raise exception 'Bottleshop already has a cuisine'; end if;
end $$;

insert into public.restaurant_cuisines (restaurant_id, cuisine_id, position, source, source_url, source_label, verified_on)
select r.id, v.cuisine_id, v.position, 'editorial', 'https://bottleshopams.nl/menu', 'Mexican Fusion (product owner, 2026-11-30)', date '2026-11-30'
from (values (237, 1), (213, 2)) as v(cuisine_id, position)
join public.restaurants r on r.restaurant_code = 'rest_4286' and r.country_code = 'NL';

update public.restaurants set cuisine_id = 237
 where restaurant_code = 'rest_4286' and country_code = 'NL' and cuisine_id is null;

do $$ begin
  if (select count(*) from public.restaurant_cuisines rc join public.restaurants r on r.id = rc.restaurant_id
       where r.restaurant_code = 'rest_4286') <> 2
  then raise exception 'expected 2 cuisine rows for Bottleshop'; end if;
end $$;

commit;
