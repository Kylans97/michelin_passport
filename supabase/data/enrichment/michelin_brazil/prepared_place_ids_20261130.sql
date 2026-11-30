-- Fills google_place_id for the 20 MICHELIN Brazil restaurants added on
-- 2026-11-30 (rest_4266 Oro to rest_4285, Rio de Janeiro and São Paulo).
-- Values from place_ids_20261130.csv in this folder. Written 2026-11-30.
-- QA-603.
--
-- Lasai (rest_0140) is in the CSV but not here: its existing Place ID is
-- its own record, which Google already shows at its next address
-- (Av. Vieira Souto 460); kept as is, see the CSV notes.
--
-- Hotel restaurants: Mee's ID is the restaurant record, not Copacabana
-- Palace (hotel_195 holds a different ID); Tangará Jean-Georges' ID is the
-- restaurant record, not Palácio Tangará (a separate Google record).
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
-- back) if the rows to fill are not exactly 20, if any of these Place IDs
-- is already held by a restaurant, or if the update touches other than
-- 20 rows. Uniqueness is per table: hotels are not checked against.
--
-- APPLIED 2026-11-30 on the product owner's word ("Yes, apply all 23"),
-- with supabase db query --linked -f; guards passed, read back row by row
-- against the CSV.

begin;

create temp table _pid(code text, cc text, pid text) on commit drop;
insert into _pid values
    ('rest_4266', 'BR', 'ChIJJSAnM03UmwARJ8pWMKzJmP4'),
    ('rest_4267', 'BR', 'ChIJpz_IEFTVmwAR3GAQ-40y2NM'),
    ('rest_4268', 'BR', 'ChIJ62puNIzVmwARX97FjP43YWc'),
    ('rest_4269', 'BR', 'ChIJx3sGNsHVmwARMA5CncK0nsY'),
    ('rest_4270', 'BR', 'ChIJ5yfTpD3VmwARHcakeHhweZo'),
    ('rest_4271', 'BR', 'ChIJE8CiVgDVmwAR79WColXIpss'),
    ('rest_4272', 'BR', 'ChIJ_Qdn5dZZzpQRWJ5lDWdVmSY'),
    ('rest_4273', 'BR', 'ChIJU6gtyC5ZzpQRurkyG9csLFE'),
    ('rest_4274', 'BR', 'ChIJt4WbID5ZzpQROnt6ZE23Bys'),
    ('rest_4275', 'BR', 'ChIJE5cyxftvVwEREVYAEV6Vul4'),
    ('rest_4276', 'BR', 'ChIJtVl600tZzpQR_ime0PfBk4A'),
    ('rest_4277', 'BR', 'ChIJn2_PrFpXzpQR-FcAbYy3OmM'),
    ('rest_4278', 'BR', 'ChIJNbaJJr9ZzpQRP9Y6s2oYcXw'),
    ('rest_4279', 'BR', 'ChIJEWScnHhXzpQRUhXd6D12m0U'),
    ('rest_4280', 'BR', 'ChIJYfLDPLZZzpQRB4RR0EJEbGU'),
    ('rest_4281', 'BR', 'ChIJGyKyqmpXzpQRMbT1Exoy34s'),
    ('rest_4282', 'BR', 'ChIJJSTXZWdXzpQRNHaPeq5OHMk'),
    ('rest_4283', 'BR', 'ChIJs9_bqalZzpQRxKNPIObUrWk'),
    ('rest_4284', 'BR', 'ChIJeULgXSVRzpQRuw7GVNI-QO0'),
    ('rest_4285', 'BR', 'ChIJq6pqFTxRzpQRNk65TqWPGt8');

do $$
declare n int;
begin
  select count(*) into n from _pid v join public.restaurants r
    on r.restaurant_code = v.code and r.country_code = v.cc and r.google_place_id is null;
  if n <> 20 then raise exception 'expected 20 rows with a null Place ID, found %', n; end if;

  select count(*) into n from public.restaurants r join _pid v on v.pid = r.google_place_id;
  if n <> 0 then raise exception '% of these Place IDs already held by a restaurant', n; end if;

  update public.restaurants r set google_place_id = v.pid
  from _pid v
  where r.restaurant_code = v.code and r.country_code = v.cc and r.google_place_id is null;
  get diagnostics n = row_count;
  if n <> 20 then raise exception 'update touched % rows, expected 20', n; end if;
end $$;

-- Read back: expect 20 rows, each with its new Place ID.
select r.restaurant_code, r.name, r.google_place_id
from _pid v join public.restaurants r on r.restaurant_code = v.code and r.country_code = v.cc
order by 1;

commit;
