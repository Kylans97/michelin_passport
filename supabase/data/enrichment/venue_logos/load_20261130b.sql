-- Logos for Petit Péché and Bar Berta (product owner, 2026-11-30: "kan je
-- ook de logo's van Petit Peche en Bar Berta pakken? Die wil ik straks ook
-- toe gaan voegen aan de hottest places"), and a tighter crop of Tacite's.
-- Shown only once they are hottest places, and only while they have no
-- approved photo of their own (20261102180000).
--
-- Each file is squared on white for the card's square tile, with the empty
-- margin trimmed; nothing is redrawn.
--   Petit Péché (rest_1841): its word logo, "Doorzichtig Logo.png" on its
--     own site https://www.petitpecheamsterdam.nl/ (Wix), original file
--     https://static.wixstatic.com/media/2d7d26_428d68cbc0614a94a0ba431295813ee2~mv2.png.
--     The site has no square mark. File: petit_peche_rest_1841.png.
--   Bar Berta (rest_4258): its logo (dog with a glass, and the name) from
--     https://barberta.nl/bar-berta/, original file
--     https://barberta.nl/wp-content/uploads/2022/09/bar-berta-logo_black.png.
--     File: bar_berta_rest_4258.png.
--   Tacite (rest_1840): the same monogram as load_20261130.sql, cropped
--     closer so it reads at card size. A new object (…-v2.png) rather than
--     overwriting the live one; file tacite_rest_1840_v2.png.
-- All read 2026-11-30. Uploaded to catalogue-media under logos/restaurant/
-- before this runs.
--
-- APPLIED 2026-11-30 on the product owner's go ("Yes, upload them"):
-- the three objects uploaded first (each answers 200 as image/png), then
-- this file; Tacite's hottest place reads the -v2 file. Resolves on restaurant_code, country
-- code and id together, never on name; stops unless all three resolve.

begin;

do $chk$ begin
  if (select count(*) from public.restaurants
      where (restaurant_code, country_code, id) in (
        ('rest_1840', 'NL', 'd516ceda-bb19-45a8-a64b-53ee218b6aaa'::uuid),
        ('rest_1841', 'NL', 'ce114784-5999-4cdc-8534-0eafb07d01d8'::uuid),
        ('rest_4258', 'NL', '9d406b3e-5429-4be6-ba9b-5b804c6676fa'::uuid))) <> 3
  then raise exception 'not all three restaurants resolve'; end if;
end $chk$;

insert into public.venue_logo_starting_values (venue_type, venue_id, image_url, source_url, read_on)
values
  ('restaurant', 'ce114784-5999-4cdc-8534-0eafb07d01d8',
   'https://wcmxugunvwsrulcpeyrc.supabase.co/storage/v1/object/public/catalogue-media/logos/restaurant/ce114784-5999-4cdc-8534-0eafb07d01d8.png',
   'https://static.wixstatic.com/media/2d7d26_428d68cbc0614a94a0ba431295813ee2~mv2.png',
   date '2026-11-30'),
  ('restaurant', '9d406b3e-5429-4be6-ba9b-5b804c6676fa',
   'https://wcmxugunvwsrulcpeyrc.supabase.co/storage/v1/object/public/catalogue-media/logos/restaurant/9d406b3e-5429-4be6-ba9b-5b804c6676fa.png',
   'https://barberta.nl/wp-content/uploads/2022/09/bar-berta-logo_black.png',
   date '2026-11-30');

update public.venue_logo_starting_values
set image_url = 'https://wcmxugunvwsrulcpeyrc.supabase.co/storage/v1/object/public/catalogue-media/logos/restaurant/d516ceda-bb19-45a8-a64b-53ee218b6aaa-v2.png'
where venue_type = 'restaurant' and venue_id = 'd516ceda-bb19-45a8-a64b-53ee218b6aaa';

commit;
