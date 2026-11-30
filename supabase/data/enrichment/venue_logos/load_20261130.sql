-- Tacite's logo as a starting value for Community's Hottest Places
-- (migration 20261102180000). Product owner, 2026-11-30: "Ja, gebruik het
-- logo van de eigen website".
--
-- Source: the square monogram Tacite's own site uses as its icon
-- (https://tacite.nl/ links https://framerusercontent.com/images/qORdMoh0Ka7WFmoTTep2BDGtmKw.png,
-- the light-mode icon; read 2026-11-30). Scaled to 512 px:
-- tacite_rest_1840.png in this folder, uploaded to the public
-- catalogue-media bucket as logos/restaurant/d516ceda-bb19-45a8-a64b-53ee218b6aaa.png
-- before this runs.
--
-- APPLIED 2026-11-30 after migration 20261102180000, on the product
-- owner's go ("Yes, apply it"); the file was uploaded first and answers
-- 200 as image/png. Resolves on restaurant_code and
-- country_code, never on name; stops if that is not exactly one row.

begin;

do $chk$ begin
  if (select count(*) from public.restaurants
      where restaurant_code = 'rest_1840' and country_code = 'NL'
        and id = 'd516ceda-bb19-45a8-a64b-53ee218b6aaa') <> 1
  then raise exception 'rest_1840 does not resolve to the expected row'; end if;
end $chk$;

insert into public.venue_logo_starting_values (venue_type, venue_id, image_url, source_url, read_on)
values ('restaurant', 'd516ceda-bb19-45a8-a64b-53ee218b6aaa',
        'https://wcmxugunvwsrulcpeyrc.supabase.co/storage/v1/object/public/catalogue-media/logos/restaurant/d516ceda-bb19-45a8-a64b-53ee218b6aaa.png',
        'https://framerusercontent.com/images/qORdMoh0Ka7WFmoTTep2BDGtmKw.png',
        date '2026-11-30');

commit;
