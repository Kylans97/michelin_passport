# Olifants River (region): ZA_region_olifants-river

## Official hierarchy position
SAWIS Feb 2026: Greater Cape > Western Cape > Olifants River (region) > districts Citrusdal Mountain (ward Piekenierskloof) and Citrusdal Valley; wards in no district Spruitdrift, Vredendal.

## Official text
- Board Notice 10 of 2019 (Gazette 42217, 8 Feb 2019; Afrikaans text read): the area 20 km either side of the Olifants River in the Clanwilliam and Van Rhynsdorp districts, excluding what falls in the Coastal Region; repeals Board Notice 3569 of 1972. The same gazette's Board Notice 11 of 2019 puts Lutzville Valley in the Coastal Region.

## Boundary dataset
- Layer `Regions20260626` (layer 4) of the ArcGIS FeatureServer "WINE OF ORIGIN SYSTEM 20260626", https://services-eu1.arcgis.com/u4YTgbzxcollBKYL/arcgis/rest/services/WINE_OF_ORIGIN_SYSTEM_20260626/FeatureServer (item d038d5ed1b9e4e54b86be7da14cf97fb, owner heinrich_vinpro, 26 June 2026): boundaries "as demarcated under the Wine of Origin Scheme administered by SAWIS", maintained by VinPro with SAWIS. The same layer rounds 1 and 7 used.
- Re-fetched 2026-11-29 (all six layers, GeoJSON, outSR 4326). Checked against the copies earlier rounds stored: each of the 15 ZA units already in the repo, simplified the same way from today's fetch, matches its stored geometry (symmetric difference 0 for 13, 0.004% Robertson, 0.07% Elgin).
- **Licence: none stated** (licenseInfo and accessInformation empty). Public item. Must be cleared with SAWIS/VinPro before shipping, as for the earlier ZA regions.
- Status: no gazetted geometry exists; Wine of Origin schedules are written metes and bounds descriptions. This is the scheme administrator's published map, not a legal instrument.
- The dataset matches SAWIS, *Production areas defined in terms of the Wine of Origin Scheme*, February 2026 (https://www.sawis.co.za/cert/download/Production_areas_-_Eng_&_Afr_-_Feb26.pdf).
- Processing: make_valid, Douglas Peucker 100 m in a local equirectangular metre projection (lat0 -33.8), topology preserved, coordinates rounded to 5 decimals (`world_batch/za8/prep_units.py`).

## Unit
- unit_id ZA_region_olifants-river: OBJECTID 1, attributes {"Region": "Olifants River", "Streek": "Olifantsrivier", "Area_in_km2": 6442.471187367194}. Area 6148.5 km2, after simplification 6145.1 km2; Hausdorff 100 m; 1 part(s); valid True. Official units inside it (share of each inside): {"Vredendal (ward)": 1.0, "Spruitdrift (ward)": 1.0, "Piekenierskloof (ward)": 0.9995, "Cederberg (ward)": 0.0249, "Citrusdal Valley (district)": 1.0, "Citrusdal Mountain (district)": 0.9999}. Overlap with ZA units already in the repo: {"ZA_district_swartland": {"share_of_existing": 0.0001, "share_of_new": 0.0002}, "ZA_ward_cederberg": {"share_of_existing": 0.0247, "share_of_new": 0.0006}}.

## Judgement calls
- **Near-miss, from the brief:** the brief listed Lutzville Valley and Bamboes Bay under Olifants River. Since 2019 both are in the Coastal Region (Cape West Coast subregion, SAWIS Feb 2026); the Olifants River polygon does not contain them.
- Summary: north to south along the valley, low rainfall (WOSA); irrigation (Decanter 2022, WOSA via the Clanwilliam dam); sandy soils (WOSA, Decanter); good value wines (WOSA "quality, affordable", Decanter "bulk").
- Grapes: Chenin Blanc, Colombard, Sauvignon Blanc: the same top three in SAWIS 2025 ("Olifants River" statistics area, 8,236 ha: 2,523, 2,176, 770) and Decanter 2022 (2,500, 2,300, 550 ha). **Both figures include the Lutzville area**, which is no longer in this WO region, so only the order of the top three is used, with no shares.
- The outline overlaps Cederberg (wr_0263) by 2.5% of Cederberg's area; the outline builder gives that sliver to Cederberg, so Cederberg is unchanged.
- Style rule: every claim in the summary, label note and grape notes has two independent sources (one organisation counts once: all wosa.co.za pages are WOSA; Wesgro and Inside Guide are one; Decanter's articles are one). Quotes were gathered by research subagents from raw page or PDF text on 2026-11-29 (`world_batch/za8/research/`); the summaries were written from those quotes. Red scores and pairing null: no two sources give a level.

## Held back
- Temperature: WOSA "relatively warm to cool" against Decanter "averaging on 35 degrees" at one site. Left out.
- Co-operatives, old vine parcels: Decanter only. Ward lines for Spruitdrift, Vredendal: none found.
