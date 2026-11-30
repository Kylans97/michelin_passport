-- Catalogue corrections found while writing the BE and LU bios
-- (QA-590 to QA-592). Written 2026-11-30.
--
-- Applied to production 2026-11-30 (product owner: "Yes, apply them"),
-- one transaction. The CLI printed an empty result and did not return;
-- it was not rerun. Production was queried instead: all five rows carry
-- the new values and one updated_at.
--
-- Each update is guarded by the value stored on 2026-11-30 and resolves on
-- restaurant_code AND country_code, never on name. The transaction stops
-- without writing unless every update touches exactly one row.
--
-- QA-590 't Fornuis (rest_0802): moved across the street. MICHELIN's page
--   (read 2026-11-30): "Leeuwenstraat 1, Antwerpen, 2000" and "Johan Segers
--   has moved 't Fornuis across the street". The site the catalogue links
--   (fornuisantwerpen.be, redirecting to fornuis.be) gives "Leeuwenstraat 1
--   / 2000 Antwerpen" and the phone stored for this row, +32 3 233 62 70.
--   Pin: the Flemish address register (Adressenregister, object 336108,
--   "Leeuwenstraat 1, 2000 Antwerpen", in use), Lambert 72 152149.23
--   212102.33, transformed to WGS84 with PostGIS: 51.2188647, 4.3995189.
--   The stored pin is 8 m from Reyndersstraat 24 (object 1775861) and
--   18 m from the new point. First logged as part of QA-214 (2026-10-28).
--   The Google Place ID is left as it is: not checked against Google.
-- QA-591 ¡Toma! (rest_0874): house number 70bis. The venue's site gives
--   "Boulevard de la Sauvenière 70bis" and MICHELIN "boulevard de la
--   Sauvenière 70 bis"; stored was 70. Same building; pin unchanged.
-- QA-592 Website URLs (all checked with curl 2026-11-30, HTTP 200):
--   Tinèlle (rest_0813) https://tinelle.be/ is a near-empty page for
--   "Barbib – Tinelle – Catering"; the restaurant's own page with the
--   catalogue address is https://tinelle.be/home/.
--   Fields by René Mathieu (rest_0293) https://fields.lu/ redirects to
--   https://www.airfield.lu/fields-restaurant/, the hotel's restaurant page.
--   Fani (rest_0288) https://ristorantefani.lu/Fani.lu redirects to
--   https://fani.lu/.

begin;

do $fix$
declare n int;
begin
  update public.restaurants
     set address = 'Leeuwenstraat 1, 2000 Antwerpen, Belgium',
         location = st_setsrid(st_makepoint(4.3995189, 51.2188647), 4326)::geography,
         updated_at = now()
   where restaurant_code = 'rest_0802' and country_code = 'BE'
     and address = 'Reyndersstraat 24, 2000 Antwerpen, Belgium';
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'rest_0802: % rows', n; end if;

  update public.restaurants
     set address = 'Boulevard de la Sauvenière 70bis, 4000 Liège, Belgium', updated_at = now()
   where restaurant_code = 'rest_0874' and country_code = 'BE'
     and address = 'Boulevard de la Sauvenière 70, 4000 Liège, Belgium';
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'rest_0874: % rows', n; end if;

  update public.restaurants set website_url = 'https://tinelle.be/home/', updated_at = now()
   where restaurant_code = 'rest_0813' and country_code = 'BE' and website_url = 'https://tinelle.be/';
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'rest_0813: % rows', n; end if;

  update public.restaurants set website_url = 'https://www.airfield.lu/fields-restaurant/', updated_at = now()
   where restaurant_code = 'rest_0293' and country_code = 'LU' and website_url = 'https://fields.lu/';
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'rest_0293: % rows', n; end if;

  update public.restaurants set website_url = 'https://fani.lu/', updated_at = now()
   where restaurant_code = 'rest_0288' and country_code = 'LU' and website_url = 'https://ristorantefani.lu/Fani.lu';
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'rest_0288: % rows', n; end if;
end $fix$;

commit;
