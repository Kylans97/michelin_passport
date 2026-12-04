-- Opening dates for Selection restaurants (2026-12-04)
--
-- From staging/opened_*.csv. None of these venues states its own opening date, so
-- all come from press naming the opening. Held back as unclear: Album (a date
-- announced before it opened), Karak (a move to new premises) and Tewatashi Sushi
-- (a pre-opening press release).
-- Blossem: 2023-03-23 (day), ""dat restaurant opent donderdag 23 maart de deuren"", https://www.bredavandaag.nl/algemeen/algemeen/385214/restaurant-blossem-opent-de-deuren-in-het-ketelhuis-van-de-ou
-- Jus & Pepper: 2024-03-01 (month), ""in maart opende het nieuwe restaurant Jus & Pepper er de deuren"", https://www.duic.nl/algemeen/algemeen/55286/utrecht-volgens-tjade-en-patty-van-jus-pepper-op-de-lange-nieuwstraat-in-utrecht
-- Familjen: 2025-03-14 (day), ""O espaço foi inaugurado a 14 de março."", https://www.nit.pt/comida/restaurantes/o-novo-restaurante-de-uma-familia-norueguesa-que-serve-peixe-fresco-e-pratos-simples
--
-- Apply only after review, from the repo root:
--   supabase db query --linked --yes --file supabase/data/enrichment/concierge/prepared_opening_dates_selection_20261204.sql
-- One transaction; every guard raises, which rolls the whole file back.

begin;

create temp table _o (restaurant_code text, country_code text, opened_on date, opened_on_precision text, source_url text) on commit drop;

insert into _o values
  ('rest_4263', 'NL', '2023-03-23', 'day', 'https://www.bredavandaag.nl/algemeen/algemeen/385214/restaurant-blossem-opent-de-deuren-in-het-ketelhuis-van-de-ou'),
  ('rest_4408', 'NL', '2024-03-01', 'month', 'https://www.duic.nl/algemeen/algemeen/55286/utrecht-volgens-tjade-en-patty-van-jus-pepper-op-de-lange-nieuwstraat-in-utrecht'),
  ('rest_4241', 'PT', '2025-03-14', 'day', 'https://www.nit.pt/comida/restaurantes/o-novo-restaurante-de-uma-familia-norueguesa-que-serve-peixe-fresco-e-pratos-simples');

do $$
declare n int;
begin
  if (select count(*) from _o) <> 3 then raise exception 'expected 3 rows'; end if;
  select count(distinct t.restaurant_code) into n from _o t
    left join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code
   where r.id is null;
  if n <> 0 then raise exception '% codes do not resolve to a restaurant in their country', n; end if;
  if exists (select 1 from _o t join public.restaurants r on r.restaurant_code = t.restaurant_code
              where r.opened_on is not null)
  then raise exception 'one of these restaurants already has an opening date: this file has run before'; end if;
end $$;

update public.restaurants r set opened_on = t.opened_on, opened_on_precision = t.opened_on_precision,
       opened_on_source_url = t.source_url, opened_on_verified_on = date '2026-12-04', updated_at = now()
  from _o t where r.restaurant_code = t.restaurant_code and r.country_code = t.country_code;

commit;
