-- Instagram starting values for 57 restaurants (product owner,
-- 2026-12-02). Built by build_instagram_import_20261202.py from
-- venue_instagram_20261202.csv; every handle was read from the venue's own
-- website. Needs migration 20261102380000_add_instagram_starting_values.sql.
--
--   supabase db query --linked --file supabase/data/enrichment/instagram/prepared_instagram_starting_values_20261202.sql
-- One transaction; every guard raises, which rolls the whole file back.

begin;

create temp table _i (code text, handle text, source_url text, read_on date) on commit drop;
insert into _i values
  ('rest_4208', 'montblanc_amsterdam', 'https://www.restaurantmontblanc.nl/', '2026-11-22'),
  ('rest_4209', 'troef.amsterdam', 'https://troefamsterdam.nl/', '2026-11-22'),
  ('rest_4210', 'dameaandekade', 'https://dameaandekade.nl/', '2026-11-22'),
  ('rest_4211', 'camarat.amsterdam', 'https://www.camarat.nl/', '2026-11-22'),
  ('rest_4216', 'restaurantecandeal', 'https://www.restaurantecandeal.com/', '2026-11-25'),
  ('rest_4218', 'johndory_restaurant', 'https://johndory.nl/', '2026-11-29'),
  ('rest_4219', 'oockeramsterdam', 'https://www.oockeramsterdam.nl/', '2026-11-29'),
  ('rest_4220', 'wilsbakerycafe', 'https://www.wilsbakerycafe.nl/', '2026-11-29'),
  ('rest_4222', 'hatsune.nl', 'https://hatsune-ams.nl/', '2026-11-29'),
  ('rest_4223', 'restaurant_umeno', 'https://www.restaurant-umeno.com/', '2026-11-29'),
  ('rest_4224', 'restaurant_heroine', 'https://restaurantheroine.nl/', '2026-11-29'),
  ('rest_4225', 'oficiolisboa', 'https://www.paradigma.pt/venues/oficio-lisboa', '2026-11-29'),
  ('rest_4226', 'chezhugo83', 'https://www.chezhugo.fr', '2026-11-29'),
  ('rest_4227', 'sushioodo', 'https://sushioodo.com/', '2026-11-29'),
  ('rest_4228', 'parea.amsterdam', 'https://www.parea.amsterdam/', '2026-11-29'),
  ('rest_4229', 'kai.teppanyaki', 'https://kaiamsterdam.nl/', '2026-11-29'),
  ('rest_4230', 'toscaninirestaurant', 'https://restauranttoscanini.nl/', '2026-11-29'),
  ('rest_4231', 'kaagmanenkortekaas', 'https://kaagmanenkortekaas.nl/', '2026-11-29'),
  ('rest_4232', 'cafe_deklepel', 'https://cafedeklepel.nl/', '2026-11-29'),
  ('rest_4233', 'massalia.restobar', 'https://www.restobarmassalia.nl/', '2026-11-29'),
  ('rest_4235', 'roux.amsterdam', 'https://www.restaurantroux.nl/', '2026-11-29'),
  ('rest_4236', 'capri_enoteca', 'https://enotecacapri.nl/', '2026-11-29'),
  ('rest_4237', 'restaurantinvincible', 'https://www.invincible.be/', '2026-11-29'),
  ('rest_4238', 'boonendekoot', 'https://www.boonendekoot.nl/', '2026-11-29'),
  ('rest_4239', 'wolfatelier', 'https://www.wolfatelier.nl/', '2026-11-29'),
  ('rest_4240', 'skizzolisboa', 'https://www.skizzolisboa.com/', '2026-11-29'),
  ('rest_4241', 'familjen_lisbon', 'https://www.familjen.pt/', '2026-11-29'),
  ('rest_4242', 'danoi.lisboa', 'https://www.danoilisboa.com/', '2026-11-29'),
  ('rest_4243', 'bono_lisboa', 'https://www.bonolisboa.com/', '2026-11-29'),
  ('rest_4244', 'gioiaresto', 'https://www.esgioia.es/', '2026-11-29'),
  ('rest_4245', 'fismuler.madrid', 'https://www.fismuler.com/madrid/', '2026-11-29'),
  ('rest_4246', 'saladedespiece', 'https://www.saladedespiece.com/', '2026-11-29'),
  ('rest_4247', 'espaciotramo', 'https://www.espaciotramo.com/', '2026-11-29'),
  ('rest_4248', 'labulla_gastrobar', 'https://labullagastrobar.com/', '2026-11-29'),
  ('rest_4249', 'restaurante_la_perla', 'https://www.restaurantelaperla.es/', '2026-11-29'),
  ('rest_4251', 'rdynamit', 'https://www.rdynamit.com/', '2026-11-29'),
  ('rest_4252', 'haku_valencia', 'https://www.hakuvalencia.es', '2026-11-29'),
  ('rest_4253', 'restaurante.karak', 'https://restaurantekarak.com/', '2026-11-29'),
  ('rest_4254', 'xanglot', 'https://xanglotrestaurant.com/', '2026-11-29'),
  ('rest_4255', 'fyr_restaurant', 'https://www.restaurantfyr.nl/', '2026-11-29'),
  ('rest_4256', 'sushimisaki_nl', 'https://sushi-misaki.com/', '2026-11-29'),
  ('rest_4257', 'tewatashi.ams', 'https://tewatashi.nl/', '2026-11-29'),
  ('rest_4259', 'louisepetitrestaurant', 'https://www.louisepetitrestaurant.com/', '2026-11-29'),
  ('rest_4260', 'albumantwerpen', 'https://albumantwerpen.be/', '2026-12-02'),
  ('rest_4261', 'barbordell', 'https://barbordell.be/', '2026-11-30'),
  ('rest_4262', 'veranda_antwerp', 'https://www.restaurantveranda.be/', '2026-11-30'),
  ('rest_4263', 'blossem.breda', 'https://restaurantblossem.nl/', '2026-11-30'),
  ('rest_4264', 'restaurantpikaar', 'https://www.restaurantpikaar.nl/', '2026-11-30'),
  ('rest_4265', 'rozegastro', 'https://rozegastro.no/', '2026-11-30'),
  ('rest_4286', 'bottleshop.ams', 'https://bottleshopams.nl/', '2026-11-30'),
  ('rest_4287', 'kidamsterdam', 'https://kidamsterdam.com/', '2026-11-30'),
  ('rest_4288', 'cafebinnenvisser', 'https://binnenvisser.nl/', '2026-11-30'),
  ('rest_4289', 'r21_amsterdam', 'https://www.r21.amsterdam/', '2026-12-01'),
  ('rest_4290', 'visaandeschelde', 'https://visaandeschelde.nl/', '2026-12-01'),
  ('rest_4291', 'toet.amsterdam', 'https://www.toetamsterdam.nl/', '2026-12-01'),
  ('rest_4408', 'restaurant_jusenpepper', 'https://www.jusenpepper.nl/', '2026-12-02'),
  ('rest_4409', 'bar.bet.utrecht', 'https://bar-bet.nl/', '2026-12-02');

do $$ begin
  if (select count(*) from _i) <> 57 then raise exception 'expected 57 rows'; end if;
  if (select count(distinct code) from _i) <> 57 then raise exception 'a code appears twice'; end if;
  if exists (select 1 from _i i left join public.restaurants r on r.restaurant_code = i.code where r.id is null)
  then raise exception 'a code does not resolve'; end if;
  if exists (select 1 from _i i join public.restaurants r on r.restaurant_code = i.code
               join public.venue_instagram_starting_values s on s.venue_type = 'restaurant' and s.venue_id = r.id)
  then raise exception 'a restaurant already has a starting value -- this file has run before'; end if;
end $$;

insert into public.venue_instagram_starting_values (venue_type, venue_id, handle, source_url, read_on)
select 'restaurant', r.id, i.handle, i.source_url, i.read_on
  from _i i join public.restaurants r on r.restaurant_code = i.code;

commit;
