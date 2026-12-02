-- APPLIED to production 2026-12-02 after migration 20261102350000, with the
-- product owner's approval ("Yes, apply"); read back: 30 dates, 6 Fresh finds.
-- Written 2026-12-02.
--
-- Opening dates for 30 Mantelier Selection restaurants: every date the
-- research of 2026-12-02 confirmed from an acceptable source (own site or
-- announcement, chef or group, or press that states the date), plus four
-- the product owner confirmed the same day ("Elan is inderdaad net open ...
-- Sushi oodo is ook net open, Tacite inderdaad sinds april en Dame aan de
-- kade klopt denk ik ook ja in januari"), at month precision. Unclear dates
-- nobody confirmed stay blank. Rows and their basis:
-- opened_on_import_20261202.csv; the research: selection_opening_dates_20261202.csv.
--
-- Fresh find today (opened since 2025-12-02, day or month): Dame aan de Kade, Tacite, Sushi Oodo, Élan, Enoteca Capri, Parea.
--
--   supabase db query --linked --file prepared_opened_on_20261202.sql

begin;

create temp table _o (code text, opened_on date, precision text, source_url text) on commit drop;
insert into _o values
  ('rest_1840', date '2026-04-01', 'month', 'https://www.amsterdamnow.com/en/restaurants/tacite-refined-gastronomy-with-a-soul-in-old-south'),
  ('rest_1841', date '2023-12-19', 'day', 'https://www.missethoreca.nl/397005/partners-cafe-beurre-starten-restaurant-petit-peche-in-amsterdam'),
  ('rest_4209', date '2023-01-01', 'year', 'https://mastersexpo.com/en/een-nieuwe-culinaire-troef'),
  ('rest_4210', date '2026-01-01', 'month', 'https://www.bartsboekje.com/en/dame-aan-de-kade-amsterdam-2/'),
  ('rest_4211', date '2025-10-11', 'day', 'https://www.horecatrends.com/en/?p=90781'),
  ('rest_4216', date '2023-06-01', 'month', 'https://www.restaurantecandeal.com/'),
  ('rest_4217', date '2019-04-01', 'day', 'https://www.onglet.nl/ons-verhaal'),
  ('rest_4221', date '2018-05-02', 'day', 'https://www.bartsboekje.com/cafe-remouillage-amsterdam/'),
  ('rest_4223', date '1978-01-01', 'year', 'https://www.restaurant-umeno.com/our-heritage'),
  ('rest_4224', date '2018-02-01', 'month', 'https://favorflav.com/en/new/just-opened-heroine-restaurant-bar/'),
  ('rest_4225', date '2018-01-01', 'year', 'https://www.timeout.pt/lisboa/pt/noticias/o-oficio-mudou-agora-e-um-tasco-atipico-com-novo-chef-carta-e-decoracao-062121'),
  ('rest_4226', date '2012-01-01', 'year', 'https://www.chezhugo.fr/'),
  ('rest_4227', date '2026-09-01', 'month', 'https://www.yourlittleblackbook.me/en/nieuwe-restaurants-in-amsterdam/'),
  ('rest_4228', date '2026-11-18', 'day', 'https://www.debuik.nl/amsterdam/nieuws/horecanieuws-en-restaurantopeningen-amsterdam-net-geopende-restaurants-amsterdam'),
  ('rest_4230', date '1985-01-01', 'year', 'https://restauranttoscanini.nl/'),
  ('rest_4231', date '2015-09-01', 'day', 'https://www.missethoreca.nl/230381/restaurant-kaagman-kortekaas-schiet-uit-de-startblokken'),
  ('rest_4233', date '2024-08-14', 'day', 'https://www.horecatrends.com/en/?p=87659'),
  ('rest_4234', date '2026-11-01', 'month', 'https://www.debuik.nl/amsterdam/nieuws/elan'),
  ('rest_4236', date '2026-11-11', 'day', 'https://www.debuik.nl/amsterdam/nieuws/horecanieuws-en-restaurantopeningen-amsterdam-net-geopende-restaurants-amsterdam'),
  ('rest_4237', date '2004-01-01', 'year', 'https://www.invincible.be/'),
  ('rest_4238', date '2025-05-01', 'month', 'https://www.boonendekoot.nl/boonendekoot'),
  ('rest_4239', date '2015-01-01', 'year', 'https://www.wolfatelier.nl/restaurant/'),
  ('rest_4245', date '2016-01-01', 'year', 'https://guiadelocio.es/madrid/plan/fismuler/'),
  ('rest_4246', date '2013-01-01', 'year', 'https://www.esmadrid.com/node/69233'),
  ('rest_4247', date '2023-11-01', 'month', 'https://elespanol.com/madrid/ocio/20241128/secreto-restaurante-barrio-madrid-ganar-estrella-verde-michelin-solo-ano-no-buscabamos/904409864_0.html'),
  ('rest_4251', date '2020-08-19', 'day', 'https://www.rdynamit.com/'),
  ('rest_4252', date '2024-06-12', 'day', 'https://www.hakuvalencia.es'),
  ('rest_4288', date '2017-08-01', 'month', 'https://www.bartsboekje.com/?p=30631'),
  ('rest_4289', date '2023-11-01', 'month', 'https://www.r21.amsterdam/about-r21/'),
  ('rest_4290', date '1999-01-01', 'year', 'https://www.bartsboekje.com/vis-aan-de-schelde-amsterdam-15-jaar-kreeft-bubbels-feest');

do $$ begin
  if to_regclass('public.restaurants_new_openings') is null then
    raise exception 'migration 20261102350000 is not applied'; end if;
  if (select count(*) from _o o join public.restaurants r on r.restaurant_code = o.code) <> 30 then
    raise exception 'a code does not resolve'; end if;
  if exists (select 1 from _o o join public.restaurants r on r.restaurant_code = o.code where r.opened_on is not null) then
    raise exception 'an opening date is already set -- this file has run before'; end if;
end $$;

update public.restaurants r
   set opened_on = o.opened_on, opened_on_precision = o.precision,
       opened_on_source_url = o.source_url, opened_on_verified_on = date '2026-12-02'
  from _o o where r.restaurant_code = o.code;

do $$ begin
  if (select count(*) from public.restaurants where opened_on is not null) < 30 then
    raise exception 'post-check failed'; end if;
  if (select count(*) from public.restaurants_new_openings) < 6 then
    raise exception 'expected at least 6 Fresh finds'; end if;
end $$;

commit;
