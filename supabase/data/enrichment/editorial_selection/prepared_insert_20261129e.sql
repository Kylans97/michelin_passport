-- Adds sixteen restaurants to the catalogue and to the editorial Selection:
-- Skizzo, Familjen, Da Noi and Bono Lisboa (Lisbon); Gioia, Fismuler, Sala
-- de Despiece and Tramo (Madrid); La Bulla Gastrobar (Estepona), La Perla
-- (Benalmádena), Cávala and Dynamit (Málaga); Haku, Karak and Xanglot
-- (València); Fyr (Amsterdam). Values from candidates_20261129e.csv in this
-- folder. Requested by the product owner on 2026-11-29 (a list of eighteen,
-- then "Kan je ook Fyr uit Amsterdam nog toevoegen?"); for La Perla they chose
-- the one in Benalmádena Pueblo.
--
-- APPLIED 2026-11-29 (step 1), on the product owner's go ("Yes, add all
-- sixteen"), as rest_4240 to rest_4255. QA-584 to QA-586. Written 2026-11-29.
--
-- Not here: Belcanto (rest_0324), Blossom (rest_1622) and Cañabota
-- (rest_1629) are already in the catalogue with MICHELIN stars.
-- New city rows Estepona and Benalmádena (ES, region NULL like every
-- Spanish city). València: restaurants use the 'València' row (8 of them);
-- a second row 'Valencia' holds 3 hotels, a duplicate logged, not fixed here.
-- Karak is inside the One Shot Mercat 09 hotel, which is not in hotels:
-- property_name only, no link (CLAUDE.md hotel scope rule 3).
-- MICHELIN listed without a star: Gioia, Fismuler, Tramo, Cávala, Haku,
-- Karak; their MICHELIN cuisines only, no award. Coordinates: CartoCiudad
-- address points for Madrid, Málaga (Cávala, Dynamit) and València; the
-- venues' own Google pins for Lisbon, La Bulla and La Perla; BAG for Fyr.
-- La Perla's house number and postcode differ between sources (QA).
--
-- Run step 0 and read its output. Step 1 is one statement: the two cities,
-- sixteen restaurants, their Selection entries and cuisines, or nothing.

-- ============================================================
-- 0. Checks: read before running step 1
-- ============================================================

-- Expect Lisbon (PT), Madrid, Malaga, València (ES), Amsterdam (NL).
select id, name, country_code from public.cities where id in (
  'bfa199f5-40cf-444a-a64e-0087a7118e33', '3a985faf-68d0-4d79-b867-4379467d50aa',
  'daa8cce8-5c3b-4250-905d-3b3da44a24a1', 'b3c621d4-d435-46d9-9d8f-a253df68bdce',
  '3736b37d-e6b0-4786-b427-e85f5a47be16');

-- No Estepona or Benalmádena yet. Expect zero rows; step 1 creates them.
select id, name from public.cities where country_code = 'ES' and name in ('Estepona', 'Benalmádena', 'Benalmadena');

-- Nothing with the same Place ID, phone or website domain, or within 150 m.
-- Never matched on name. Read on production 2026-11-29: one row, Toki
-- (rest_1810, Sagasta 28, Madrid), across the street from Fismuler
-- (Sagasta 29), a different venue. Any other row: stop.
select r.restaurant_code, r.name, r.address, r.phone, r.website_url
from public.restaurants r
where r.google_place_id in ('ChIJWWwc2Fw1GQ0RAsBpdyzNAYI', 'ChIJa1TQ3J01GQ0RlZqxLJSltMs', 'ChIJ6-XncZ81GQ0RPwdvm8e2phU', 'ChIJ21s5NpU1GQ0RE_H3kZUiZAo', 'ChIJt3aaDYYoQg0RWaJF5Kwm26g', 'ChIJQzp6qY4oQg0R5MDGsu8uUaU', 'ChIJ5cbqJPQoQg0Rypoygr3HAfc', 'ChIJPUHIX1kpQg0RnJm_U6ykla8')
   or r.phone in ('+351213902315', '+351213900496', '+351213900802', '+351927378881', '+34915215547', '+34918277581', '+34919590603', '+34620099881', '+34952806575', '+34952568166', '+34628021363', '+34744613095', '+34628869525', '+34637291606', '+34960692381', '+31645043108')
   or r.website_url ilike any (array['%bonolisboa.com%', '%danoilisboa.com%', '%esgioia.es%', '%espaciotramo.com%', '%familjen.pt%', '%fismuler.com%', '%hakuvalencia.es%', '%labullagastrobar.com%', '%rdynamit.com%', '%restaurantekarak.com%', '%restaurantelaperla.es%', '%restaurantfyr.nl%', '%saladedespiece.com%', '%skizzolisboa.com%', '%xanglotrestaurant.com%'])
   or exists (
     select 1 from (values
       (st_setsrid(st_makepoint(-9.1569675, 38.7085539), 4326)::geography),
       (st_setsrid(st_makepoint(-9.1564783, 38.7086737), 4326)::geography),
       (st_setsrid(st_makepoint(-9.1561859, 38.7088095), 4326)::geography),
       (st_setsrid(st_makepoint(-9.1417307, 38.7075698), 4326)::geography),
       (st_setsrid(st_makepoint(-3.6984332, 40.4221511), 4326)::geography),
       (st_setsrid(st_makepoint(-3.6974372, 40.4282022), 4326)::geography),
       (st_setsrid(st_makepoint(-3.6975257, 40.4399302), 4326)::geography),
       (st_setsrid(st_makepoint(-3.6753882, 40.4481914), 4326)::geography),
       (st_setsrid(st_makepoint(-5.140579, 36.426982), 4326)::geography),
       (st_setsrid(st_makepoint(-4.5733089, 36.5930124), 4326)::geography),
       (st_setsrid(st_makepoint(-4.4248811, 36.7161554), 4326)::geography),
       (st_setsrid(st_makepoint(-4.4207836, 36.7245559), 4326)::geography),
       (st_setsrid(st_makepoint(-0.36718, 39.467412), 4326)::geography),
       (st_setsrid(st_makepoint(-0.37807, 39.472176), 4326)::geography),
       (st_setsrid(st_makepoint(-0.372024, 39.475887), 4326)::geography),
       (st_setsrid(st_makepoint(4.9265127, 52.3686253), 4326)::geography)
     ) as p(pt) where st_dwithin(r.location, p.pt, 150));

-- Expect 4239, so the sixteen get rest_4240 to rest_4255 in the order below.
select max(substring(restaurant_code from 6)::int) as highest
from public.restaurants where restaurant_code ~ '^rest_[0-9]+$';

-- Expect 170 Contemporary, 213 Fusion, 223 Italian, 308 Creative,
-- 314 Traditional Cuisine, 384 Japanese Contemporary.
select id, name from public.cuisines where id in (170, 213, 223, 308, 314, 384) order by id;

-- ============================================================
-- 1. Insert
-- ============================================================

with estepona as (
  insert into public.cities (country_code, name) values ('ES', 'Estepona')
  returning id
),
benalmadena as (
  insert into public.cities (country_code, name) values ('ES', 'Benalmádena')
  returning id
),
base as (
  select max(substring(restaurant_code from 6)::int) as n
  from public.restaurants where restaurant_code ~ '^rest_[0-9]+$'
),
candidates (ord, name, city_id, country_code, address, lon, lat, phone,
            website_url, google_place_id, property_name) as (
  values
    (1, 'Skizzo', 'bfa199f5-40cf-444a-a64e-0087a7118e33'::uuid, 'PT', 'Rua das Trinas 22, 1200-856 Lisboa',
        -9.1569675, 38.7085539, '+351213902315', 'https://www.skizzolisboa.com/', 'ChIJWWwc2Fw1GQ0RAsBpdyzNAYI', null),
    (2, 'Familjen', 'bfa199f5-40cf-444a-a64e-0087a7118e33'::uuid, 'PT', 'Rua do Machadinho 56, 1200-708 Lisboa',
        -9.1564783, 38.7086737, '+351213900496', 'https://www.familjen.pt/', 'ChIJa1TQ3J01GQ0RlZqxLJSltMs', null),
    (3, 'Da Noi', 'bfa199f5-40cf-444a-a64e-0087a7118e33'::uuid, 'PT', 'Rua do Machadinho 44, 1200-707 Lisboa',
        -9.1561859, 38.7088095, '+351213900802', 'https://www.danoilisboa.com/', 'ChIJ6-XncZ81GQ0RPwdvm8e2phU', null),
    (4, 'Bono Lisboa', 'bfa199f5-40cf-444a-a64e-0087a7118e33'::uuid, 'PT', 'Calçada do Ferragial 9, 1200-182 Lisboa',
        -9.1417307, 38.7075698, '+351927378881', 'https://www.bonolisboa.com/', 'ChIJ21s5NpU1GQ0RE_H3kZUiZAo', null),
    (5, 'Gioia', '3a985faf-68d0-4d79-b867-4379467d50aa'::uuid, 'ES', 'Calle San Bartolomé, 23, 28004 Madrid',
        -3.6984332, 40.4221511, '+34915215547', 'https://www.esgioia.es/', 'ChIJt3aaDYYoQg0RWaJF5Kwm26g', null),
    (6, 'Fismuler', '3a985faf-68d0-4d79-b867-4379467d50aa'::uuid, 'ES', 'Calle de Sagasta, 29, 28004 Madrid',
        -3.6974372, 40.4282022, '+34918277581', 'https://www.fismuler.com/madrid/', 'ChIJQzp6qY4oQg0R5MDGsu8uUaU', null),
    (7, 'Sala de Despiece', '3a985faf-68d0-4d79-b867-4379467d50aa'::uuid, 'ES', 'Calle de Alonso Cano, 28, 28003 Madrid',
        -3.6975257, 40.4399302, '+34919590603', 'https://www.saladedespiece.com/', 'ChIJ5cbqJPQoQg0Rypoygr3HAfc', null),
    (8, 'Tramo', '3a985faf-68d0-4d79-b867-4379467d50aa'::uuid, 'ES', 'Calle de Eugenio Salazar, 56, 28002 Madrid',
        -3.6753882, 40.4481914, '+34620099881', 'https://www.espaciotramo.com/', 'ChIJPUHIX1kpQg0RnJm_U6ykla8', null),
    (9, 'La Bulla Gastrobar', (select id from estepona), 'ES', 'Avenida España, 38, 29680 Estepona',
        -5.140579, 36.426982, '+34952806575', 'https://labullagastrobar.com/', null, null),
    (10, 'La Perla', (select id from benalmadena), 'ES', 'Calle Ibiza, 12, 29639 Benalmádena',
        -4.5733089, 36.5930124, '+34952568166', 'https://www.restaurantelaperla.es/', null, null),
    (11, 'Cávala', 'daa8cce8-5c3b-4250-905d-3b3da44a24a1'::uuid, 'ES', 'Alameda de Colón, 5, 29001 Málaga',
        -4.4248811, 36.7161554, '+34628021363', null, null, null),
    (12, 'Dynamit', 'daa8cce8-5c3b-4250-905d-3b3da44a24a1'::uuid, 'ES', 'Calle Dos Aceras, 1, 29012 Málaga',
        -4.4207836, 36.7245559, '+34744613095', 'https://www.rdynamit.com/', null, null),
    (13, 'Haku', 'b3c621d4-d435-46d9-9d8f-a253df68bdce'::uuid, 'ES', 'Gran Vía Marqués del Turia, 62, 46005 València',
        -0.36718, 39.467412, '+34628869525', 'https://www.hakuvalencia.es', null, null),
    (14, 'Karak', 'b3c621d4-d435-46d9-9d8f-a253df68bdce'::uuid, 'ES', 'Calle Músico Peydró, 9, 46001 València',
        -0.37807, 39.472176, '+34637291606', 'https://restaurantekarak.com/', null, 'One Shot Mercat 09'),
    (15, 'Xanglot', 'b3c621d4-d435-46d9-9d8f-a253df68bdce'::uuid, 'ES', 'Carrer de l''Almirall, 14, 46003 València',
        -0.372024, 39.475887, '+34960692381', 'https://xanglotrestaurant.com/', null, null),
    (16, 'Fyr', '3736b37d-e6b0-4786-b427-e85f5a47be16'::uuid, 'NL', 'Czaar Peterstraat 21, 1018 NW Amsterdam',
        4.9265127, 52.3686253, '+31645043108', 'https://www.restaurantfyr.nl/', null, null)
),
coded as (
  select c.*, 'rest_' || lpad((base.n + c.ord)::text, 4, '0') as code
  from candidates c cross join base
),
inserted as (
  insert into public.restaurants
    (restaurant_code, name, michelin_stars, inclusion_reason, city_id,
     country_code, address, location, google_place_id, website_url, phone,
     property_name, status)
  select c.code, c.name, null, 'editorial_selection', c.city_id, c.country_code,
         c.address, st_setsrid(st_makepoint(c.lon, c.lat), 4326)::geography,
         c.google_place_id, c.website_url, c.phone, c.property_name, 'open'
  from coded c order by c.ord
  returning id, restaurant_code
),
selected as (
  insert into public.editorial_selections (restaurant_id, selected_on)
  select id, date '2026-11-29' from inserted
  returning restaurant_id
),
cuisines (ord, cuisine_id, position, source_url, source_label) as (
  values
    (5, 223, 1, 'https://guide.michelin.com/es/es/comunidad-de-madrid/madrid/restaurante/gioia', 'Italiana'),
    (6, 314, 1, 'https://guide.michelin.com/es/es/comunidad-de-madrid/madrid/restaurante/fismuler', 'Tradicional, Actual'),
    (6, 170, 2, 'https://guide.michelin.com/es/es/comunidad-de-madrid/madrid/restaurante/fismuler', 'Tradicional, Actual'),
    (8, 170, 1, 'https://guide.michelin.com/es/es/comunidad-de-madrid/madrid/restaurante/tramo', 'Actual'),
    (11, 308, 1, 'https://guide.michelin.com/gb/en/andalucia/malaga/restaurant/cavala', 'Creative'),
    (13, 384, 1, 'https://guide.michelin.com/es/es/comunidad-valenciana/valencia/restaurante/haku', 'Japonesa contemporánea'),
    (14, 213, 1, 'https://guide.michelin.com/es/es/comunidad-valenciana/valencia/restaurante/karak', 'Fusión')
)
insert into public.restaurant_cuisines
  (restaurant_id, cuisine_id, position, source, source_url, source_label, verified_on)
select i.id, cu.cuisine_id, cu.position, 'michelin', cu.source_url, cu.source_label, date '2026-11-29'
from cuisines cu
join coded c on c.ord = cu.ord
join inserted i on i.restaurant_code = c.code
returning restaurant_id, cuisine_id, position;

-- ============================================================
-- 2. Verify
-- ============================================================

select r.restaurant_code, r.name, c.name as city, r.address, r.phone, r.property_name, es.selected_on,
       (select string_agg(rc.cuisine_id::text, ',' order by rc.position)
          from public.restaurant_cuisines rc where rc.restaurant_id = r.id) as cuisines
from public.restaurants r
join public.cities c on c.id = r.city_id
join public.editorial_selections es on es.restaurant_id = r.id
where es.removed_on is null and r.restaurant_code between 'rest_4240' and 'rest_4255'
order by r.restaurant_code;
