-- Album (rest_4260, Antwerp) opening hours, as its own site prints them
-- (https://albumantwerpen.be/, read with Firecrawl 2026-12-02): Monday,
-- Tuesday and Sunday closed; Wednesday 18:00-20:30; Thursday to Saturday
-- 12:00-14:00 and 18:00-20:30. ISO weekdays, 1 = Monday. Veranda's site
-- names its days but no times, so Veranda gets none (times are never
-- made up).
--
--   supabase db query --linked --file prepared_album_opening_hours_20261202.sql

begin;

do $$ begin
  if (select count(*) from public.restaurants where restaurant_code = 'rest_4260' and country_code = 'BE') <> 1
  then raise exception 'rest_4260 does not resolve'; end if;
  if exists (select 1 from public.restaurant_opening_hours h join public.restaurants r on r.id = h.restaurant_id
              where r.restaurant_code = 'rest_4260')
  then raise exception 'Album already has opening hours'; end if;
end $$;

insert into public.restaurant_opening_hours (restaurant_id, weekday, slot, opens_at, closes_at)
select r.id, v.weekday, v.slot, v.opens_at::time, v.closes_at::time
  from public.restaurants r,
       (values (3, 1, '18:00', '20:30'),
               (4, 1, '12:00', '14:00'), (4, 2, '18:00', '20:30'),
               (5, 1, '12:00', '14:00'), (5, 2, '18:00', '20:30'),
               (6, 1, '12:00', '14:00'), (6, 2, '18:00', '20:30')) as v(weekday, slot, opens_at, closes_at)
 where r.restaurant_code = 'rest_4260';

commit;
