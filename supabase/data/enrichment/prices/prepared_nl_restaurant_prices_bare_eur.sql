-- APPLIED to production 2026-12-02 with the product owner's approval
-- ("Yes, count as euros"); read back: 731 prices, 101 bands.
-- Dutch prices printed without a currency sign, read as euros (product
-- owner, 2026-12-02: "Yes, count as euros"; PRICE_CATEGORIES_PLAN.md
-- decision 7): 159 prices for 32 restaurants. The rows the first
-- import (prepared_nl_restaurant_prices.sql) left out for that reason, plus
-- Jus & Pepper's and Bar Bet's menus (rest_4408, rest_4409, QA-609).
-- Built by build_nl_prices_bare_eur.py; every row and its basis in
-- nl_prices_bare_eur_import.csv.
--
-- Apply explicitly after review:
--   supabase db query --linked --file prepared_nl_restaurant_prices_bare_eur.sql
-- One transaction; every guard raises, which rolls the whole file back.

begin;

create temp table _p (
  restaurant_code text, kind text, menu_name text, amount numeric, currency text,
  per_person boolean, includes_drinks boolean, courses smallint, source_url text,
  checked_on date, certainty text) on commit drop;

insert into _p values
  ('rest_0025', 'dinner_menu', 'Prestige Menu', 385.0, 'EUR', NULL, NULL, 8, 'https://irp.cdn-website.com/0191fca8/files/uploaded/CB+Menu+ENG+New+no+gift.pdf', '2026-12-02', 'unclear'),
  ('rest_0025', 'dinner_menu', 'Caviar Menu', 525.0, 'EUR', NULL, NULL, 6, 'https://irp.cdn-website.com/0191fca8/files/uploaded/CB+Menu+ENG+New+no+gift.pdf', '2026-12-02', 'unclear'),
  ('rest_0026', 'dinner_menu', 'MENU 5 GANGEN', 125.0, 'EUR', NULL, NULL, 5, 'https://restaurantcodium.nl/menu/', '2026-12-02', 'confirmed'),
  ('rest_0026', 'dinner_menu', 'MENU 6 GANGEN', 140.0, 'EUR', NULL, NULL, 6, 'https://restaurantcodium.nl/menu/', '2026-12-02', 'confirmed'),
  ('rest_0026', 'dinner_menu', 'MENU 7 GANGEN', 155.0, 'EUR', NULL, NULL, 7, 'https://restaurantcodium.nl/menu/', '2026-12-02', 'confirmed'),
  ('rest_0026', 'dinner_menu', 'Vegetarisch menu 5 gangen', 110.0, 'EUR', NULL, NULL, 5, 'https://restaurantcodium.nl/menu/', '2026-12-02', 'confirmed'),
  ('rest_0026', 'dinner_menu', 'Vegetarisch menu 6 gangen', 120.0, 'EUR', NULL, NULL, 6, 'https://restaurantcodium.nl/menu/', '2026-12-02', 'confirmed'),
  ('rest_0026', 'dinner_menu', 'Vegetarisch menu 7 gangen', 130.0, 'EUR', NULL, NULL, 7, 'https://restaurantcodium.nl/menu/', '2026-12-02', 'confirmed'),
  ('rest_0026', 'pairing', 'Wijnarrangement', 14.0, 'EUR', NULL, NULL, NULL, 'https://restaurantcodium.nl/menu/', '2026-12-02', 'confirmed'),
  ('rest_0026', 'pairing', 'Michelin expérience', 290.0, 'EUR', NULL, true, 7, 'https://restaurantcodium.nl/menu/', '2026-12-02', 'confirmed'),
  ('rest_0026', 'dinner_menu', 'KERSTMENU 5 GANGEN', 125.0, 'EUR', NULL, NULL, 5, 'https://restaurantcodium.nl/menu/', '2026-12-02', 'unclear'),
  ('rest_0026', 'dinner_menu', 'KERSTMENU 7 GANGEN', 155.0, 'EUR', NULL, NULL, 7, 'https://restaurantcodium.nl/menu/', '2026-12-02', 'unclear'),
  ('rest_0035', 'lunch_menu', '3-gangen lunchmenu', 80.0, 'EUR', NULL, NULL, 3, 'https://krommewatergang.nl/menu/', '2026-12-02', 'unclear'),
  ('rest_0035', 'pairing', '3-gangen dranken arrangement', 60.0, 'EUR', NULL, NULL, 3, 'https://krommewatergang.nl/menu/', '2026-12-02', 'unclear'),
  ('rest_0035', 'dinner_menu', '4-gangen menu', 100.0, 'EUR', NULL, NULL, 4, 'https://krommewatergang.nl/menu/', '2026-12-02', 'unclear'),
  ('rest_0035', 'pairing', '4-gangen dranken arrangement', 75.0, 'EUR', NULL, NULL, 4, 'https://krommewatergang.nl/menu/', '2026-12-02', 'unclear'),
  ('rest_0035', 'dinner_menu', '6-gangen menu', 145.0, 'EUR', NULL, NULL, 6, 'https://krommewatergang.nl/menu/', '2026-12-02', 'unclear'),
  ('rest_0035', 'pairing', '6-gangen dranken arrangement', 105.0, 'EUR', NULL, NULL, 6, 'https://krommewatergang.nl/menu/', '2026-12-02', 'unclear'),
  ('rest_0035', 'dinner_menu', '7-gangen menu', 170.0, 'EUR', NULL, NULL, 7, 'https://krommewatergang.nl/menu/', '2026-12-02', 'unclear'),
  ('rest_0035', 'pairing', '7-gangen dranken arrangement', 120.0, 'EUR', NULL, NULL, 7, 'https://krommewatergang.nl/menu/', '2026-12-02', 'unclear'),
  ('rest_0036', 'dinner_menu', 'Menu 6 gangen', 185.0, 'EUR', NULL, NULL, 6, 'https://deleuf.nl/', '2026-12-02', 'unclear'),
  ('rest_0036', 'dinner_menu', 'Menu 5 gangen', 155.0, 'EUR', NULL, NULL, 5, 'https://deleuf.nl/', '2026-12-02', 'unclear'),
  ('rest_0036', 'pairing', 'Drankenarrangement (6 gangen)', 90.0, 'EUR', NULL, NULL, 6, 'https://deleuf.nl/', '2026-12-02', 'unclear'),
  ('rest_0036', 'pairing', 'Prestige wijnarrangement (6 gangen)', 165.0, 'EUR', NULL, NULL, 6, 'https://deleuf.nl/', '2026-12-02', 'unclear'),
  ('rest_0036', 'pairing', 'Drankenarrangement (5 gangen)', 75.0, 'EUR', NULL, NULL, 5, 'https://deleuf.nl/', '2026-12-02', 'unclear'),
  ('rest_0036', 'pairing', 'Prestige wijnarrangement (5 gangen)', 137.5, 'EUR', NULL, NULL, 5, 'https://deleuf.nl/', '2026-12-02', 'unclear'),
  ('rest_0036', 'pairing', 'Winter Arrangement', 159.0, 'EUR', true, true, 4, 'https://deleuf.nl/', '2026-12-02', 'unclear'),
  ('rest_0039', 'dinner_menu', '6 gangen', 150.0, 'EUR', NULL, NULL, 6, 'https://www.nederlanden.nl/menu/', '2026-12-02', 'unclear'),
  ('rest_0039', 'dinner_menu', '8 gangen', 175.0, 'EUR', NULL, NULL, 8, 'https://www.nederlanden.nl/menu/', '2026-12-02', 'unclear'),
  ('rest_0039', 'dinner_menu', 'menu du chef', 75.0, 'EUR', true, NULL, 3, 'https://www.nederlanden.nl/menu/', '2026-12-02', 'unclear'),
  ('rest_0040', 'dinner_menu', 'Menu Overvloed', 215.0, 'EUR', NULL, NULL, NULL, 'https://denieuwewinkel.com/menukaart/', '2026-12-02', 'unclear'),
  ('rest_0040', 'pairing', 'Drankenarrangement', 105.0, 'EUR', NULL, NULL, NULL, 'https://denieuwewinkel.com/menukaart/', '2026-12-02', 'unclear'),
  ('rest_0040', 'pairing', 'Botanisch drankenarrangement (zonder alcohol)', 105.0, 'EUR', NULL, NULL, NULL, 'https://denieuwewinkel.com/menukaart/', '2026-12-02', 'unclear'),
  ('rest_0048', 'dinner_menu', 'Menu Inspiration', 235.0, 'EUR', NULL, NULL, NULL, 'https://www.restaurantfred.nl/', '2026-12-02', 'unclear'),
  ('rest_0048', 'pairing', 'Inspiration wijnarrangement', 110.0, 'EUR', NULL, NULL, NULL, 'https://www.restaurantfred.nl/', '2026-12-02', 'unclear'),
  ('rest_0048', 'pairing', 'Prestige wijnarrangement', 250.0, 'EUR', NULL, NULL, NULL, 'https://www.restaurantfred.nl/', '2026-12-02', 'unclear'),
  ('rest_0048', 'lunch_menu', '3-gangen lunchmenu', 99.0, 'EUR', NULL, NULL, 3, 'https://www.restaurantfred.nl/', '2026-12-02', 'unclear'),
  ('rest_0048', 'lunch_menu', '4-gangen lunchmenu', 129.0, 'EUR', NULL, NULL, 4, 'https://www.restaurantfred.nl/', '2026-12-02', 'unclear'),
  ('rest_0048', 'lunch_menu', 'Menu Inspiration (lunch)', 225.0, 'EUR', NULL, NULL, NULL, 'https://www.restaurantfred.nl/', '2026-12-02', 'unclear'),
  ('rest_0049', 'pairing', 'WINE PAIRING', 110.0, 'EUR', NULL, NULL, NULL, 'https://restaurantgem.com/menu/', '2026-12-02', 'unclear'),
  ('rest_0049', 'pairing', 'PRESTIGE WINE PAIRING', 250.0, 'EUR', NULL, NULL, NULL, 'https://restaurantgem.com/menu/', '2026-12-02', 'unclear'),
  ('rest_0049', 'pairing', '0% ALCOHOL PAIRING', 85.0, 'EUR', NULL, NULL, NULL, 'https://restaurantgem.com/menu/', '2026-12-02', 'unclear'),
  ('rest_0055', 'dinner_menu', '4-gangen collectie', 120.0, 'EUR', NULL, false, 4, 'https://www.karelv.nl/eten-drinken/restaurant-karel-5', '2026-12-02', 'unclear'),
  ('rest_0055', 'pairing', 'wijnarrangement (4-gangen)', 65.0, 'EUR', NULL, NULL, 4, 'https://www.karelv.nl/eten-drinken/restaurant-karel-5', '2026-12-02', 'unclear'),
  ('rest_0055', 'dinner_menu', '5-gangen collectie', 135.0, 'EUR', NULL, false, 5, 'https://www.karelv.nl/eten-drinken/restaurant-karel-5', '2026-12-02', 'unclear'),
  ('rest_0055', 'pairing', 'wijnarrangement (5-gangen)', 80.0, 'EUR', NULL, NULL, 5, 'https://www.karelv.nl/eten-drinken/restaurant-karel-5', '2026-12-02', 'unclear'),
  ('rest_0055', 'dinner_menu', '6-gangen collectie', 150.0, 'EUR', NULL, false, 6, 'https://www.karelv.nl/eten-drinken/restaurant-karel-5', '2026-12-02', 'unclear'),
  ('rest_0055', 'pairing', 'wijnarrangement (6-gangen)', 95.0, 'EUR', NULL, NULL, 6, 'https://www.karelv.nl/eten-drinken/restaurant-karel-5', '2026-12-02', 'unclear'),
  ('rest_0062', 'dinner_menu', 'Fine Dining 4-gangen', 105.0, 'EUR', NULL, NULL, 4, 'https://wshs.nl/eat-drink/lizz/', '2026-12-02', 'unclear'),
  ('rest_0062', 'dinner_menu', 'Fine Dining 5-gangen', 125.0, 'EUR', NULL, NULL, 5, 'https://wshs.nl/eat-drink/lizz/', '2026-12-02', 'unclear'),
  ('rest_0062', 'dinner_menu', 'Fine Dining 6-gangen', 145.0, 'EUR', NULL, NULL, 6, 'https://wshs.nl/eat-drink/lizz/', '2026-12-02', 'unclear'),
  ('rest_0062', 'dinner_menu', 'Fine Dining 7-gangen', 170.0, 'EUR', NULL, NULL, 7, 'https://wshs.nl/eat-drink/lizz/', '2026-12-02', 'unclear'),
  ('rest_0063', 'other', 'Essentie', 95.0, 'EUR', NULL, NULL, NULL, 'https://restaurantlutum.nl/', '2026-12-02', 'unclear'),
  ('rest_0063', 'pairing', 'Essentie wijnarrangement', 64.0, 'EUR', NULL, NULL, NULL, 'https://restaurantlutum.nl/', '2026-12-02', 'unclear'),
  ('rest_0063', 'pairing', 'Essentie alcoholvrij arrangement', 52.0, 'EUR', NULL, NULL, NULL, 'https://restaurantlutum.nl/', '2026-12-02', 'unclear'),
  ('rest_0063', 'other', 'Ontdekking', 145.0, 'EUR', NULL, NULL, NULL, 'https://restaurantlutum.nl/', '2026-12-02', 'unclear'),
  ('rest_0063', 'lunch_menu', 'Ontdekking (lunch)', 125.0, 'EUR', NULL, NULL, NULL, 'https://restaurantlutum.nl/', '2026-12-02', 'unclear'),
  ('rest_0063', 'pairing', 'Ontdekking wijnarrangement', 85.0, 'EUR', NULL, NULL, NULL, 'https://restaurantlutum.nl/', '2026-12-02', 'unclear'),
  ('rest_0063', 'pairing', 'Ontdekking alcoholvrij arrangement', 65.0, 'EUR', NULL, NULL, NULL, 'https://restaurantlutum.nl/', '2026-12-02', 'unclear'),
  ('rest_0063', 'other', 'Etherisch', 165.0, 'EUR', NULL, NULL, NULL, 'https://restaurantlutum.nl/', '2026-12-02', 'unclear'),
  ('rest_0063', 'pairing', 'Etherisch wijnarrangement', 119.0, 'EUR', NULL, NULL, NULL, 'https://restaurantlutum.nl/', '2026-12-02', 'unclear'),
  ('rest_0063', 'pairing', 'Etherisch alcoholvrij arrangement', 91.0, 'EUR', NULL, NULL, NULL, 'https://restaurantlutum.nl/', '2026-12-02', 'unclear'),
  ('rest_0152', 'dinner_menu', 'Verrassingsmenu 4 gangen', 72.5, 'EUR', NULL, NULL, 4, 'https://restaurantzenith.nl/menu/', '2026-12-02', 'confirmed'),
  ('rest_0152', 'dinner_menu', 'Verrassingsmenu 5 gangen', 92.5, 'EUR', NULL, NULL, 5, 'https://restaurantzenith.nl/menu/', '2026-12-02', 'confirmed'),
  ('rest_0152', 'dinner_menu', 'Verrassingsmenu 6 gangen', 105.0, 'EUR', NULL, NULL, 6, 'https://restaurantzenith.nl/menu/', '2026-12-02', 'confirmed'),
  ('rest_0152', 'dinner_menu', 'Zenith''s culmination menu', 145.0, 'EUR', NULL, NULL, 7, 'https://restaurantzenith.nl/menu/', '2026-12-02', 'confirmed'),
  ('rest_0780', 'lunch_menu', 'BASILIEK LUNCH MENU', 75.0, 'EUR', NULL, NULL, NULL, 'https://restaurantbasiliek.nl/menukaart/', '2026-12-02', 'confirmed'),
  ('rest_0780', 'lunch_menu', 'BASILIEK ALL IN LUNCH MENU', 150.0, 'EUR', NULL, true, NULL, 'https://restaurantbasiliek.nl/menukaart/', '2026-12-02', 'unclear'),
  ('rest_0780', 'dinner_menu', 'BASILIEK MENU', 135.0, 'EUR', NULL, NULL, NULL, 'https://restaurantbasiliek.nl/menukaart/', '2026-12-02', 'confirmed'),
  ('rest_0780', 'dinner_menu', 'BASILIEK MENU ALL IN', 270.0, 'EUR', NULL, true, NULL, 'https://restaurantbasiliek.nl/menukaart/', '2026-12-02', 'confirmed'),
  ('rest_0780', 'dinner_menu', 'BASILIEK IMPRESSIE MENU', 95.0, 'EUR', NULL, NULL, NULL, 'https://restaurantbasiliek.nl/menukaart/', '2026-12-02', 'confirmed'),
  ('rest_0780', 'dinner_menu', 'BASILIEK IMPRESSIE MENU ALL IN', 205.0, 'EUR', NULL, true, NULL, 'https://restaurantbasiliek.nl/menukaart/', '2026-12-02', 'confirmed'),
  ('rest_0780', 'dinner_menu', 'BASILIEK GROENTEN MENU', 135.0, 'EUR', NULL, NULL, NULL, 'https://restaurantbasiliek.nl/menukaart/', '2026-12-02', 'confirmed'),
  ('rest_0780', 'dinner_menu', 'BASILIEK GROENTEN MENU ALL IN', 270.0, 'EUR', NULL, true, NULL, 'https://restaurantbasiliek.nl/menukaart/', '2026-12-02', 'confirmed'),
  ('rest_0780', 'dinner_menu', 'BASILIEK GROENTEN IMPRESSIE MENU', 95.0, 'EUR', NULL, NULL, NULL, 'https://restaurantbasiliek.nl/menukaart/', '2026-12-02', 'confirmed'),
  ('rest_0780', 'dinner_menu', 'BASILIEK GROENTEN IMPRESSIE MENU ALL IN', 205.0, 'EUR', NULL, true, NULL, 'https://restaurantbasiliek.nl/menukaart/', '2026-12-02', 'confirmed'),
  ('rest_0780', 'dinner_menu', 'BASILIEK JUBILEUM MENU', 135.0, 'EUR', NULL, true, NULL, 'https://restaurantbasiliek.nl/menukaart/', '2026-12-02', 'confirmed'),
  ('rest_0780', 'dinner_menu', 'CHEFSTABLE MENU', 295.0, 'EUR', NULL, true, NULL, 'https://restaurantbasiliek.nl/menukaart/', '2026-12-02', 'confirmed'),
  ('rest_0780', 'dinner_menu', '3 GANGEN KEUZEMENU', 125.0, 'EUR', NULL, NULL, 3, 'https://restaurantbasiliek.nl/menukaart/', '2026-12-02', 'confirmed'),
  ('rest_0780', 'dinner_menu', '4 GANGEN KEUZEMENU', 165.0, 'EUR', NULL, NULL, 4, 'https://restaurantbasiliek.nl/menukaart/', '2026-12-02', 'confirmed'),
  ('rest_0780', 'lunch_menu', 'Sunday lunch menu', 150.0, 'EUR', true, true, NULL, 'https://restaurantbasiliek.nl/menukaart/', '2026-12-02', 'confirmed'),
  ('rest_0780', 'lunch_menu', 'BASILIEK KERSTLUNCH MENU', 160.0, 'EUR', NULL, NULL, 5, 'https://restaurantbasiliek.nl/menukaart/', '2026-12-02', 'confirmed'),
  ('rest_0780', 'lunch_menu', 'BASILIEK ALL IN KERSTLUNCH', 250.0, 'EUR', NULL, true, 5, 'https://restaurantbasiliek.nl/menukaart/', '2026-12-02', 'confirmed'),
  ('rest_0780', 'dinner_menu', 'BASILIEK KERSTDINER MENU', 185.0, 'EUR', NULL, NULL, 6, 'https://restaurantbasiliek.nl/menukaart/', '2026-12-02', 'confirmed'),
  ('rest_0780', 'dinner_menu', 'BASILIEK ALL IN KERSTDINER', 295.0, 'EUR', NULL, true, 6, 'https://restaurantbasiliek.nl/menukaart/', '2026-12-02', 'confirmed'),
  ('rest_0784', 'dinner_menu', 'Signatuur Menu', 185.0, 'EUR', NULL, NULL, 6, 'https://merlet.nl/restaurant-merlet/menu', '2026-12-02', 'confirmed'),
  ('rest_0784', 'pairing', 'Signatuur Menu wijn', 90.0, 'EUR', NULL, NULL, 6, 'https://merlet.nl/restaurant-merlet/menu', '2026-12-02', 'confirmed'),
  ('rest_0784', 'dinner_menu', 'Alliance Menu', 155.0, 'EUR', NULL, NULL, 5, 'https://merlet.nl/restaurant-merlet/menu', '2026-12-02', 'confirmed'),
  ('rest_0784', 'pairing', 'Alliance Menu wijn', 75.0, 'EUR', NULL, NULL, 5, 'https://merlet.nl/restaurant-merlet/menu', '2026-12-02', 'confirmed'),
  ('rest_0784', 'dinner_menu', 'Ontdek Merlet Menu', 125.0, 'EUR', NULL, NULL, 4, 'https://merlet.nl/restaurant-merlet/menu', '2026-12-02', 'confirmed'),
  ('rest_0784', 'pairing', 'Ontdek Merlet Menu wijn', 60.0, 'EUR', NULL, NULL, 4, 'https://merlet.nl/restaurant-merlet/menu', '2026-12-02', 'confirmed'),
  ('rest_0784', 'dinner_menu', 'Kerstmenu', 210.0, 'EUR', NULL, NULL, 6, 'https://merlet.nl/restaurant-merlet/menu', '2026-12-02', 'confirmed'),
  ('rest_0785', 'dinner_menu', 'Diner Xperience menu "where the earth meets the sea"', 140.0, 'EUR', NULL, NULL, NULL, 'https://restaurantlatour.nl/menu/', '2026-12-02', 'confirmed'),
  ('rest_0788', 'dinner_menu', 'Menu (Vier gangen aan verrassingen)', 75.0, 'EUR', NULL, NULL, 4, 'https://restobardewoage.nl/menukaart/', '2026-12-02', 'confirmed'),
  ('rest_0789', 'dinner_menu', 'Menu Groen 4 gangen', 95.0, 'EUR', NULL, NULL, 4, 'https://swarteruijter.nl/restaurant/', '2026-12-02', 'confirmed'),
  ('rest_0789', 'dinner_menu', 'Menu Groen 6 gangen', 120.0, 'EUR', NULL, NULL, 6, 'https://swarteruijter.nl/restaurant/', '2026-12-02', 'confirmed'),
  ('rest_0789', 'dinner_menu', 'Menu 4 gangen', 105.0, 'EUR', NULL, NULL, 4, 'https://swarteruijter.nl/restaurant/', '2026-12-02', 'confirmed'),
  ('rest_0789', 'dinner_menu', 'Menu 6 gangen', 135.0, 'EUR', NULL, NULL, 6, 'https://swarteruijter.nl/restaurant/', '2026-12-02', 'confirmed'),
  ('rest_0789', 'dinner_menu', 'Menu 8 gangen', 165.0, 'EUR', NULL, NULL, 8, 'https://swarteruijter.nl/restaurant/', '2026-12-02', 'confirmed'),
  ('rest_1396', 'dinner_menu', 'Kapel (4-gangen)', 89.0, 'EUR', NULL, NULL, 4, 'https://cdn.prod.website-files.com/68de8a8907024ae7f5a7a3be/6aeb3ff06a2c92ae8a1fe458_NEDERLANDS%2004112026.pdf', '2026-12-02', 'confirmed'),
  ('rest_1396', 'dinner_menu', 'Kerk (5-gangen)', 109.0, 'EUR', NULL, NULL, 5, 'https://cdn.prod.website-files.com/68de8a8907024ae7f5a7a3be/6aeb3ff06a2c92ae8a1fe458_NEDERLANDS%2004112026.pdf', '2026-12-02', 'confirmed'),
  ('rest_1396', 'dinner_menu', 'Kathedraal (6-gangen)', 129.0, 'EUR', NULL, NULL, 6, 'https://cdn.prod.website-files.com/68de8a8907024ae7f5a7a3be/6aeb3ff06a2c92ae8a1fe458_NEDERLANDS%2004112026.pdf', '2026-12-02', 'confirmed'),
  ('rest_1397', 'pairing', 'VAN STREEK TOT SIGNATUUR', 210.0, 'EUR', true, NULL, NULL, 'https://restaurantazurite.nl/wp-content/uploads/2026/11/Week-menu-Azurite-december-1.pdf', '2026-12-02', 'confirmed'),
  ('rest_1397', 'pairing', 'VAN SCHETS TOT MEESTERWERK', 249.0, 'EUR', true, NULL, NULL, 'https://restaurantazurite.nl/wp-content/uploads/2026/11/Weekend-menu-Azurite-december-1.pdf', '2026-12-02', 'confirmed'),
  ('rest_1398', 'dinner_menu', '4 gangen chefs menu', 110.0, 'EUR', true, NULL, 4, 'https://bijsidney.nl/menu', '2026-12-02', 'confirmed'),
  ('rest_1398', 'pairing', 'Wijnarrangement (4 gangen)', 45.0, 'EUR', true, NULL, 4, 'https://bijsidney.nl/menu', '2026-12-02', 'confirmed'),
  ('rest_1398', 'dinner_menu', '5 gangen chefs menu', 125.0, 'EUR', true, NULL, 5, 'https://bijsidney.nl/menu', '2026-12-02', 'confirmed'),
  ('rest_1398', 'pairing', 'Wijnarrangement (5 gangen)', 55.0, 'EUR', true, NULL, 5, 'https://bijsidney.nl/menu', '2026-12-02', 'confirmed'),
  ('rest_1401', 'dinner_menu', 'Experience menu 3 gangen', 65.0, 'EUR', NULL, NULL, 3, 'https://prinsenhof.nl/wp-content/uploads/2026/11/EXP.NASSAU.NED_.pdf', '2026-12-02', 'confirmed'),
  ('rest_1401', 'dinner_menu', 'Experience menu 4 gangen', 80.0, 'EUR', NULL, NULL, 4, 'https://prinsenhof.nl/wp-content/uploads/2026/11/EXP.NASSAU.NED_.pdf', '2026-12-02', 'confirmed'),
  ('rest_1401', 'dinner_menu', 'Experience menu 5 gangen', 95.0, 'EUR', NULL, NULL, 5, 'https://prinsenhof.nl/wp-content/uploads/2026/11/EXP.NASSAU.NED_.pdf', '2026-12-02', 'confirmed'),
  ('rest_1401', 'dinner_menu', 'Experience menu 6 gangen', 110.0, 'EUR', NULL, NULL, 6, 'https://prinsenhof.nl/wp-content/uploads/2026/11/EXP.NASSAU.NED_.pdf', '2026-12-02', 'confirmed'),
  ('rest_1401', 'pairing', 'Arrangement 3 gangen wijn', 115.0, 'EUR', NULL, NULL, 3, 'https://prinsenhof.nl/wp-content/uploads/2026/11/EXP.NASSAU.NED_.pdf', '2026-12-02', 'confirmed'),
  ('rest_1401', 'pairing', 'Arrangement 3 gangen 0,0%', 110.0, 'EUR', NULL, NULL, 3, 'https://prinsenhof.nl/wp-content/uploads/2026/11/EXP.NASSAU.NED_.pdf', '2026-12-02', 'confirmed'),
  ('rest_1401', 'pairing', 'Arrangement 4 gangen wijn', 140.0, 'EUR', NULL, NULL, 4, 'https://prinsenhof.nl/wp-content/uploads/2026/11/EXP.NASSAU.NED_.pdf', '2026-12-02', 'confirmed'),
  ('rest_1401', 'pairing', 'Arrangement 4 gangen 0,0%', 130.0, 'EUR', NULL, NULL, 4, 'https://prinsenhof.nl/wp-content/uploads/2026/11/EXP.NASSAU.NED_.pdf', '2026-12-02', 'confirmed'),
  ('rest_1401', 'pairing', 'Arrangement 5 gangen wijn', 165.0, 'EUR', NULL, NULL, 5, 'https://prinsenhof.nl/wp-content/uploads/2026/11/EXP.NASSAU.NED_.pdf', '2026-12-02', 'confirmed'),
  ('rest_1401', 'pairing', 'Arrangement 5 gangen 0,0%', 150.0, 'EUR', NULL, NULL, 5, 'https://prinsenhof.nl/wp-content/uploads/2026/11/EXP.NASSAU.NED_.pdf', '2026-12-02', 'confirmed'),
  ('rest_1401', 'pairing', 'Arrangement 6 gangen wijn', 190.0, 'EUR', NULL, NULL, 6, 'https://prinsenhof.nl/wp-content/uploads/2026/11/EXP.NASSAU.NED_.pdf', '2026-12-02', 'confirmed'),
  ('rest_1401', 'pairing', 'Arrangement 6 gangen 0,0%', 170.0, 'EUR', NULL, NULL, 6, 'https://prinsenhof.nl/wp-content/uploads/2026/11/EXP.NASSAU.NED_.pdf', '2026-12-02', 'confirmed'),
  ('rest_1841', 'dinner_menu', 'tasting menu petit', 68.0, 'EUR', NULL, NULL, NULL, 'https://www.petitpecheamsterdam.nl/_files/ugd/2d7d26_c937c58f9ac74bf2b163535e01aa5b2f.pdf', '2026-12-02', 'unclear'),
  ('rest_1841', 'dinner_menu', 'tasting menu grand', 92.0, 'EUR', NULL, NULL, NULL, 'https://www.petitpecheamsterdam.nl/_files/ugd/2d7d26_c937c58f9ac74bf2b163535e01aa5b2f.pdf', '2026-12-02', 'unclear'),
  ('rest_4217', 'dinner_menu', 'Chef Alans aanbevelingen', 82.5, 'EUR', true, NULL, 6, 'https://cdn.prod.website-files.com/672b6da2a2095f1e0daa51b0/6b0472af3c1e0afcd3ec0790_19.11.2026%20Menu%20NL.pdf', '2026-12-02', 'confirmed'),
  ('rest_4220', 'dinner_menu', 'Driegangen-chefsmenu', 49.5, 'EUR', NULL, NULL, 3, 'https://www.wilsbakerycafe.nl/media_items/204-06-06-2023-menu-nl', '2026-12-02', 'unclear'),
  ('rest_4220', 'dinner_menu', 'Viergangen-chefsmenu', 62.5, 'EUR', NULL, NULL, 4, 'https://www.wilsbakerycafe.nl/media_items/204-06-06-2023-menu-nl', '2026-12-02', 'unclear'),
  ('rest_4223', 'dinner_menu', 'Omakase', 115.0, 'EUR', true, NULL, NULL, 'https://www.restaurant-umeno.com/', '2026-12-02', 'confirmed'),
  ('rest_4229', 'dinner_menu', 'Teppanyaki', 75.0, 'EUR', NULL, NULL, NULL, 'https://kaiamsterdam.nl/menukaart.pdf', '2026-12-02', 'unclear'),
  ('rest_4233', 'dinner_menu', 'Greek Family Table Experience', 50.0, 'EUR', true, NULL, NULL, 'https://restobarmassalia.yourhospitalitywebsite.com/upload/files/260915-Massalia-diner-A5-NL.pdf', '2026-12-02', 'confirmed'),
  ('rest_4255', 'dinner_menu', '4 Gangen', 60.0, 'EUR', NULL, NULL, 4, 'https://cdn.prod.website-files.com/6789047bbb3dea9421b4cdfb/6978b4e406367c70f54f7261_20260127_Poster%20A2%20PDF.pdf', '2026-12-02', 'unclear'),
  ('rest_4255', 'dinner_menu', '5 Gangen', 70.0, 'EUR', NULL, NULL, 5, 'https://cdn.prod.website-files.com/6789047bbb3dea9421b4cdfb/6978b4e406367c70f54f7261_20260127_Poster%20A2%20PDF.pdf', '2026-12-02', 'unclear'),
  ('rest_4255', 'dinner_menu', '6 Gangen', 80.0, 'EUR', NULL, NULL, 6, 'https://cdn.prod.website-files.com/6789047bbb3dea9421b4cdfb/6978b4e406367c70f54f7261_20260127_Poster%20A2%20PDF.pdf', '2026-12-02', 'unclear'),
  ('rest_4263', 'dinner_menu', 'BLOSSEM MENU 3 gangen', 57.0, 'EUR', NULL, NULL, 3, 'https://restaurantblossem.nl/nl/restaurant', '2026-12-02', 'confirmed'),
  ('rest_4263', 'dinner_menu', 'BLOSSEM MENU 4 gangen', 66.0, 'EUR', NULL, NULL, 4, 'https://restaurantblossem.nl/nl/restaurant', '2026-12-02', 'confirmed'),
  ('rest_4263', 'dinner_menu', 'BLOSSEM MENU 5 gangen', 76.0, 'EUR', NULL, NULL, 5, 'https://restaurantblossem.nl/nl/restaurant', '2026-12-02', 'confirmed'),
  ('rest_4263', 'pairing', 'WIJNARRANGEMENT 3 gangen', 27.0, 'EUR', NULL, NULL, 3, 'https://restaurantblossem.nl/nl/restaurant', '2026-12-02', 'confirmed'),
  ('rest_4263', 'pairing', 'WIJNARRANGEMENT 4 gangen', 35.0, 'EUR', NULL, NULL, 4, 'https://restaurantblossem.nl/nl/restaurant', '2026-12-02', 'confirmed'),
  ('rest_4263', 'pairing', 'WIJNARRANGEMENT 5 gangen', 43.0, 'EUR', NULL, NULL, 5, 'https://restaurantblossem.nl/nl/restaurant', '2026-12-02', 'confirmed'),
  ('rest_4263', 'lunch_menu', 'BLOSSEM''S SHARED LUNCH TABLE', 45.0, 'EUR', true, NULL, NULL, 'https://restaurantblossem.nl/nl/restaurant', '2026-12-02', 'confirmed'),
  ('rest_4263', 'lunch_menu', '2-gangen lunch', 37.5, 'EUR', true, NULL, 2, 'https://restaurantblossem.nl/nl/restaurant', '2026-12-02', 'confirmed'),
  ('rest_4263', 'dinner_menu', 'Shared diner + glas cava', 47.5, 'EUR', true, NULL, NULL, 'https://restaurantblossem.nl/nl/restaurant', '2026-12-02', 'confirmed'),
  ('rest_4290', 'dinner_menu', 'CHEF''S MENU 3-GANGEN', 65.0, 'EUR', NULL, NULL, 3, 'https://visaandeschelde.nl/het-menu/', '2026-12-02', 'confirmed'),
  ('rest_4290', 'dinner_menu', 'CHEF''S MENU 4-GANGEN', 77.5, 'EUR', NULL, NULL, 4, 'https://visaandeschelde.nl/het-menu/', '2026-12-02', 'confirmed'),
  ('rest_4290', 'dinner_menu', 'CHEF''S MENU 5-GANGEN', 90.0, 'EUR', NULL, NULL, 5, 'https://visaandeschelde.nl/het-menu/', '2026-12-02', 'confirmed'),
  ('rest_4290', 'dinner_menu', 'CHEF''S MENU 6-GANGEN', 105.0, 'EUR', NULL, NULL, 6, 'https://visaandeschelde.nl/het-menu/', '2026-12-02', 'confirmed'),
  ('rest_4290', 'dinner_menu', 'CHEF''S MENU VEGETARISCH 3-GANGEN', 65.0, 'EUR', NULL, NULL, 3, 'https://visaandeschelde.nl/het-menu/', '2026-12-02', 'confirmed'),
  ('rest_4290', 'dinner_menu', 'CHEF''S MENU VEGETARISCH 4-GANGEN', 77.5, 'EUR', NULL, NULL, 4, 'https://visaandeschelde.nl/het-menu/', '2026-12-02', 'confirmed'),
  ('rest_4290', 'dinner_menu', 'CHEF''S MENU VEGETARISCH 5-GANGEN', 90.0, 'EUR', NULL, NULL, 5, 'https://visaandeschelde.nl/het-menu/', '2026-12-02', 'confirmed'),
  ('rest_4290', 'dinner_menu', 'CHEF''S MENU VEGETARISCH 6-GANGEN', 105.0, 'EUR', NULL, NULL, 6, 'https://visaandeschelde.nl/het-menu/', '2026-12-02', 'confirmed'),
  ('rest_4290', 'pairing', 'Wine pairing 3-GLAZEN', 30.0, 'EUR', NULL, NULL, NULL, 'https://visaandeschelde.nl/het-menu/', '2026-12-02', 'confirmed'),
  ('rest_4290', 'pairing', 'Wine pairing 4-GLAZEN', 40.0, 'EUR', NULL, NULL, NULL, 'https://visaandeschelde.nl/het-menu/', '2026-12-02', 'confirmed'),
  ('rest_4290', 'pairing', 'Wine pairing 5-GLAZEN', 50.0, 'EUR', NULL, NULL, NULL, 'https://visaandeschelde.nl/het-menu/', '2026-12-02', 'confirmed'),
  ('rest_4290', 'pairing', 'Wine pairing 6-GLAZEN', 60.0, 'EUR', NULL, NULL, NULL, 'https://visaandeschelde.nl/het-menu/', '2026-12-02', 'confirmed'),
  ('rest_4408', 'lunch_menu', 'Verrassingsmenu 2 gangen', 38.0, 'EUR', NULL, NULL, 2, 'https://www.jusenpepper.nl/s/Herfstmenu-2026-NL-Website.pdf', '2026-12-02', 'confirmed'),
  ('rest_4408', 'dinner_menu', 'Verrassingsmenu 3 gangen', 55.0, 'EUR', NULL, NULL, 3, 'https://www.jusenpepper.nl/s/Herfstmenu-2026-NL-Website.pdf', '2026-12-02', 'confirmed'),
  ('rest_4408', 'dinner_menu', 'Verrassingsmenu 4 gangen', 65.0, 'EUR', NULL, NULL, 4, 'https://www.jusenpepper.nl/s/Herfstmenu-2026-NL-Website.pdf', '2026-12-02', 'confirmed'),
  ('rest_4408', 'dinner_menu', 'Verrassingsmenu 5 gangen', 75.0, 'EUR', NULL, NULL, 5, 'https://www.jusenpepper.nl/s/Herfstmenu-2026-NL-Website.pdf', '2026-12-02', 'confirmed'),
  ('rest_4408', 'dinner_menu', 'Verrassingsmenu 6 gangen', 82.0, 'EUR', NULL, NULL, 6, 'https://www.jusenpepper.nl/s/Herfstmenu-2026-NL-Website.pdf', '2026-12-02', 'confirmed'),
  ('rest_4409', 'dinner_menu', 'Keuze van de chef 4 gangen', 52.0, 'EUR', NULL, NULL, 4, 'https://bar-bet.nl/menu', '2026-12-02', 'confirmed'),
  ('rest_4409', 'dinner_menu', 'Keuze van de chef 5 gangen', 62.0, 'EUR', NULL, NULL, 5, 'https://bar-bet.nl/menu', '2026-12-02', 'confirmed');

do $$
declare n int;
begin
  if (select count(*) from _p) <> 159 then raise exception 'expected 159 rows'; end if;
  select count(distinct p.restaurant_code) into n from _p p
    left join public.restaurants r on r.restaurant_code = p.restaurant_code and r.country_code = 'NL'
   where r.id is null;
  if n <> 0 then raise exception '% codes do not resolve to a Dutch restaurant', n; end if;
  -- Never twice: no staged price may already be stored for its restaurant.
  if exists (select 1 from _p p join public.restaurants r on r.restaurant_code = p.restaurant_code
               join public.restaurant_prices rp on rp.restaurant_id = r.id
                and rp.amount = p.amount and coalesce(rp.menu_name, '') = coalesce(p.menu_name, ''))
  then raise exception 'some of these prices are already stored -- this file has run before'; end if;
  -- A restaurant that set its own prices is left as it set them.
  if exists (select 1 from _p p join public.restaurants r on r.restaurant_code = p.restaurant_code
               join public.restaurant_prices rp on rp.restaurant_id = r.id and rp.set_by is not null)
  then raise exception 'a venue has set its own prices since; take it out of this file'; end if;
end $$;

insert into public.restaurant_prices
  (restaurant_id, kind, menu_name, amount, currency, per_person, includes_drinks,
   courses, source_url, checked_on, certainty, set_by, set_at)
select r.id, p.kind, p.menu_name, p.amount, p.currency, p.per_person, p.includes_drinks,
       p.courses, p.source_url, p.checked_on, p.certainty, null, now()
  from _p p join public.restaurants r on r.restaurant_code = p.restaurant_code and r.country_code = 'NL';

commit;
