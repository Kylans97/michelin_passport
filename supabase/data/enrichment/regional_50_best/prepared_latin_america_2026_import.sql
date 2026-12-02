-- APPLIED to production 2026-12-02 with the product owner's approval.
-- Written 2026-12-02 (branch claude/events-calm).
--
-- Latin America's 50 Best Restaurants 2026, read from the publisher's own
-- site on 2026-12-02 (both list pages declare <meta name="list-year"
-- content="2026">), into the shared guide tables:
--   * 28 guide_awards rows for edition 2026, one per ranked restaurant in
--     the catalogue (20 of 1-50, 8 of 51-100). The 2025 rows stay as
--     history; guide_awards_current reads the latest edition per guide.
--   * 1 new guide_venue_links row (La Once Mil); the other 27 restaurants
--     were already linked in 2025.
--   * a guide_coverage row for 2026, and the 2025 note corrected: it still
--     said "The 2026 list follows on 1 December 2026".
-- D.O.M. (rank 76) is held back, QA-607. 71 entries are not in the
-- catalogue and are not added here.
--
-- announced_on stays NULL: the list pages give no date and none was
-- verified elsewhere.
--
-- Apply explicitly after review, never by a db push:
--   supabase db query --linked --file prepared_latin_america_2026_import.sql
-- One transaction; every check raises, which rolls the whole file back.
-- Keys: restaurant_code + country_code, never name. Per-entry source and
-- match basis: latin_america_2026_matches.csv.

begin;

do $$ begin
  if not exists (select 1 from public.guides where guide_code = 'latin_america_50_best') then
    raise exception 'guide latin_america_50_best is missing';
  end if;
  if exists (select 1 from public.guide_awards where guide_code = 'latin_america_50_best' and edition_year = 2026) then
    raise exception 'Latin America 2026 already present -- this file has run before';
  end if;
end $$;

create temp table la_2026_stage (
  rank smallint, list_name text, restaurant_code text, country_code char(2),
  profile_url text, list_page_url text, evidence text
) on commit drop;

insert into la_2026_stage values
    (1, 'top_50', 'rest_0135', 'PE', 'https://www.the50.com/restaurants/best-in-latin-america/the-list/Kjolle.html', 'https://www.the50.com/restaurants/best-in-latin-america/list/1-50', 'the50.com venue page: website, phone agree with the catalogue row'),
    (2, 'top_50', 'rest_1370', 'CO', 'https://www.the50.com/restaurants/best-in-latin-america/the-list/El-Chato.html', 'https://www.the50.com/restaurants/best-in-latin-america/list/1-50', 'the50.com venue page: website agree with the catalogue row'),
    (3, 'top_50', 'rest_1379', 'BR', 'https://www.the50.com/restaurants/best-in-latin-america/the-list/tuju.html', 'https://www.the50.com/restaurants/best-in-latin-america/list/1-50', 'the50.com venue page: website, phone agree with the catalogue row'),
    (4, 'top_50', 'rest_0139', 'PE', 'https://www.the50.com/restaurants/best-in-latin-america/the-list/Mérito.html', 'https://www.the50.com/restaurants/best-in-latin-america/list/1-50', 'the50.com venue page: address agree with the catalogue row. Page says Jr. 28 de Julio 206, Barranco; catalogue Calle 28 de Julio 206, Miraflores. Same street address, as in 2025.'),
    (5, 'top_50', 'rest_1374', 'EC', 'https://www.the50.com/restaurants/best-in-latin-america/the-list/nuema.html', 'https://www.the50.com/restaurants/best-in-latin-america/list/1-50', 'the50.com venue page: website, phone agree with the catalogue row'),
    (7, 'top_50', 'rest_0143', 'CO', 'https://www.the50.com/restaurants/best-in-latin-america/the-list/Celele.html', 'https://www.the50.com/restaurants/best-in-latin-america/list/1-50', 'the50.com venue page: phone agree with the catalogue row. QA-491: page says Calle del Espíritu Santo, Getsemaní; catalogue Calle del Estanco del Tabaco 35-80. The page''s website link is ahitobistro.com, not Celele''s.'),
    (8, 'top_50', 'rest_4201', 'BR', 'https://www.the50.com/restaurants/best-in-latin-america/the-list/nelita.html', 'https://www.the50.com/restaurants/best-in-latin-america/list/1-50', 'the50.com venue page: website, phone agree with the catalogue row'),
    (9, 'top_50', 'rest_0138', 'CL', 'https://www.the50.com/restaurants/best-in-latin-america/the-list/Boragó.html', 'https://www.the50.com/restaurants/best-in-latin-america/list/1-50', 'the50.com venue page: phone agree with the catalogue row. QA-491: catalogue address differs from the publisher''s (see 2025).'),
    (10, 'top_50', 'rest_0132', 'MX', 'https://www.the50.com/restaurants/best-in-latin-america/the-list/Quintonil.html', 'https://www.the50.com/restaurants/best-in-latin-america/list/1-50', 'the50.com venue page: website agree with the catalogue row'),
    (11, 'top_50', 'rest_0136', 'AR', 'https://www.the50.com/restaurants/best-in-latin-america/the-list/Don-Julio.html', 'https://www.the50.com/restaurants/best-in-latin-america/list/1-50', 'the50.com venue page: the row already carries this restaurant''s 2025 regional rank or its World''s 50 Best ranks. QA-491: page says Guatemala 4691 (corner Gurruchaga), catalogue Guatemala 4699, same corner; the row carries Don Julio''s global ranks and its 2025 regional rank.'),
    (13, 'top_50', 'rest_1377', 'MX', 'https://www.the50.com/restaurants/best-in-latin-america/the-list/arca.html', 'https://www.the50.com/restaurants/best-in-latin-america/list/1-50', 'the50.com venue page: website, phone agree with the catalogue row'),
    (14, 'top_50', 'rest_0141', 'PE', 'https://www.the50.com/restaurants/best-in-latin-america/the-list/Mayta.html', 'https://www.the50.com/restaurants/best-in-latin-america/list/1-50', 'the50.com venue page: phone agree with the catalogue row'),
    (15, 'top_50', 'rest_1369', 'MX', 'https://www.the50.com/restaurants/best-in-latin-america/the-list/Alcalde.html', 'https://www.the50.com/restaurants/best-in-latin-america/list/1-50', 'the50.com venue page: website, phone agree with the catalogue row'),
    (16, 'top_50', 'rest_1393', 'BR', 'https://www.the50.com/restaurants/best-in-latin-america/the-list/evvai.html', 'https://www.the50.com/restaurants/best-in-latin-america/list/1-50', 'the50.com venue page: website, phone agree with the catalogue row'),
    (23, 'top_50', 'rest_4207', 'MX', 'https://www.the50.com/restaurants/best-in-latin-america/the-list/fauna.html', 'https://www.the50.com/restaurants/best-in-latin-america/list/1-50', 'the50.com venue page: address agree with the catalogue row. Page says México 3 km #73, Francisco Zarco, Valle de Guadalupe; catalogue México 3 Km. 73. Same address.'),
    (25, 'top_50', 'rest_0140', 'BR', 'https://www.the50.com/restaurants/best-in-latin-america/the-list/Lasai.html', 'https://www.the50.com/restaurants/best-in-latin-america/list/1-50', 'the50.com venue page: website agree with the catalogue row'),
    (35, 'top_50', 'rest_3287', 'MX', 'https://www.the50.com/restaurants/best-in-latin-america/the-list/Máximo.html', 'https://www.the50.com/restaurants/best-in-latin-america/list/1-50', 'the50.com venue page: website, phone agree with the catalogue row'),
    (37, 'top_50', 'rest_0328', 'MX', 'https://www.the50.com/restaurants/best-in-latin-america/the-list/Rosetta.html', 'https://www.the50.com/restaurants/best-in-latin-america/list/1-50', 'the50.com venue page: website, phone agree with the catalogue row'),
    (44, 'top_50', 'rest_1390', 'MX', 'https://www.the50.com/restaurants/best-in-latin-america/the-list/Huniik.html', 'https://www.the50.com/restaurants/best-in-latin-america/list/1-50', 'the50.com venue page: phone agree with the catalogue row'),
    (48, 'top_50', 'rest_1382', 'CO', 'https://www.the50.com/restaurants/best-in-latin-america/the-list/leo.html', 'https://www.the50.com/restaurants/best-in-latin-america/list/1-50', 'the50.com venue page: website, phone agree with the catalogue row'),
    (54, 'extended_51_100', 'rest_1381', 'PE', NULL, 'https://www.the50.com/restaurants/best-in-latin-america/list/51-100', 'the50.com: the row already carries this restaurant''s 2025 regional rank or its World''s 50 Best ranks. Matched in 2025 (listed in Moray) on website, phone and address; catalogue city Cusco, as this list now says. No venue page for 51-100.'),
    (58, 'extended_51_100', 'rest_3290', 'MX', NULL, 'https://www.the50.com/restaurants/best-in-latin-america/list/51-100', 'the50.com: the row already carries this restaurant''s 2025 regional rank or its World''s 50 Best ranks. Matched in 2025 on the discovery page address (Boulevard de la Luz 777). No venue page for 51-100.'),
    (64, 'extended_51_100', 'rest_3281', 'MX', NULL, 'https://www.the50.com/restaurants/best-in-latin-america/list/51-100', 'the50.com: address agree with the catalogue row. Discovery page https://www.the50.com/discovery/Establishments/Mexico/Mexico-City/La-Once-Mil.html: Monte Everest 780, Lomas de Chapultepec; catalogue Monte Everest 780, Lomas de Chapultepec. Same address.'),
    (75, 'extended_51_100', 'rest_1384', 'BR', NULL, 'https://www.the50.com/restaurants/best-in-latin-america/list/51-100', 'the50.com: the row already carries this restaurant''s 2025 regional rank or its World''s 50 Best ranks. Matched in 2025 at rank 38 on website, phone and address. No venue page for 51-100.'),
    (81, 'extended_51_100', 'rest_3273', 'MX', NULL, 'https://www.the50.com/restaurants/best-in-latin-america/list/51-100', 'the50.com: the row already carries this restaurant''s 2025 regional rank or its World''s 50 Best ranks. Matched in 2025 on website itsemilia.rest. QA-491: discovery page says Tonalá 133, Roma Norte; catalogue Ámsterdam 76, Condesa.'),
    (86, 'extended_51_100', 'rest_1386', 'BR', NULL, 'https://www.the50.com/restaurants/best-in-latin-america/list/51-100', 'the50.com: the row already carries this restaurant''s 2025 regional rank or its World''s 50 Best ranks. Matched in 2025 at rank 25 on website, phone and address. No venue page for 51-100.'),
    (87, 'extended_51_100', 'rest_3285', 'MX', NULL, 'https://www.the50.com/restaurants/best-in-latin-america/list/51-100', 'the50.com: the row already carries this restaurant''s 2025 regional rank or its World''s 50 Best ranks. Matched in 2025 on address; listed in Valle de Guadalupe, catalogue city El Porvenir (same valley).'),
    (92, 'extended_51_100', 'rest_0133', 'MX', NULL, 'https://www.the50.com/restaurants/best-in-latin-america/list/51-100', 'the50.com: the row already carries this restaurant''s 2025 regional rank or its World''s 50 Best ranks. Matched in 2025 at rank 51 on website pujol.com.mx; the row carries Pujol''s global ranks. Discovery page says Tennyson 113, catalogue Tennyson 133.');

do $$
declare missing int;
begin
  select count(*) into missing
  from la_2026_stage s
  left join public.restaurants r
    on r.restaurant_code = s.restaurant_code and r.country_code = s.country_code
  where r.id is null;
  if missing > 0 then
    raise exception '% staged rows do not resolve on restaurant_code + country_code', missing;
  end if;
end $$;

insert into public.guide_awards (guide_code, restaurant_id, edition_year, list_name, rank, source_url, announced_on)
select 'latin_america_50_best', r.id, 2026, s.list_name, s.rank, s.list_page_url, NULL
from la_2026_stage s
join public.restaurants r
  on r.restaurant_code = s.restaurant_code and r.country_code = s.country_code;

insert into public.guide_venue_links (guide_code, restaurant_id, profile_url, evidence, verified_at)
select 'latin_america_50_best', r.id, s.profile_url, s.evidence, date '2026-12-02'
from la_2026_stage s
join public.restaurants r
  on r.restaurant_code = s.restaurant_code and r.country_code = s.country_code
where not exists (
  select 1 from public.guide_venue_links l
  where l.guide_code = 'latin_america_50_best' and l.restaurant_id = r.id);

update public.guide_coverage
set note = 'Shown for the 28 restaurants of the 100 that were in our catalogue.'
where guide_code = 'latin_america_50_best' and edition_year = 2025 and country_code is null;

insert into public.guide_coverage (guide_code, country_code, edition_year, coverage, note) values
  ('latin_america_50_best', NULL, 2026, 'partial',
   'Shown for the 28 restaurants of the 100 that are in our catalogue. One more is still being checked.');

do $$
declare a int; l int; c int; o int;
begin
  select count(*) into a from public.guide_awards where guide_code = 'latin_america_50_best' and edition_year = 2026;
  select count(*) into l from public.guide_venue_links where guide_code = 'latin_america_50_best';
  select count(*) into c from public.guide_awards_current where guide_code = 'latin_america_50_best';
  select count(*) into o from public.guide_awards where guide_code = 'latin_america_50_best' and edition_year = 2025;
  if a <> 28 or l <> 29 or c <> 28 or o <> 28 then
    raise exception 'post-check failed: 2026 % links % current % 2025 %', a, l, c, o;
  end if;
end $$;

commit;
