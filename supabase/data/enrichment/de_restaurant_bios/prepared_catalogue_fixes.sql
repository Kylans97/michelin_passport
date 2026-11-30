-- Catalogue corrections found while writing the DE bios (QA-595 to
-- QA-598). Written 2026-11-30.
--
-- Applied to production 2026-11-30 (product owner: "Yes, apply them"),
-- one transaction; read back: all nine rows and both links carry the new
-- values and one timestamp.
--
-- Every update is guarded by the value stored on 2026-11-30 and resolves
-- on restaurant_code AND country_code = 'DE', never on name; every link
-- resolves on hotel_code. The transaction stops without writing unless
-- each statement touches exactly one row.
--
-- QA-595 Hotel links (rule 2: verified links to hotels already in hotels).
--   Das Grace (rest_1888) in Das James (hotel_214): the hotel's own page
--   https://www.dasjames.com/genusswelt/das-grace ("Für unsere Gäste im
--   Hotel Das James"), both at Fördepromenade 30, pins 15 m apart.
--   the dune (rest_2089) in The Florentin (hotel_2802): the hotel's page
--   https://www.theflorentin.com/en/culinary/the-dune, both at
--   Paul-Ehrlich-Straße 9, pins 10 m apart.
-- QA-596 property_name (rule 3: a hotel not in hotels).
--   bi:braud (rest_1867): "Unser neues Zuhause ist das Hotel Maison
--   Meissner" (bebrout.com); MICHELIN: "bi:braud has moved to new
--   premises"; the stored address Kohlgasse 6 is already the new one.
--   DiVa (rest_1896): the restaurant of the Hotel Gran BelVeder
--   (hotel-belveder.de). Neither hotel is in hotels.
-- QA-597 Dobler's (rest_1897) postcode: 68159 to 68165. The venue's site
--   and OpenStreetMap (Seckenheimer Straße 20, 68165 Mannheim, with a
--   node "Dobler's Restaurant" 7 m from the stored pin) agree; MICHELIN
--   writes 68159. Pin unchanged.
-- QA-598 Website URLs (checked with curl 2026-11-30):
--   GLORIE (rest_1922): stored page 404; its own site
--   https://www.glorie.kitchen/ (Brandshofer Deich 68), linked from
--   100200.kitchen.
--   DiVa (rest_1896): /bar-restaurants 404, /bar-restaurants.html 200.
--   Ontra's Gourmetstube (rest_2020): /gourmetmenue/ 404,
--   https://ontra-regensburg.de/gourmetstube 200.
--   Laudensacks (rest_1982): /gourmet/speisekarte 404,
--   /kulinarik/gourmetrestaurant/ 200.
--   Goldener Anker (rest_1923): stored is the chef's personal site, which
--   says "Der Goldene Anker hat jetzt eine eigene Website" and links to
--   https://www.goldeneranker.info/ (Lippetor 4, Dorsten).
--   the dune (rest_2089): the althoffcollection.com page redirects to
--   https://www.theflorentin.com/de/kulinarik.
--   The Table Kevin Fehling (rest_0181): thetable-hamburg.de redirects
--   (301) to https://the-table-hamburg.de/.

begin;

do $fix$
declare n int;
begin
  insert into public.hotel_restaurants (hotel_id, restaurant_id, link_confidence, evidence, verified_at)
  select h.id, r.id, 'exact',
         'The hotel''s own page https://www.dasjames.com/genusswelt/das-grace: ''Für unsere Gäste im Hotel Das James''; both at Fördepromenade 30, Flensburg; pins 15 m apart, 2026-11-30.',
         now()
    from public.hotels h, public.restaurants r
   where h.hotel_code = 'hotel_214' and r.restaurant_code = 'rest_1888' and r.country_code = 'DE'
     and not exists (select 1 from public.hotel_restaurants x where x.restaurant_id = r.id);
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'link rest_1888: % rows', n; end if;

  insert into public.hotel_restaurants (hotel_id, restaurant_id, link_confidence, evidence, verified_at)
  select h.id, r.id, 'exact',
         'The hotel''s own page https://www.theflorentin.com/en/culinary/the-dune presents the dune as its restaurant; both at Paul-Ehrlich-Straße 9, Frankfurt; pins 10 m apart, 2026-11-30.',
         now()
    from public.hotels h, public.restaurants r
   where h.hotel_code = 'hotel_2802' and r.restaurant_code = 'rest_2089' and r.country_code = 'DE'
     and not exists (select 1 from public.hotel_restaurants x where x.restaurant_id = r.id);
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'link rest_2089: % rows', n; end if;

  update public.restaurants set property_name = 'Hotel Maison Meissner', updated_at = now()
   where restaurant_code = 'rest_1867' and country_code = 'DE' and property_name is null;
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'rest_1867: % rows', n; end if;

  update public.restaurants
     set property_name = 'Hotel Gran BelVeder',
         website_url = 'https://www.hotel-belveder.de/bar-restaurants.html', updated_at = now()
   where restaurant_code = 'rest_1896' and country_code = 'DE' and property_name is null
     and website_url = 'https://www.hotel-belveder.de/bar-restaurants';
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'rest_1896: % rows', n; end if;

  update public.restaurants set address = 'Seckenheimer Straße 20, 68165 Mannheim', updated_at = now()
   where restaurant_code = 'rest_1897' and country_code = 'DE' and address = 'Seckenheimer Straße 20, 68159 Mannheim';
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'rest_1897: % rows', n; end if;

  update public.restaurants set website_url = 'https://www.glorie.kitchen/', updated_at = now()
   where restaurant_code = 'rest_1922' and country_code = 'DE' and website_url = 'https://www.100200.kitchen/glorie-la-carte-im-100200';
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'rest_1922: % rows', n; end if;

  update public.restaurants set website_url = 'https://ontra-regensburg.de/gourmetstube', updated_at = now()
   where restaurant_code = 'rest_2020' and country_code = 'DE' and website_url = 'https://www.ontra-regensburg.de/gourmetmenue/';
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'rest_2020: % rows', n; end if;

  update public.restaurants set website_url = 'https://www.laudensacks.de/kulinarik/gourmetrestaurant/', updated_at = now()
   where restaurant_code = 'rest_1982' and country_code = 'DE' and website_url = 'https://www.laudensacks.de/gourmet/speisekarte';
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'rest_1982: % rows', n; end if;

  update public.restaurants set website_url = 'https://www.goldeneranker.info/', updated_at = now()
   where restaurant_code = 'rest_1923' and country_code = 'DE' and website_url = 'https://www.bjoern-freitag.de';
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'rest_1923: % rows', n; end if;

  update public.restaurants set website_url = 'https://www.theflorentin.com/de/kulinarik', updated_at = now()
   where restaurant_code = 'rest_2089' and country_code = 'DE' and website_url = 'https://www.althoffcollection.com/de/the-florentin/kulinarik';
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'rest_2089: % rows', n; end if;

  update public.restaurants set website_url = 'https://the-table-hamburg.de/', updated_at = now()
   where restaurant_code = 'rest_0181' and country_code = 'DE' and website_url = 'https://thetable-hamburg.de/';
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'rest_0181: % rows', n; end if;
end $fix$;

commit;
