-- Hatsune (rest_4222, Amsterdam): cuisine Omakase on the product owner's
-- word, 2026-12-02 ("Hatsune is also Omakase"). Its own site is a single
-- word and names no cuisine, so the research had left it blank.
-- APPLIED 2026-12-02, read back.

begin;

do $$ begin
  if exists (select 1 from public.restaurant_cuisines rc join public.restaurants r on r.id = rc.restaurant_id
              where r.restaurant_code = 'rest_4222') then
    raise exception 'Hatsune already has a cuisine'; end if;
  if (select count(*) from public.cuisines where name = 'Omakase') <> 1 then
    raise exception 'Omakase does not resolve'; end if;
end $$;

insert into public.restaurant_cuisines (restaurant_id, cuisine_id, position, source, source_url, source_label, verified_on)
select r.id, c.id, 1, 'editorial', r.website_url, 'omakase (product owner, 2026-12-02)', date '2026-12-02'
  from public.restaurants r, public.cuisines c
 where r.restaurant_code = 'rest_4222' and c.name = 'Omakase';

update public.restaurants r set cuisine_id = c.id
  from public.cuisines c
 where r.restaurant_code = 'rest_4222' and c.name = 'Omakase' and r.cuisine_id is null;

do $$ begin
  if (select count(*) from public.restaurant_cuisines rc join public.restaurants r on r.id = rc.restaurant_id
       where r.restaurant_code = 'rest_4222') <> 1 then raise exception 'post-check failed'; end if;
end $$;

commit;
