# Cape Agulhas (district): ZA_district_cape-agulhas

## Official hierarchy position
SAWIS Feb 2026: Greater Cape > Western Cape > Cape Coast > Cape South Coast > Cape Agulhas/Kaap Agulhas (district) > ward Elim.

## Official text
- District: Board Notice 105 of 2004 (Gazette 26896, 22 Oct 2004). Elim: Board Notice 34 of 2007 (Gazette 29747, 5 Apr 2007), repealing notices of 2000 (or 2002) and 2004.

## Boundary dataset
- Layer `Districts20260626` (layer 2) of the ArcGIS FeatureServer "WINE OF ORIGIN SYSTEM 20260626", https://services-eu1.arcgis.com/u4YTgbzxcollBKYL/arcgis/rest/services/WINE_OF_ORIGIN_SYSTEM_20260626/FeatureServer (item d038d5ed1b9e4e54b86be7da14cf97fb, owner heinrich_vinpro, 26 June 2026): boundaries "as demarcated under the Wine of Origin Scheme administered by SAWIS", maintained by VinPro with SAWIS. The same layer rounds 1 and 7 used.
- Re-fetched 2026-11-29 (all six layers, GeoJSON, outSR 4326). Checked against the copies earlier rounds stored: each of the 15 ZA units already in the repo, simplified the same way from today's fetch, matches its stored geometry (symmetric difference 0 for 13, 0.004% Robertson, 0.07% Elgin).
- **Licence: none stated** (licenseInfo and accessInformation empty). Public item. Must be cleared with SAWIS/VinPro before shipping, as for the earlier ZA regions.
- Status: no gazetted geometry exists; Wine of Origin schedules are written metes and bounds descriptions. This is the scheme administrator's published map, not a legal instrument.
- The dataset matches SAWIS, *Production areas defined in terms of the Wine of Origin Scheme*, February 2026 (https://www.sawis.co.za/cert/download/Production_areas_-_Eng_&_Afr_-_Feb26.pdf).
- Processing: make_valid, Douglas Peucker 100 m in a local equirectangular metre projection (lat0 -33.8), topology preserved, coordinates rounded to 5 decimals (`world_batch/za8/prep_units.py`).

## Unit
- unit_id ZA_district_cape-agulhas: OBJECTID 13, attributes {"District": "Cape Agulhas", "Distrik": "Kaap Agulhas", "Region": "Cape South Coast", "Streek": "Kaap Suidkus", "Geographic": "Western Cape", "Area": 1267.53100242}. Area 1275.0 km2, after simplification 1275.2 km2; Hausdorff 97 m; 1 part(s); valid True. Official units inside it (share of each inside): {"Elim (ward)": 1.0}. Overlap with ZA units already in the repo: none.

## Judgement calls
- Summary: near Cape Agulhas, most vines in Elim (WOSA, Gilbert & Gaillard, wineanorak); strong cool sea winds (WOSA, wineanorak, G&G, SA Tourism, Decanter); low yields (Decanter, wineanorak); ferricrete, shale and quartzite (wineanorak, G&G, Decanter); Sauvignon Blanc signature with Semillon and Shiraz (WOSA, G&G, Decanter).
- Grapes: no planting figure; order as WOSA and G&G list them.
- Style rule: every claim in the summary, label note and grape notes has two independent sources (one organisation counts once: all wosa.co.za pages are WOSA; Wesgro and Inside Guide are one; Decanter's articles are one). Quotes were gathered by research subagents from raw page or PDF text on 2026-11-29 (`world_batch/za8/research/`); the summaries were written from those quotes. Red scores and pairing null: no two sources give a level.

## Held back
- Decanter's Agulhas Wine Triangle hectares (284 ha, Sauvignon Blanc 118.4 ha) cover a producers' group across several WO units, not this district. Not used.
- "Coldest region" (wineanorak only). First vines 1996 or 1998: conflict. Elim's first notice: 2000 or 2002, conflict in later gazettes.
- **wineanorak puts Elim in the Overberg district**, against the 2004 notice and SAWIS. Not used for the hierarchy.
