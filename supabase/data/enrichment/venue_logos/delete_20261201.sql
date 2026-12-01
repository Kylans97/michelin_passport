-- The three venue logos removed (product owner, 2026-12-01: "die eigen
-- logo's voor restaurants voor hottest place wil ik toch niet gebruiken
-- ivm rechten die ik niet heb", then, asked whether to delete the rows:
-- "Delete them").
--
-- Undoes load_20261130.sql and load_20261130b.sql: the rows for Tacite
-- (rest_1840), Petit Péché (rest_1841) and Bar Berta (rest_4258), the only
-- three in the table (read on production 2026-12-01 before this ran).
-- From the next build the app no longer reads logo_url at all; builds
-- that do (1.13.0 (57)) get null and show their placeholder, which they
-- already handle. The table itself and hottest_places_current's logo_url
-- column stay: a shipped build selects that column, so dropping it is a
-- three-step change for later, not part of this.
--
-- The image files in catalogue-media under logos/restaurant/ are not
-- touched by this file (storage objects are removed through the Storage
-- API, not SQL). They were removed separately the same day (product
-- owner: "Remove the files"): all four objects, with `supabase storage rm`.
--
-- APPLIED 2026-12-01: three rows deleted; the table is empty afterwards.
--
-- Deletes by venue id, never by name, and stops unless exactly those
-- three rows go.

begin;

do $del$
declare
  n int;
begin
  delete from public.venue_logo_starting_values
  where venue_type = 'restaurant'
    and venue_id in (
      'd516ceda-bb19-45a8-a64b-53ee218b6aaa'::uuid,  -- rest_1840 Tacite
      'ce114784-5999-4cdc-8534-0eafb07d01d8'::uuid,  -- rest_1841 Petit Péché
      '9d406b3e-5429-4be6-ba9b-5b804c6676fa'::uuid); -- rest_4258 Bar Berta
  get diagnostics n = row_count;
  if n <> 3 then
    raise exception 'expected to delete 3 rows, would delete %', n;
  end if;
end $del$;

commit;
