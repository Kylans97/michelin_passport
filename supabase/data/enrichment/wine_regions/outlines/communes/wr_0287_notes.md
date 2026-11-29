# Central Orange River (district, Northern Cape): ZA_district_central-orange-river

## Official hierarchy position
SAWIS Feb 2026: Greater Cape > Northern Cape > (no region) > Central Orange River/Sentraal-Oranjerivier (district) > wards Groblershoop, Grootdrink, Kakamas, Keimoes, Upington.

## Official text
- Reclassified from ward to district with the same boundaries in 2020 (gov.za file 43050bn19.pdf, Gazette 43050; the extracted text prints no notice number or date, so none is given in the label note). Wards: Board Notices in the same gazette (files 43050bn14 to bn18). The district description (SAWIS Wine Law 5 of 2019): "a 5km buffer strip, on both sides of the Orange River ... from Boegoeberg Dam to the Augrabies waterfalls".

## Boundary dataset
- Layer `Districts20260626` (layer 2) of the ArcGIS FeatureServer "WINE OF ORIGIN SYSTEM 20260626", https://services-eu1.arcgis.com/u4YTgbzxcollBKYL/arcgis/rest/services/WINE_OF_ORIGIN_SYSTEM_20260626/FeatureServer (item d038d5ed1b9e4e54b86be7da14cf97fb, owner heinrich_vinpro, 26 June 2026): boundaries "as demarcated under the Wine of Origin Scheme administered by SAWIS", maintained by VinPro with SAWIS. The same layer rounds 1 and 7 used.
- Re-fetched 2026-11-29 (all six layers, GeoJSON, outSR 4326). Checked against the copies earlier rounds stored: each of the 15 ZA units already in the repo, simplified the same way from today's fetch, matches its stored geometry (symmetric difference 0 for 13, 0.004% Robertson, 0.07% Elgin).
- **Licence: none stated** (licenseInfo and accessInformation empty). Public item. Must be cleared with SAWIS/VinPro before shipping, as for the earlier ZA regions.
- Status: no gazetted geometry exists; Wine of Origin schedules are written metes and bounds descriptions. This is the scheme administrator's published map, not a legal instrument.
- The dataset matches SAWIS, *Production areas defined in terms of the Wine of Origin Scheme*, February 2026 (https://www.sawis.co.za/cert/download/Production_areas_-_Eng_&_Afr_-_Feb26.pdf).
- Processing: make_valid, Douglas Peucker 100 m in a local equirectangular metre projection (lat0 -33.8), topology preserved, coordinates rounded to 5 decimals (`world_batch/za8/prep_units.py`).

## Unit
- unit_id ZA_district_central-orange-river: OBJECTID 30, attributes {"District": "Central Orange River", "Distrik": "Sentraal-Oranjerivier", "Region": "None", "Streek": "Geen", "Geographic": "Northern Cape", "Area": 2622.60596548}. Area 2477.0 km2, after simplification 2470.4 km2; Hausdorff 99 m; 1 part(s); valid True. Official units inside it (share of each inside): {"Groblershoop (ward)": 1.0, "Kakamas (ward)": 1.0, "Keimoes (ward)": 1.0, "Upington (ward)": 1.0, "Grootdrink (ward)": 1.0}. Overlap with ZA units already in the repo: none.

## Judgement calls
- Not in the brief's list; added because WOSA gives it a full entry and it is the main wine area outside the Western Cape.
- Summary: the 5 km strip (SAWIS wine law, ward notices, WOSA, Wesgro); arid (Wesgro, Daily Maverick setting); irrigation and alluvial soils (Farmer's Weekly 2009, Wesgro); large T and gable trellises (WOSA, Farmer's Weekly); mostly white, Colombard and Chenin Blanc (WOSA, SAWIS, Daily Maverick); Muscadel and Hanepoot (WOSA, Daily Maverick).
- Grapes: order from SAWIS 2025's "Northern Cape" statistics area (Colombard 1,012, Chenin Blanc 678 of 2,347 ha), which also covers other Northern Cape units and four other provinces: an upper bound, so no shares are stated.
- Style rule: every claim in the summary, label note and grape notes has two independent sources (one organisation counts once: all wosa.co.za pages are WOSA; Wesgro and Inside Guide are one; Decanter's articles are one). Quotes were gathered by research subagents from raw page or PDF text on 2026-11-29 (`world_batch/za8/research/`); the summaries were written from those quotes. Red scores and pairing null: no two sources give a level.

## Held back
- **WOSA's "some 6 029 ha" conflicts with SAWIS** (at most about 2,350 ha of wine grapes in 2025 for the whole statistics area; 2,426 ha of Sultana counted apart). No hectare figure is stated.
- River length 275 km (official), "more than 300" (Orange River Cellars), "350km" (WOSA): not stated. "Largest by volume": contradicted by SAWIS tonnes. Villard Blanc, third by SAWIS area: named by no prose source, left out.
