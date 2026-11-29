-- Benelux address check: corrected addresses and pins for 70 Dutch venues.
--
-- Written 2026-11-29. APPLIED 2026-11-29 on the product owner's explicit go. Product owner, 2026-11-29: "kan je een
-- check doen op alle addressen in de benelux? het adres van la provence
-- klopte bijvoorbeeld al niet". QA-565..QA-572; evidence in review.csv and
-- research_sources.json in this folder, method in README.md.
--
-- Every new address comes from the venue's own website and its MICHELIN
-- page (two sources, both read 2026-11-29), and was then found in the BAG
-- (PDOK Locatieserver), which also gives the pin where a pin moves. Pins
-- move only where they were 5 m or more from the BAG point (6 venues);
-- everywhere else the pin was already right and only the text was wrong.
-- Pieters Restaurant keeps its pin: its address is not in the BAG.
--
-- Each update is guarded by the stored address read on 2026-11-29, so a row
-- changed since then is left alone (check the row counts). One transaction.

begin;

update public.hotels set address = 'Keizersgracht 384, 1016 GB Amsterdam', location = st_setsrid(st_makepoint(4.883983, 52.369279), 4326)::geography
 where hotel_code = 'hotel_03' and address = 'Keizersgracht 384, 1016 GA Amsterdam';  -- The Dylan
update public.restaurants set address = 'Plein 1992 12, 6221 JP Maastricht'
 where restaurant_code = 'rest_0012' and address = 'Plein 1992 12, 6221 CJ Maastricht';  -- Beluga loves you
update public.restaurants set address = 'Markt 9, 6271 BD Gulpen'
 where restaurant_code = 'rest_0087' and address = 'Dorpsstraat 45, 6271 BN Gulpen';  -- Restaurant Atelier
update public.restaurants set address = 'Gelrestraat 28, 1079 MZ Amsterdam'
 where restaurant_code = 'rest_0091' and address = 'Gelrestraat 28, 1078 GR Amsterdam';  -- Restaurant Showw
update public.restaurants set address = 'Keizersgracht 384, 1016 GB Amsterdam'
 where restaurant_code = 'rest_0114' and address = 'Keizersgracht 384, 1016 GA Amsterdam';  -- Vinkeles
update public.restaurants set address = 'Nachtwachtlaan 20B, 1058 EA Amsterdam'
 where restaurant_code = 'rest_0014' and address = 'George Gershwinlaan 30, 1082 MT Amsterdam';  -- Bolenius Rembrandtpark
update public.restaurants set address = 'Van Harinxmaweg 10, 9244 CJ Beetsterzwaag'
 where restaurant_code = 'rest_0031' and address = 'Van Harinxmaweg 2, 9244 CJ Beetsterzwaag';  -- De Heeren van Harinxma
update public.restaurants set address = 'Utrechtsestraat 51, 1017 VJ Amsterdam'
 where restaurant_code = 'rest_0032' and address = 'Utrechtsestraat 141, 1017 VM Amsterdam';  -- De Juwelier
update public.restaurants set address = 'Spinhuisplein 1, 8011 ZZ Zwolle'
 where restaurant_code = 'rest_0037' and address = 'Broerenkerkplein 13, 8011 TW Zwolle';  -- De Librije
update public.restaurants set address = 'Danzigerkade 179, 1013 AP Amsterdam'
 where restaurant_code = 'rest_0057' and address = 'Danzigerkade 5, 1013 AP Amsterdam';  -- Lars Amsterdam
update public.restaurants set address = 'IJdok 185, 1013 MM Amsterdam'
 where restaurant_code = 'rest_0069' and address = 'Prins Hendrikkade 108, 1011 AK Amsterdam';  -- MOS
update public.restaurants set address = 'Thorbeckegracht 41, 8011 VN Zwolle'
 where restaurant_code = 'rest_0086' and address = 'Luttenbergstraat 4, 8012 EE Zwolle';  -- Restaurant Affect
update public.restaurants set address = 'Raadhuisstraat 1, 5261 EH Vught'
 where restaurant_code = 'rest_0098' and address = 'Taalstraat 100, 5261 BH Vught';  -- Sense
update public.restaurants set address = 'Utrechtsestraat 141, 1017 VM Amsterdam'
 where restaurant_code = 'rest_0122' and address = 'Geldersekade 29, 1011 EJ Amsterdam';  -- Zoldering
update public.restaurants set location = st_setsrid(st_makepoint(5.828014, 50.864097), 4326)::geography
 where restaurant_code = 'rest_1396' and address = 'Plenkertstraat 45, 6301 GL Valkenburg';  -- Ambrozijn
update public.hotels set address = 'Nieuwe Doelenstraat 24, 1012 CP Amsterdam', location = st_setsrid(st_makepoint(4.895742, 52.368205), 4326)::geography
 where hotel_code = 'hotel_16' and address = 'Nieuwe Doelenstraat 26, 1012 CZ Amsterdam';  -- Tivoli Doelen
update public.restaurants set address = 'Van der Mijleweg 16, 1901 KD Castricum'
 where restaurant_code = 'rest_0009' and address = 'Dorpsstraat 67, 1901 EC Castricum';  -- Apicius
update public.restaurants set address = 'Utrechtsestraat 57, 1017 VJ Amsterdam'
 where restaurant_code = 'rest_0013' and address = 'Spuistraat 294, 1012 VS Amsterdam';  -- Bistro de la Mer
update public.restaurants set address = 'Nieuwe Markt 21, 8011 PG Zwolle'
 where restaurant_code = 'rest_0017' and address = 'Melkmarkt 9, 8011 MR Zwolle';  -- Brass Boer Thuis
update public.restaurants set address = 'Jan van Goyenstraat 29, 2102 CA Heemstede'
 where restaurant_code = 'rest_0023' and address = 'Heemsteedse Dreef 7, 2102 KN Heemstede';  -- Cheval Blanc
update public.restaurants set address = 'Vlasmarkt 6, 4461 CW Goes'
 where restaurant_code = 'rest_0026' and address = 'Singelstraat 11, 4461 CG Goes';  -- Codium
update public.restaurants set address = 'Kasteellaan 1, 6245 SB Eijsden'
 where restaurant_code = 'rest_0027' and address = 'Laamsveldweg 3, 6245 NV Eijsden';  -- Create by Guido Braeken
update public.restaurants set address = 'Utrechtsestraat 30A, 1017 VN Amsterdam'
 where restaurant_code = 'rest_0028' and address = 'Weesperzijde 15, 1091 EC Amsterdam';  -- CUE
update public.restaurants set address = 'Havenstraat 27, 6051 CS Maasbracht'
 where restaurant_code = 'rest_0029' and address = 'Zanddijk 4, 6051 CX Maasbracht';  -- Da Vinci
update public.restaurants set address = 'Zeeweg 53, 2051 EB Overveen'
 where restaurant_code = 'rest_0030' and address = 'Zeeweg 52, 2051 EB Overveen';  -- De Bokkedoorns
update public.restaurants set address = 'Slijkplaat 6, 4513 KK Hoofdplaat'
 where restaurant_code = 'rest_0035' and address = 'Havenweg 1, 4515 RK Hoofdplaat';  -- De Kromme Watergang
update public.restaurants set address = 'Dalstraat 2, 6367 JS Ubachsberg'
 where restaurant_code = 'rest_0036' and address = 'Bosweg 6, 6367 BG Ubachsberg';  -- De Leuf
update public.restaurants set address = 'Gebroeders Van Limburgplein 7, 6511 BW Nijmegen'
 where restaurant_code = 'rest_0040' and address = 'Groesbeekseweg 119, 6523 PE Nijmegen';  -- De Nieuwe Winkel
update public.restaurants set address = 'Valkenswaardseweg 14, 5582 VB Waalre'
 where restaurant_code = 'rest_0041' and address = 'Meerveldhoven 13, 5581 LV Waalre';  -- De Treeswijkhoeve
update public.restaurants set address = 'Boompjes 41, 3011 XB Rotterdam'
 where restaurant_code = 'rest_0048' and address = 'Honingerdijk 95, 3063 AE Rotterdam';  -- Fred
update public.restaurants set address = 'Burg van Barneveldweg 3, 9831 RD Aduard'
 where restaurant_code = 'rest_0050' and address = 'Schipslootweg 13, 9832 BZ Aduard';  -- Herberg Onder de Linden
update public.restaurants set address = 'Hoofdstraat 109, 3971 KG Driebergen-Rijsenburg'
 where restaurant_code = 'rest_0056' and address = 'Langbroekerdijk A 14, 3947 BE Driebergen-Rijsenburg';  -- La Provence
update public.restaurants set address = 'Markt 15, 3961 BC Wijk bij Duurstede'
 where restaurant_code = 'rest_0063' and address = 'Markt 35, 3961 BL Wijk bij Duurstede';  -- Lutum
update public.restaurants set address = 'Kromme Nieuwegracht 18, 3512 HH Utrecht'
 where restaurant_code = 'rest_0064' and address = 'Springweg 13, 3511 VJ Utrecht';  -- Maeve
update public.restaurants set address = 'Stadhuispassage 10, 6001 KK Weert'
 where restaurant_code = 'rest_0065' and address = 'Maaseikerweg 16, 6006 AB Weert';  -- Marrees
update public.restaurants set address = 'Klokhuisplein 5, 2011 HK Haarlem'
 where restaurant_code = 'rest_0066' and address = 'Kleine Houtstraat 70, 2011 DS Haarlem';  -- ML
update public.restaurants set address = 'Bredaseweg 204, 5038 NK Tilburg'
 where restaurant_code = 'rest_0068' and address = 'Willem II Straat 19, 5038 BD Tilburg';  -- Monarh
update public.restaurants set address = 'Deutersestraat 39B, 5266 AW Cromvoirt'
 where restaurant_code = 'rest_0070' and address = 'Molenstraat 7, 5113 AL Cromvoirt';  -- Nami
update public.restaurants set address = 'Zuiderweg 38, 9745 AD Groningen', location = st_setsrid(st_makepoint(6.502193, 53.214409), 4326)::geography
 where restaurant_code = 'rest_0072' and address = 'Herestraat 123, 9711 AG Groningen';  -- Noor
update public.restaurants set address = 'Dorpsstraat 138, 4711 EL Sint Willebrord'
 where restaurant_code = 'rest_0074' and address = 'Molenstraat 35, 4711 BB Sint Willebrord';  -- O&O
update public.restaurants set address = 'Markt 14, 5492 AB Sint-Oedenrode', location = st_setsrid(st_makepoint(5.460264, 51.564528), 4326)::geography
 where restaurant_code = 'rest_0075' and address = 'Markt 3, 5492 CA Sint-Oedenrode';  -- Odille
update public.restaurants set address = 'ECI 17, 6041 MA Roermond'
 where restaurant_code = 'rest_0076' and address = 'Minderbroederssingel 4, 6041 KM Roermond';  -- One
update public.restaurants set address = 'Dorpsstraat 3, 2902 BC Capelle aan den IJssel'
 where restaurant_code = 'rest_0081' and address = 'Algerastraat 22, 2909 LB Capelle aan den IJssel';  -- Perceel
update public.restaurants set address = 'Hoofdstraat 75, 2861 AL Bergambacht'
 where restaurant_code = 'rest_0082' and address = 'Klundertseweg 16, 2972 AK Bergambacht';  -- Pieters Restaurant
update public.restaurants set address = 'Spaarne 96, 2011 CL Haarlem'
 where restaurant_code = 'rest_0083' and address = 'Lange Veerstraat 19, 2011 DD Haarlem';  -- Ratatouille Food & Wine
update public.restaurants set address = 'Molenstraat 18, 4701 JS Roosendaal'
 where restaurant_code = 'rest_0084' and address = 'Kade 7, 4701 PC Roosendaal';  -- Restaurant 1857
update public.restaurants set address = 'Amstel 212, 1017 AH Amsterdam'
 where restaurant_code = 'rest_0085' and address = 'Amsteldijk 212, 1079 LK Amsterdam';  -- Restaurant 212
update public.restaurants set address = 'Markt 53, 2631 ED Nootdorp'
 where restaurant_code = 'rest_0088' and address = 'Laan 1940-1945 43, 2636 SG Nootdorp';  -- Restaurant Calva
update public.restaurants set address = 'Raadhuisstraat 17, 3461 CW Linschoten'
 where restaurant_code = 'rest_0089' and address = 'Dorpsstraat 102, 3461 BL Linschoten';  -- Restaurant de Burgemeester
update public.restaurants set address = 'Heemsteedseweg 20, 3992 LS Houten'
 where restaurant_code = 'rest_0090' and address = 'Heemsteedse Dreef 20, 3992 LD Houten';  -- Restaurant kasteel Heemstede
update public.restaurants set address = 'Wolfslaardreef 100, 4834 SP Breda', location = st_setsrid(st_makepoint(4.80489, 51.560689), 4326)::geography
 where restaurant_code = 'rest_0092' and address = 'Wolfslaar 20, 4834 CA Breda';  -- Restaurant Wolfslaar
update public.restaurants set address = 'Sterreschans 15, 6686 MS Doornenburg'
 where restaurant_code = 'rest_0094' and address = 'Pannerdenseweg 5, 6914 CA Doornenburg';  -- Rijnzicht
update public.restaurants set address = 'Zevenhuizen 6, 5595 XE Leende'
 where restaurant_code = 'rest_0096' and address = 'Leenderweg 37, 5595 AE Leende';  -- Sabero
update public.restaurants set address = 'Ceintuurbaan 342, 1072 GP Amsterdam'
 where restaurant_code = 'rest_0099' and address = 'Ceintuurbaan 342, 1073 EN Amsterdam';  -- Sinne
update public.restaurants set address = 'Kaai 5, 4511 RC Breskens'
 where restaurant_code = 'rest_0100' and address = 'Nolledijk 1, 4511 TR Breskens';  -- Spetters
update public.restaurants set address = 'Wycker Grachtstraat 24, 6221 CX Maastricht'
 where restaurant_code = 'rest_0101' and address = 'Kesselskade 66, 6211 HM Maastricht';  -- Studio
update public.restaurants set address = 'Rijksstraatweg 119, 3632 AB Loenen aan de Vecht'
 where restaurant_code = 'rest_0103' and address = 'Nieuwstraat 1, 3632 BX Loenen aan de Vecht';  -- t Amsterdammertje
update public.restaurants set address = 'Delftweg 58a, 2289 AL Rijswijk'
 where restaurant_code = 'rest_0104' and address = 'Haagweg 2, 2281 AT Rijswijk';  -- t Ganzenest
update public.restaurants set address = 'Rijksweg 51, 6921 AC Duiven'
 where restaurant_code = 'rest_0105' and address = 'Marktstraat 2, 6921 BG Duiven';  -- t Raedthuys
update public.restaurants set address = 'Kerkstraat 1, 3632 EL Loenen aan de Vecht'
 where restaurant_code = 'rest_0106' and address = 'Dorpsstraat 8, 3632 BT Loenen aan de Vecht';  -- Tante Koosje
update public.restaurants set address = 'Weena 686, 3012 CN Rotterdam'
 where restaurant_code = 'rest_0107' and address = 'Meent 72-78, 3011 JN Rotterdam';  -- The Millen
update public.restaurants set address = 'Sint Bernardusstraat 16B, 6211 HL Maastricht'
 where restaurant_code = 'rest_0109' and address = 'St. Servaasklooster 13, 6211 TE Maastricht';  -- Tout a Fait
update public.restaurants set address = 'Jan Deckersstraat 7, 5591 HN Heeze'
 where restaurant_code = 'rest_0110' and address = 'Kapelstraat 49, 5591 HE Heeze';  -- Tribeca
update public.restaurants set address = 'Plein 13G, 2291 CA Wateringen'
 where restaurant_code = 'rest_0111' and address = 'Poeldijkseweg 4, 2291 PC Wateringen';  -- Triptyque
update public.restaurants set address = 'Marktstraat 19, 5371 AC Ravenstein'
 where restaurant_code = 'rest_0113' and address = 'Maasdijk 33, 5371 EE Ravenstein';  -- Versaen
update public.restaurants set address = 'Broekhuizerlaan 2, 3956 NS Leersum'
 where restaurant_code = 'rest_0116' and address = 'Amerongerweg 1, 3951 AN Leersum';  -- Voltaire
update public.restaurants set address = 'Kleine Berg 10, 5611 JV Eindhoven'
 where restaurant_code = 'rest_0117' and address = 'Kardinaal van Rossumstraat 12, 5643 GM Eindhoven';  -- Wiesen
update public.restaurants set address = 'Bleekweg 7, 5611 EZ Eindhoven'
 where restaurant_code = 'rest_0120' and address = 'Woenselse Markt 15, 5612 CS Eindhoven';  -- Zarzo
update public.restaurants set address = 'Ridderstraat 86, 4902 AC Oosterhout'
 where restaurant_code = 'rest_0123' and address = 'Heuvelstraat 25, 4901 LG Oosterhout';  -- Zout & Citroen
update public.restaurants set address = 'Strucht 77, 6305 AG Schin op Geul'
 where restaurant_code = 'rest_1403' and address = 'Strucht 77, 6305 AH Schin op Geul';  -- SUIS

-- Check: every corrected row now reads its new address (expect 70 rows).
select restaurant_code as code, name, address from public.restaurants
 where restaurant_code in ('hotel_03', 'rest_0012', 'rest_0087', 'rest_0091', 'rest_0114', 'rest_0014', 'rest_0031', 'rest_0032', 'rest_0037', 'rest_0057', 'rest_0069', 'rest_0086', 'rest_0098', 'rest_0122', 'rest_1396', 'hotel_16', 'rest_0009', 'rest_0013', 'rest_0017', 'rest_0023', 'rest_0026', 'rest_0027', 'rest_0028', 'rest_0029', 'rest_0030', 'rest_0035', 'rest_0036', 'rest_0040', 'rest_0041', 'rest_0048', 'rest_0050', 'rest_0056', 'rest_0063', 'rest_0064', 'rest_0065', 'rest_0066', 'rest_0068', 'rest_0070', 'rest_0072', 'rest_0074', 'rest_0075', 'rest_0076', 'rest_0081', 'rest_0082', 'rest_0083', 'rest_0084', 'rest_0085', 'rest_0088', 'rest_0089', 'rest_0090', 'rest_0092', 'rest_0094', 'rest_0096', 'rest_0099', 'rest_0100', 'rest_0101', 'rest_0103', 'rest_0104', 'rest_0105', 'rest_0106', 'rest_0107', 'rest_0109', 'rest_0110', 'rest_0111', 'rest_0113', 'rest_0116', 'rest_0117', 'rest_0120', 'rest_0123', 'rest_1403')
union all
select hotel_code, name, address from public.hotels
 where hotel_code in ('hotel_03', 'rest_0012', 'rest_0087', 'rest_0091', 'rest_0114', 'rest_0014', 'rest_0031', 'rest_0032', 'rest_0037', 'rest_0057', 'rest_0069', 'rest_0086', 'rest_0098', 'rest_0122', 'rest_1396', 'hotel_16', 'rest_0009', 'rest_0013', 'rest_0017', 'rest_0023', 'rest_0026', 'rest_0027', 'rest_0028', 'rest_0029', 'rest_0030', 'rest_0035', 'rest_0036', 'rest_0040', 'rest_0041', 'rest_0048', 'rest_0050', 'rest_0056', 'rest_0063', 'rest_0064', 'rest_0065', 'rest_0066', 'rest_0068', 'rest_0070', 'rest_0072', 'rest_0074', 'rest_0075', 'rest_0076', 'rest_0081', 'rest_0082', 'rest_0083', 'rest_0084', 'rest_0085', 'rest_0088', 'rest_0089', 'rest_0090', 'rest_0092', 'rest_0094', 'rest_0096', 'rest_0099', 'rest_0100', 'rest_0101', 'rest_0103', 'rest_0104', 'rest_0105', 'rest_0106', 'rest_0107', 'rest_0109', 'rest_0110', 'rest_0111', 'rest_0113', 'rest_0116', 'rest_0117', 'rest_0120', 'rest_0123', 'rest_1403');

commit;
