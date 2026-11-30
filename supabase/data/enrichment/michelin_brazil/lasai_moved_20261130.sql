-- Lasai (rest_0140) has moved: Rua Conde de Irajá 191, Botafogo, is out of
-- date. Its own site (https://lasai.com.br/ and /english/, footer, read
-- 2026-11-30) gives "Largo dos Leões 35, Humaitá, Rio de Janeiro / RJ,
-- 22260-210", and MICHELIN's page gives the same street and number with
-- pin -22.9532398, -43.1964089. Phone unchanged (+55 21 3449-1834 is still
-- on the site). Also fills the MICHELIN page and website the row lacked.
-- QA-603. APPLIED 2026-11-30 on the product owner's go ("Yes, apply it");
-- read back with the new address, pin, MICHELIN page and website. Resolves
-- on code, country and the old address together.

begin;

update public.restaurants
set address = 'Largo dos Leões 35, Humaitá, Rio de Janeiro - RJ, 22260-210',
    location = st_setsrid(st_makepoint(-43.1964089, -22.9532398), 4326)::geography,
    michelin_url = 'https://guide.michelin.com/en/rio-de-janeiro-region/rio-de-janeiro/restaurant/lasai',
    website_url = 'https://lasai.com.br/'
where restaurant_code = 'rest_0140' and country_code = 'BR'
  and address = 'Rua Conde de Irajá 191, Botafogo, Rio de Janeiro'
  and michelin_url is null and website_url is null;

do $$ begin
  if (select count(*) from public.restaurants where restaurant_code = 'rest_0140'
      and address like 'Largo dos Leões 35%') <> 1 then raise exception 'Lasai not updated'; end if;
end $$;

commit;
