-- Fills google_place_id for the Mantelier Selection restaurants that had
-- none. Values from place_ids_20261130.csv in this folder, which records
-- the evidence per row. Requested on 2026-11-30 (find and fill the missing
-- Place IDs for every Selection restaurant). Written 2026-11-30.
--
-- Scope, read from production on 2026-11-30: restaurants with a current
-- editorial_selections row (removed_on is null) and google_place_id null.
-- 24 rows. 23 confirmed (step 1); Restobar Massalia in step 2, approved
-- by the product owner despite Google's house number.
--
-- Method: Google Maps searched for name + address around the stored
-- point; the record's feature id converted to a Place ID and opened back
-- via its place_id URL to the same record. Every pin is 0 to 23 m from the
-- stored coordinates (find-place-id: under 100 m with name and type
-- agreeing is confirmed). No Places API key was used.
--
-- Each update is keyed on restaurant_code AND country_code and guarded by
-- google_place_id is null, so it cannot overwrite a value set meanwhile.
--
-- APPLIED 2026-11-30, steps 1 and 2, on the product owner's word ("Alle 24
-- toepassen"). Step 0 read against production first. QA-589.

-- ============================================================
-- 0. Checks: read before running step 1
-- ============================================================

-- Expect zero rows: no restaurant already holds one of these Place IDs
-- (uniqueness is per table; hotels may legitimately share one).
with v(code, cc, pid) as (values
  ('rest_4237', 'BE', 'ChIJO5gm1vX2w0cRU3howYQQksY'),
  ('rest_4260', 'BE', 'ChIJ6asDKaP3w0cR_I10j68RzpM'),
  ('rest_4261', 'BE', 'ChIJbcK0lsj3w0cRdXTEoVEsS2I'),
  ('rest_4262', 'BE', 'ChIJhfJLdBb3w0cRBj6PHz7VtXY'),
  ('rest_4248', 'ES', 'ChIJf4TOTBzUDA0RYIyHJ3ynmDQ'),
  ('rest_4249', 'ES', 'ChIJIRnw8UXjcg0RbMiT4Yi5eEE'),
  ('rest_4250', 'ES', 'ChIJJb63djj3cg0RU18rJLh37yw'),
  ('rest_4251', 'ES', 'ChIJW3etcR73cg0RhPUlUHnJCPU'),
  ('rest_4252', 'ES', 'ChIJ5dTDQuRJYA0RvQgCjisypR8'),
  ('rest_4253', 'ES', 'ChIJa-MJM1JPYA0Rq6ONXWEKOso'),
  ('rest_4254', 'ES', 'ChIJSdMJq6hJYA0RUnb0oRdUAvc'),
  ('rest_4226', 'FR', 'ChIJaQSENDUczBIRSzcWhI2OwZs'),
  ('rest_4218', 'NL', 'ChIJ9cFXrZQJxkcRGXsvCm7RXrY'),
  ('rest_4219', 'NL', 'ChIJJ-GI7zIJxkcRRZmMA-yM5ko'),
  ('rest_4220', 'NL', 'ChIJ36X2JADhxUcRrpPh9rHZAV8'),
  ('rest_4227', 'NL', 'ChIJ2ekZcTcJxkcR-XCve70AEIA'),
  ('rest_4238', 'NL', 'ChIJoQ9GfAAJxkcR4i1LEGIiXDE'),
  ('rest_4239', 'NL', 'ChIJ6aWA3ssJxkcRr-roXgFOyi8'),
  ('rest_4255', 'NL', 'ChIJB1myJIAJxkcRW0rQWiDiR8U'),
  ('rest_4263', 'NL', 'ChIJwRJqjfGhxkcRcC8OSHd9KYg'),
  ('rest_4264', 'NL', 'ChIJ-xau4hzHxkcRsp06oAcwECs'),
  ('rest_4265', 'NO', 'ChIJU0McUT5vQUYRC_36WzXfQfk'),
  ('rest_4225', 'PT', 'ChIJARTdDX80GQ0RadfUbgQBkzQ'),
  ('rest_4233', 'NL', 'ChIJl2knMgAJxkcRLbKvpEZt-VM')
)
select r.restaurant_code, r.name, r.google_place_id
from public.restaurants r join v on v.pid = r.google_place_id;

-- Expect 24 rows, every one with google_place_id null and a current
-- Selection entry.
with v(code, cc) as (values
  ('rest_4237', 'BE'),
  ('rest_4260', 'BE'),
  ('rest_4261', 'BE'),
  ('rest_4262', 'BE'),
  ('rest_4248', 'ES'),
  ('rest_4249', 'ES'),
  ('rest_4250', 'ES'),
  ('rest_4251', 'ES'),
  ('rest_4252', 'ES'),
  ('rest_4253', 'ES'),
  ('rest_4254', 'ES'),
  ('rest_4226', 'FR'),
  ('rest_4218', 'NL'),
  ('rest_4219', 'NL'),
  ('rest_4220', 'NL'),
  ('rest_4227', 'NL'),
  ('rest_4233', 'NL'),
  ('rest_4238', 'NL'),
  ('rest_4239', 'NL'),
  ('rest_4255', 'NL'),
  ('rest_4263', 'NL'),
  ('rest_4264', 'NL'),
  ('rest_4265', 'NO'),
  ('rest_4225', 'PT')
)
select r.restaurant_code, r.country_code, r.name, r.google_place_id,
       exists (select 1 from public.editorial_selections e
               where e.restaurant_id = r.id and e.removed_on is null) as in_selection
from v join public.restaurants r on r.restaurant_code = v.code and r.country_code = v.cc
order by 1;

-- ============================================================
-- 1. The 23 confirmed Place IDs (one statement, expect UPDATE 23)
-- ============================================================

with v(code, cc, pid) as (values
  ('rest_4237', 'BE', 'ChIJO5gm1vX2w0cRU3howYQQksY'),
  ('rest_4260', 'BE', 'ChIJ6asDKaP3w0cR_I10j68RzpM'),
  ('rest_4261', 'BE', 'ChIJbcK0lsj3w0cRdXTEoVEsS2I'),
  ('rest_4262', 'BE', 'ChIJhfJLdBb3w0cRBj6PHz7VtXY'),
  ('rest_4248', 'ES', 'ChIJf4TOTBzUDA0RYIyHJ3ynmDQ'),
  ('rest_4249', 'ES', 'ChIJIRnw8UXjcg0RbMiT4Yi5eEE'),
  ('rest_4250', 'ES', 'ChIJJb63djj3cg0RU18rJLh37yw'),
  ('rest_4251', 'ES', 'ChIJW3etcR73cg0RhPUlUHnJCPU'),
  ('rest_4252', 'ES', 'ChIJ5dTDQuRJYA0RvQgCjisypR8'),
  ('rest_4253', 'ES', 'ChIJa-MJM1JPYA0Rq6ONXWEKOso'),
  ('rest_4254', 'ES', 'ChIJSdMJq6hJYA0RUnb0oRdUAvc'),
  ('rest_4226', 'FR', 'ChIJaQSENDUczBIRSzcWhI2OwZs'),
  ('rest_4218', 'NL', 'ChIJ9cFXrZQJxkcRGXsvCm7RXrY'),
  ('rest_4219', 'NL', 'ChIJJ-GI7zIJxkcRRZmMA-yM5ko'),
  ('rest_4220', 'NL', 'ChIJ36X2JADhxUcRrpPh9rHZAV8'),
  ('rest_4227', 'NL', 'ChIJ2ekZcTcJxkcR-XCve70AEIA'),
  ('rest_4238', 'NL', 'ChIJoQ9GfAAJxkcR4i1LEGIiXDE'),
  ('rest_4239', 'NL', 'ChIJ6aWA3ssJxkcRr-roXgFOyi8'),
  ('rest_4255', 'NL', 'ChIJB1myJIAJxkcRW0rQWiDiR8U'),
  ('rest_4263', 'NL', 'ChIJwRJqjfGhxkcRcC8OSHd9KYg'),
  ('rest_4264', 'NL', 'ChIJ-xau4hzHxkcRsp06oAcwECs'),
  ('rest_4265', 'NO', 'ChIJU0McUT5vQUYRC_36WzXfQfk'),
  ('rest_4225', 'PT', 'ChIJARTdDX80GQ0RadfUbgQBkzQ')
)
update public.restaurants r
set google_place_id = v.pid
from v
where r.restaurant_code = v.code
  and r.country_code = v.cc
  and r.google_place_id is null;

-- ============================================================
-- 2. Restobar Massalia: approved by the product owner on 2026-11-30
-- ============================================================
-- The Google record 'Massalia Restobar' (website restobarmassalia.nl) sits
-- 13 m from the BAG point for Beukenplein 21, but its address text says
-- Beukenplein 17, 1092 BA; the venue, MICHELIN and BAG say 21, 1092 BB.
-- Held back in the 2026-11-29 batch for that reason. Expect UPDATE 1.
--
update public.restaurants
set google_place_id = 'ChIJl2knMgAJxkcRLbKvpEZt-VM'
where restaurant_code = 'rest_4233' and country_code = 'NL'
  and google_place_id is null;
