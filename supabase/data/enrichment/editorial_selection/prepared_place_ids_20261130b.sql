-- Fills google_place_id for the three Mantelier Selection restaurants
-- added in Amsterdam on 2026-11-30: rest_4286 Bottleshop, rest_4287 KID,
-- rest_4288 Cafe Binnenvisser. Values from place_ids_20261130b.csv in this
-- folder. Written 2026-11-30. QA-604.
--
-- Method: Google Maps searched for name + address around the stored
-- point; the record's feature id converted to a Place ID and opened back
-- via its place_id URL to the same record. Every pin is within 100 m of
-- the stored coordinates and name and type agree (find-place-id:
-- confirmed). Evidence per row in the CSV beside this file. No Places API
-- key was used.
--
-- Guarded: each row resolves on restaurant_code AND country_code AND
-- google_place_id is null. The block stops (and the transaction rolls
-- back) if the rows to fill are not exactly 3, if any of these Place IDs
-- is already held by a restaurant, or if the update touches other than
-- 3 rows. Uniqueness is per table: hotels are not checked against.
--
-- APPLIED 2026-11-30 on the product owner's word ("Yes, apply all 23"),
-- with supabase db query --linked -f; guards passed, read back row by row
-- against the CSV.

begin;

create temp table _pid(code text, cc text, pid text) on commit drop;
insert into _pid values
    ('rest_4286', 'NL', 'ChIJR-hzRQQJxkcRSCj_Kn5viLE'),
    ('rest_4287', 'NL', 'ChIJp7EcSrwJxkcRzkZCn2g59vU'),
    ('rest_4288', 'NL', 'ChIJF4kga98JxkcR5JZ8m0t42Ig');

do $$
declare n int;
begin
  select count(*) into n from _pid v join public.restaurants r
    on r.restaurant_code = v.code and r.country_code = v.cc and r.google_place_id is null;
  if n <> 3 then raise exception 'expected 3 rows with a null Place ID, found %', n; end if;

  select count(*) into n from public.restaurants r join _pid v on v.pid = r.google_place_id;
  if n <> 0 then raise exception '% of these Place IDs already held by a restaurant', n; end if;

  update public.restaurants r set google_place_id = v.pid
  from _pid v
  where r.restaurant_code = v.code and r.country_code = v.cc and r.google_place_id is null;
  get diagnostics n = row_count;
  if n <> 3 then raise exception 'update touched % rows, expected 3', n; end if;
end $$;

-- Read back: expect 3 rows, each with its new Place ID.
select r.restaurant_code, r.name, r.google_place_id
from _pid v join public.restaurants r on r.restaurant_code = v.code and r.country_code = v.cc
order by 1;

commit;
