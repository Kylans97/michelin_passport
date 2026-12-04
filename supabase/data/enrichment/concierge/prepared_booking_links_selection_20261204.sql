-- Booking links for Selection restaurants (2026-12-04)
--
-- From staging/booking_*.csv: the reservation link each venue's own site gives
-- (its booking button), never a platform page found by searching a name. Where a
-- site only embeds a widget, the link is the venue's own page with that widget.
-- Fills restaurants.booking_url, which existed and was empty for every restaurant.
-- Mantelier does not book for members; this is only where the button leads.
--
-- Apply only after review, from the repo root:
--   supabase db query --linked --yes --file supabase/data/enrichment/concierge/prepared_booking_links_selection_20261204.sql
-- One transaction; every guard raises, which rolls the whole file back.

begin;

create temp table _b (restaurant_code text, country_code text, booking_url text) on commit drop;

insert into _b values
  ('rest_4260', 'BE', 'https://albumantwerpen.be/reserve'),
  ('rest_4237', 'BE', 'https://www.invincible.be/'),
  ('rest_4262', 'BE', 'https://tbls.app/w/reserve/630af5b9-b5c7-4acc-865e-3df62fc933a4?language=nl'),
  ('rest_4245', 'ES', 'https://www.covermanager.com/reservation/module_restaurant/fismuler/english'),
  ('rest_4244', 'ES', 'https://www.covermanager.com/reservation/module_restaurant/restaurante-gioia/spanish'),
  ('rest_4247', 'ES', 'https://tramo.myrestoo.net/'),
  ('rest_4251', 'ES', 'https://book.easytable.com/book/?id=e3260&lang=en'),
  ('rest_4216', 'ES', 'https://www.google.com/maps/reserve/v/dine/c/lHZkEqGwa6M?source=pa&opi=89978449&hl=es-ES&gei=cmV5Z8a0KOyckdUPurLbiAE&sourceurl=https://www.google.com/search?gs_ssp=eJwFwTEOgCAMAMC4mvgDBwZ3aw0oPMFfFFo0ER0AE57vXT_M57ws9xX3aoqFzk3QeEO2jBE1bB7ZQSP0xoheDVgfw07HmKVU-jK9VVSgl4WSeih7SYl--vUaOA&q=restaurante+candeal+marbella&rlz=1C1GCEA_enES873ES873&oq=restaurante+candeal&gs_lcrp=EgZjaHJvbWUqFQgDEC4YJxivARjHARiABBiKBRiOBTIGCAAQRRg8Mg4IARBFGCcYORiABBiKBTIGCAIQRRg7MhUIAxAuGCcYrwEYxwEYgAQYigUYjgUyDAgEEAAYFBiHAhiABDIGCAUQRRg9MgYIBhBFGD0yBggHEEUYQdIBCDU2ODVqMGo3qAIIsAIB&sourceid=chrome&ie=UTF-8&ihs=3'),
  ('rest_4252', 'ES', 'https://www.covermanager.com/reserve/module_restaurant/restaurante-haku/spanish'),
  ('rest_4253', 'ES', 'https://widget.thefork.com/59bb6536-a940-4992-9d85-75130ed0a521'),
  ('rest_4238', 'NL', 'https://www.tebi.com/reservations-welcome/boon-en-de-koot-454519'),
  ('rest_4286', 'NL', 'https://bottleshopams.nl/'),
  ('rest_4288', 'NL', 'https://www.tebi.com/reservations-welcome/binnenvisser-574841'),
  ('rest_4232', 'NL', 'https://www.tebi.com/reservations-welcome/klepel-460378'),
  ('rest_4211', 'NL', 'https://www.camarat.nl/#tebi-reservations'),
  ('rest_4210', 'NL', 'https://www.tebi.com/reservations-welcome/dame-aan-de-kade-569338'),
  ('rest_4234', 'NL', 'https://elanamsterdam.nl/elan/#tebi-reservations'),
  ('rest_4236', 'NL', 'https://enotecacapri.nl/'),
  ('rest_4255', 'NL', 'https://www.restaurantfyr.nl/'),
  ('rest_4222', 'NL', 'https://bookings.zenchef.com/results?rid=368179&pid=1001'),
  ('rest_4218', 'NL', 'https://app.wereserve.nl/reservate/1277'),
  ('rest_4231', 'NL', 'https://kaagmanenkortekaas.nl/reserveren/'),
  ('rest_4229', 'NL', 'https://kaiamsterdam.nl/#gstpln_openWidget'),
  ('rest_4287', 'NL', 'https://www.tebi.com/reservations-welcome/kid-834216'),
  ('rest_4208', 'NL', 'https://www.restaurantmontblanc.nl/home'),
  ('rest_4219', 'NL', 'https://www.oockeramsterdam.nl/'),
  ('rest_4228', 'NL', 'https://www.parea.amsterdam/'),
  ('rest_1841', 'NL', 'https://www.petitpecheamsterdam.nl/'),
  ('rest_4289', 'NL', 'https://www.r21.amsterdam/'),
  ('rest_4221', 'NL', 'https://cafe.remouillage.com/'),
  ('rest_4233', 'NL', 'https://www.restobarmassalia.nl/'),
  ('rest_4235', 'NL', 'https://www.tebi.com/reservations-welcome/roux-173598'),
  ('rest_4256', 'NL', 'https://bookings.zenchef.com/results?rid=376252&pid=1001'),
  ('rest_4227', 'NL', 'https://sushioodo.com/'),
  ('rest_1840', 'NL', 'https://tacite.nl/'),
  ('rest_4257', 'NL', 'https://bookings.zenchef.com/results?rid=368130&pid=1001'),
  ('rest_4291', 'NL', 'https://widget.workspace.meetfrank.app/a3230707-a99f-42a3-839b-7d9f7185e98b'),
  ('rest_4230', 'NL', 'https://restauranttoscanini.nl/'),
  ('rest_4209', 'NL', 'https://widget.workspace.meetfrank.app/a31b0b7b-27b2-4a09-a77f-8338a6394528'),
  ('rest_4223', 'NL', 'https://www.restaurant-umeno.com/'),
  ('rest_4290', 'NL', 'https://widget.guestplan.com/?id=Th3Ze3e069a9109e651e2b5bff8e24944eaa4802730cf997&locale=nl'),
  ('rest_4220', 'NL', 'https://www.wilsbakerycafe.nl/wbchome#wbcreserveren'),
  ('rest_4239', 'NL', 'https://www.tebi.com/reservations-welcome/wolf-atelier-426187?utm_source=Merchant&utm_medium=Reservation_Widget&utm_campaign=Restaurant%20Wolf%20Atelier'),
  ('rest_4263', 'NL', 'https://www.tebi.com/reservations-welcome/blossem-238169?utm_source=Merchant&utm_medium=Reservation_Widget&utm_campaign=Restaurant%20Blossem'),
  ('rest_4410', 'NL', 'https://bookings.zenchef.com/results?rid=371343&pid=1001'),
  ('rest_4217', 'NL', 'https://bookings.zenchef.com/results?rid=370073&pid=1001'),
  ('rest_4264', 'NL', 'https://www.restaurantpikaar.nl/faq'),
  ('rest_4258', 'NL', 'https://barberta.nl/bar-berta/'),
  ('rest_4224', 'NL', 'https://bookings.zenchef.com/results?rid=382903'),
  ('rest_4259', 'NL', 'https://www.tebi.com/reservations-welcome/louise-petit-restaurant-134522?utm_source=Merchant&utm_medium=Reservation_Widget&utm_campaign=Louise%20Petit%20Restaurant'),
  ('rest_4409', 'NL', 'https://bar-bet.nl/'),
  ('rest_4408', 'NL', 'https://guestplan.io/?i=ae5e3463b294fcbd6b26cb2888e8f30cbe4e8b18'),
  ('rest_4265', 'NO', 'https://booking.gastroplanner.no/rozegastro/t'),
  ('rest_4243', 'PT', 'https://bookings.zenchef.com/results?rid=364362&pid=1001&lang=en'),
  ('rest_4242', 'PT', 'https://www.danoilisboa.com/reservations'),
  ('rest_4225', 'PT', 'https://www.paradigma.pt/venues/oficio-lisboa'),
  ('rest_4240', 'PT', 'https://bookings.zenchef.com/results?rid=372115&pid=1001');

do $$
declare n int;
begin
  if (select count(*) from _b) <> 57 then raise exception 'expected 57 rows'; end if;
  select count(distinct t.restaurant_code) into n from _b t
    left join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code
   where r.id is null;
  if n <> 0 then raise exception '% codes do not resolve to a restaurant in their country', n; end if;
  if exists (select 1 from _b t where t.booking_url !~ '^https?://') then raise exception 'a link is not a web address'; end if;
  if exists (select 1 from _b t join public.restaurants r on r.restaurant_code = t.restaurant_code
              where r.booking_url is not null)
  then raise exception 'one of these restaurants already has a booking link: this file has run before'; end if;
end $$;

update public.restaurants r set booking_url = t.booking_url, updated_at = now()
  from _b t where r.restaurant_code = t.restaurant_code and r.country_code = t.country_code;

commit;
