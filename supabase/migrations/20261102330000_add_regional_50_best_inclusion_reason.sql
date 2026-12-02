-- Written 2026-12-02 (branch claude/events-calm).
--
-- Widen restaurants.inclusion_reason to permit 'regional_50_best'.
--
-- Decided by the product owner on 2026-12-02 ("Yes, new reason"): a
-- restaurant ranked on Asia's, North America's or Latin America's 50 Best
-- Restaurants may enter the catalogue on that ranking. Until now a regional
-- ranking did not make a restaurant eligible (20261101410000 said so), so
-- 135 ranked restaurants were listed but never added.
--
-- inclusion_reason stays creation provenance only: it says why a row was
-- created and is never read to decide current recognition. The ranking
-- itself lives in guide_awards. No existing row is rewritten; every value
-- valid before stays valid. No function, so no revoke is needed.
--
-- Also the reference rows those restaurants need, as
-- 20261101390000_add_w50b_2026_cities.sql did for its list: six countries
-- production does not have (read 2026-12-02: PY, VE, BO, CR, GT, PH) and
-- the cities below. ON CONFLICT DO NOTHING keeps both idempotent. The
-- zone check aborts if the server lacks a zone.

begin;

do $$
declare
  zone text;
begin
  foreach zone in array array['America/Asuncion', 'America/Caracas',
                              'America/La_Paz', 'America/Costa_Rica',
                              'America/Guatemala', 'Asia/Manila'] loop
    if zone not in (select name from pg_timezone_names) then
      raise exception 'Unknown timezone: %', zone;
    end if;
  end loop;
end;
$$;

insert into public.countries (country_code, name, flag_emoji, timezones)
values
  ('PY', 'Paraguay', '🇵🇾', array['America/Asuncion']),
  ('VE', 'Venezuela', '🇻🇪', array['America/Caracas']),
  ('BO', 'Bolivia', '🇧🇴', array['America/La_Paz']),
  ('CR', 'Costa Rica', '🇨🇷', array['America/Costa_Rica']),
  ('GT', 'Guatemala', '🇬🇹', array['America/Guatemala']),
  ('PH', 'Philippines', '🇵🇭', array['Asia/Manila'])
on conflict (country_code) do nothing;

-- 25 cities, named as the regional 50 Best lists name them (the
-- November import's convention). Production has none of them (read
-- 2026-12-02). region NULL, as the existing rows in these countries.
insert into public.cities (country_code, name, region)
values
  ('AR', 'Mendoza', NULL),
  ('BO', 'La Paz', NULL),
  ('BR', 'Curitiba', NULL),
  ('BR', 'Salvador', NULL),
  ('CO', 'Barranquilla', NULL),
  ('CR', 'San José', NULL),
  ('EC', 'Guayaquil', NULL),
  ('GT', 'Guatemala City', NULL),
  ('ID', 'Jakarta', NULL),
  ('ID', 'Ubud', NULL),
  ('IN', 'Bengaluru', NULL),
  ('IN', 'New Delhi', NULL),
  ('JP', 'Kanazawa', NULL),
  ('JP', 'Nanto', NULL),
  ('JP', 'Nishikawa', NULL),
  ('JP', 'Wakayama', NULL),
  ('LK', 'Colombo', NULL),
  ('MY', 'Kuala Lumpur', NULL),
  ('MY', 'Penang', NULL),
  ('PH', 'Makati City', NULL),
  ('PH', 'Manila', NULL),
  ('UY', 'Montevideo', NULL),
  ('UY', 'Punta del Este', NULL),
  ('VE', 'Caracas', NULL),
  ('VN', 'Ho Chi Minh City', NULL)
on conflict (country_code, name, coalesce(region, '')) do nothing;

alter table public.restaurants
  drop constraint inclusion_reason_valid;

alter table public.restaurants
  add constraint inclusion_reason_valid
    check (inclusion_reason in ('michelin_star', 'worlds_50_best',
                                 'hall_of_fame', 'bib_gourmand',
                                 'gault_millau', 'editorial_selection',
                                 'regional_50_best'));

comment on column public.restaurants.inclusion_reason is
  'Creation provenance only: the primary reason this row was originally '
  'created (michelin_star / worlds_50_best / hall_of_fame / bib_gourmand / '
  'gault_millau / editorial_selection / regional_50_best). A single '
  'historical fact, written once at insert and never rewritten as '
  'recognition changes. MUST NOT be read to derive current guide '
  'recognition of any kind -- current recognition lives in award_history, '
  'worlds_50_best, gault_millau_awards, guide_awards and '
  'editorial_selections. See '
  'docs/Architecture/Michelin_Database/GAULT_MILLAU_CATALOGUE_ARCHITECTURE_REVIEW.md.';
commit;
