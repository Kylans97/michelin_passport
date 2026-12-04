-- Opening hours for Selection restaurants (2026-12-04)
--
-- From staging/hours_*.csv, as each venue's own site prints them; ISO weekdays
-- (1 = Monday), slot 1 and 2. Only confirmed rows with clock times; a venue that
-- prints only a start time, reservation slots or days without times gets none
-- (a closing time is never made up). A closing time of 00:00 or 01:00 is after
-- midnight. Restaurants: Bono Lisboa, Chez Hugo, Dynamit, Fismuler, Fyr, Haku, Kaagman & Kortekaas, Mont Blanc, Ofício, Oocker, Remouillage, Roze Gastro, Sala de Despiece, Umeno, Vis aan de Schelde, Wolf Atelier, Élan.
--
-- Apply only after review, from the repo root:
--   supabase db query --linked --yes --file supabase/data/enrichment/concierge/prepared_opening_hours_selection_20261204.sql
-- One transaction; every guard raises, which rolls the whole file back.

begin;

create temp table _h (restaurant_code text, country_code text, weekday smallint, slot smallint, opens_at time, closes_at time) on commit drop;

insert into _h values
  ('rest_4245', 'ES', 1, 1, '13:30', '16:00'),
  ('rest_4245', 'ES', 2, 1, '13:30', '16:00'),
  ('rest_4245', 'ES', 3, 1, '13:30', '16:00'),
  ('rest_4245', 'ES', 4, 1, '13:30', '16:00'),
  ('rest_4245', 'ES', 5, 1, '13:30', '16:00'),
  ('rest_4245', 'ES', 6, 1, '13:00', '16:00'),
  ('rest_4245', 'ES', 1, 2, '20:00', '23:00'),
  ('rest_4245', 'ES', 2, 2, '20:00', '23:00'),
  ('rest_4245', 'ES', 3, 2, '20:00', '23:00'),
  ('rest_4245', 'ES', 4, 2, '20:00', '23:00'),
  ('rest_4245', 'ES', 5, 2, '20:00', '23:00'),
  ('rest_4245', 'ES', 6, 2, '20:00', '23:30'),
  ('rest_4246', 'ES', 1, 1, '13:30', '17:00'),
  ('rest_4246', 'ES', 2, 1, '13:30', '17:00'),
  ('rest_4246', 'ES', 3, 1, '13:30', '17:00'),
  ('rest_4246', 'ES', 4, 1, '13:30', '17:00'),
  ('rest_4246', 'ES', 5, 1, '13:00', '17:00'),
  ('rest_4246', 'ES', 6, 1, '13:00', '17:00'),
  ('rest_4246', 'ES', 7, 1, '13:00', '17:00'),
  ('rest_4246', 'ES', 1, 2, '20:00', '23:45'),
  ('rest_4246', 'ES', 2, 2, '20:00', '23:45'),
  ('rest_4246', 'ES', 3, 2, '20:00', '23:45'),
  ('rest_4246', 'ES', 4, 2, '20:00', '23:45'),
  ('rest_4246', 'ES', 5, 2, '20:00', '23:45'),
  ('rest_4246', 'ES', 6, 2, '20:00', '23:45'),
  ('rest_4246', 'ES', 7, 2, '20:00', '23:45'),
  ('rest_4251', 'ES', 3, 1, '18:30', '01:00'),
  ('rest_4251', 'ES', 4, 1, '18:30', '01:00'),
  ('rest_4251', 'ES', 5, 1, '18:30', '01:00'),
  ('rest_4251', 'ES', 6, 1, '18:30', '01:00'),
  ('rest_4251', 'ES', 7, 1, '18:30', '01:00'),
  ('rest_4252', 'ES', 2, 1, '20:30', '22:00'),
  ('rest_4252', 'ES', 3, 1, '20:30', '22:00'),
  ('rest_4252', 'ES', 4, 1, '13:30', '15:00'),
  ('rest_4252', 'ES', 5, 1, '13:30', '15:00'),
  ('rest_4252', 'ES', 6, 1, '13:30', '15:00'),
  ('rest_4252', 'ES', 4, 2, '20:30', '22:00'),
  ('rest_4252', 'ES', 5, 2, '20:30', '22:00'),
  ('rest_4252', 'ES', 6, 2, '20:30', '22:00'),
  ('rest_4226', 'FR', 3, 1, '19:00', '23:00'),
  ('rest_4226', 'FR', 4, 1, '12:00', '15:00'),
  ('rest_4226', 'FR', 5, 1, '12:00', '15:00'),
  ('rest_4226', 'FR', 6, 1, '12:00', '15:00'),
  ('rest_4226', 'FR', 7, 1, '12:00', '15:00'),
  ('rest_4226', 'FR', 4, 2, '19:00', '23:00'),
  ('rest_4226', 'FR', 5, 2, '19:00', '23:00'),
  ('rest_4226', 'FR', 6, 2, '19:00', '23:00'),
  ('rest_4226', 'FR', 7, 2, '19:00', '23:00'),
  ('rest_4234', 'NL', 1, 1, '17:30', '21:45'),
  ('rest_4234', 'NL', 4, 1, '17:30', '21:45'),
  ('rest_4234', 'NL', 5, 1, '17:30', '21:45'),
  ('rest_4234', 'NL', 6, 1, '12:00', '15:00'),
  ('rest_4234', 'NL', 6, 2, '17:30', '21:45'),
  ('rest_4234', 'NL', 7, 1, '12:00', '15:00'),
  ('rest_4234', 'NL', 7, 2, '17:30', '21:45'),
  ('rest_4255', 'NL', 2, 1, '18:00', '22:00'),
  ('rest_4255', 'NL', 3, 1, '18:00', '22:00'),
  ('rest_4255', 'NL', 4, 1, '18:00', '22:00'),
  ('rest_4255', 'NL', 5, 1, '12:00', '15:00'),
  ('rest_4255', 'NL', 5, 2, '18:00', '22:00'),
  ('rest_4255', 'NL', 6, 1, '12:00', '15:00'),
  ('rest_4255', 'NL', 6, 2, '18:00', '22:00'),
  ('rest_4231', 'NL', 2, 1, '18:00', '22:00'),
  ('rest_4231', 'NL', 3, 1, '18:00', '22:00'),
  ('rest_4231', 'NL', 4, 1, '18:00', '22:00'),
  ('rest_4231', 'NL', 5, 1, '18:00', '22:00'),
  ('rest_4231', 'NL', 6, 1, '18:00', '22:00'),
  ('rest_4208', 'NL', 2, 1, '18:00', '23:30'),
  ('rest_4208', 'NL', 3, 1, '18:00', '23:30'),
  ('rest_4208', 'NL', 4, 1, '18:00', '23:30'),
  ('rest_4208', 'NL', 5, 1, '18:00', '23:30'),
  ('rest_4208', 'NL', 6, 1, '18:00', '23:30'),
  ('rest_4219', 'NL', 1, 1, '15:00', '23:00'),
  ('rest_4219', 'NL', 2, 1, '16:30', '23:00'),
  ('rest_4219', 'NL', 3, 1, '16:30', '23:00'),
  ('rest_4219', 'NL', 4, 1, '16:30', '23:00'),
  ('rest_4219', 'NL', 5, 1, '15:00', '00:00'),
  ('rest_4219', 'NL', 6, 1, '15:00', '00:00'),
  ('rest_4221', 'NL', 4, 1, '18:30', '22:00'),
  ('rest_4221', 'NL', 5, 1, '18:30', '22:00'),
  ('rest_4221', 'NL', 6, 1, '18:30', '22:00'),
  ('rest_4223', 'NL', 3, 1, '19:00', '23:00'),
  ('rest_4223', 'NL', 4, 1, '19:00', '23:00'),
  ('rest_4223', 'NL', 5, 1, '19:00', '23:00'),
  ('rest_4223', 'NL', 6, 1, '19:00', '23:00'),
  ('rest_4223', 'NL', 7, 1, '18:00', '22:00'),
  ('rest_4290', 'NL', 1, 1, '12:00', '14:30'),
  ('rest_4290', 'NL', 1, 2, '17:30', '22:00'),
  ('rest_4290', 'NL', 2, 1, '12:00', '14:30'),
  ('rest_4290', 'NL', 2, 2, '17:30', '22:00'),
  ('rest_4290', 'NL', 3, 1, '12:00', '14:30'),
  ('rest_4290', 'NL', 3, 2, '17:30', '22:00'),
  ('rest_4290', 'NL', 4, 1, '12:00', '14:30'),
  ('rest_4290', 'NL', 4, 2, '17:30', '22:00'),
  ('rest_4290', 'NL', 5, 1, '12:00', '14:30'),
  ('rest_4290', 'NL', 5, 2, '17:30', '22:00'),
  ('rest_4290', 'NL', 6, 1, '17:30', '22:00'),
  ('rest_4290', 'NL', 7, 1, '12:00', '20:00'),
  ('rest_4239', 'NL', 2, 1, '18:00', '01:00'),
  ('rest_4239', 'NL', 3, 1, '18:00', '01:00'),
  ('rest_4239', 'NL', 4, 1, '18:00', '01:00'),
  ('rest_4239', 'NL', 5, 1, '18:00', '01:00'),
  ('rest_4239', 'NL', 6, 1, '12:00', '16:30'),
  ('rest_4239', 'NL', 6, 2, '18:00', '01:00'),
  ('rest_4265', 'NO', 2, 1, '17:00', '22:00'),
  ('rest_4265', 'NO', 3, 1, '17:00', '22:00'),
  ('rest_4265', 'NO', 4, 1, '17:00', '22:00'),
  ('rest_4265', 'NO', 5, 1, '17:00', '22:00'),
  ('rest_4265', 'NO', 6, 1, '17:00', '22:00'),
  ('rest_4265', 'NO', 7, 1, '16:00', '20:00'),
  ('rest_4243', 'PT', 1, 1, '18:00', '23:30'),
  ('rest_4243', 'PT', 2, 1, '18:00', '23:30'),
  ('rest_4243', 'PT', 3, 1, '18:00', '23:30'),
  ('rest_4243', 'PT', 4, 1, '18:00', '23:30'),
  ('rest_4243', 'PT', 5, 1, '18:00', '23:30'),
  ('rest_4243', 'PT', 6, 1, '18:00', '23:30'),
  ('rest_4243', 'PT', 7, 1, '18:00', '23:30'),
  ('rest_4225', 'PT', 2, 1, '18:00', '00:00'),
  ('rest_4225', 'PT', 3, 1, '18:00', '00:00'),
  ('rest_4225', 'PT', 4, 1, '18:00', '00:00'),
  ('rest_4225', 'PT', 5, 1, '18:00', '00:00'),
  ('rest_4225', 'PT', 6, 1, '18:00', '00:00');

do $$
declare n int;
begin
  if (select count(*) from _h) <> 122 then raise exception 'expected 122 rows'; end if;
  select count(distinct t.restaurant_code) into n from _h t
    left join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code
   where r.id is null;
  if n <> 0 then raise exception '% codes do not resolve to a restaurant in their country', n; end if;
  if exists (select 1 from _h t join public.restaurants r on r.restaurant_code = t.restaurant_code
              join public.restaurant_opening_hours h on h.restaurant_id = r.id)
  then raise exception 'one of these restaurants already has opening hours: this file has run before, or a venue set its own'; end if;
end $$;

insert into public.restaurant_opening_hours (restaurant_id, weekday, slot, opens_at, closes_at)
select r.id, t.weekday, t.slot, t.opens_at, t.closes_at
  from _h t join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code;

commit;
