# Calitzdorp (district, Klein Karoo): ZA_district_calitzdorp

## Official hierarchy position
SAWIS Feb 2026: Greater Cape > Western Cape > Klein Karoo > Calitzdorp (district) > ward Groenfontein.

## Official text
- District notice not located. Groenfontein: Board Notice 103 of 2021 (Gazette 44981, 13 Aug 2021).

## Boundary dataset
- Layer `Districts20260626` (layer 2) of the ArcGIS FeatureServer "WINE OF ORIGIN SYSTEM 20260626", https://services-eu1.arcgis.com/u4YTgbzxcollBKYL/arcgis/rest/services/WINE_OF_ORIGIN_SYSTEM_20260626/FeatureServer (item d038d5ed1b9e4e54b86be7da14cf97fb, owner heinrich_vinpro, 26 June 2026): boundaries "as demarcated under the Wine of Origin Scheme administered by SAWIS", maintained by VinPro with SAWIS. The same layer rounds 1 and 7 used.
- Re-fetched 2026-11-29 (all six layers, GeoJSON, outSR 4326). Checked against the copies earlier rounds stored: each of the 15 ZA units already in the repo, simplified the same way from today's fetch, matches its stored geometry (symmetric difference 0 for 13, 0.004% Robertson, 0.07% Elgin).
- **Licence: none stated** (licenseInfo and accessInformation empty). Public item. Must be cleared with SAWIS/VinPro before shipping, as for the earlier ZA regions.
- Status: no gazetted geometry exists; Wine of Origin schedules are written metes and bounds descriptions. This is the scheme administrator's published map, not a legal instrument.
- The dataset matches SAWIS, *Production areas defined in terms of the Wine of Origin Scheme*, February 2026 (https://www.sawis.co.za/cert/download/Production_areas_-_Eng_&_Afr_-_Feb26.pdf).
- Processing: make_valid, Douglas Peucker 100 m in a local equirectangular metre projection (lat0 -33.8), topology preserved, coordinates rounded to 5 decimals (`world_batch/za8/prep_units.py`).

## Unit
- unit_id ZA_district_calitzdorp: OBJECTID 4, attributes {"District": "Calitzdorp", "Distrik": "Calitzdorp", "Region": "Klein Karoo", "Streek": "Klein Karoo", "Geographic": "Western Cape", "Area": 1035.78726538}. Area 1029.1 km2, after simplification 1029.1 km2; Hausdorff 32 m; 1 part(s); valid True. Official units inside it (share of each inside): {"Groenfontein (ward)": 0.9989}. Overlap with ZA units already in the repo: none.

## Judgement calls
- Summary: hot and dry, likened to the Douro (WOSA, Calitzdorp tourism, SA Tourism, Business Day); "port capital" (WOSA, Calitzdorp tourism, The Citizen); Tinta Barocca and Touriga Nacional (SA Tourism, Calitzdorp tourism, WOSA, Business Day).
- Label note: "Port" no longer used (WOSA, SA Tourism, The Citizen); the reason is left out because the sources disagree (an agreement with Portugal, an EU ruling).
- Grapes: no planting figure; SAWIS's Klein Karoo area is not used for the district. **Tinta Barroca is a new catalogue grape** (VIVC prime name; "Tinta Barocca" is the South African spelling, kept as an alias, so wine lists match it).
- Style rule: every claim in the summary, label note and grape notes has two independent sources (one organisation counts once: all wosa.co.za pages are WOSA; Wesgro and Inside Guide are one; Decanter's articles are one). Quotes were gathered by research subagents from raw page or PDF text on 2026-11-29 (`world_batch/za8/research/`); the summaries were written from those quotes. Red scores and pairing null: no two sources give a level.

## Held back
- Souzão: named by WOSA and Business Day, but not in the catalogue; a new grape entry was not researched this round. Muscadel: one good source.
- The mid 1980s revival by Boplaas and De Krans (WOSA, Business Day): true to two sources, left out to keep the summary short.
- Gamka River valley: tourism site plus producer pages only. Rainfall 233 mm: one producer.
