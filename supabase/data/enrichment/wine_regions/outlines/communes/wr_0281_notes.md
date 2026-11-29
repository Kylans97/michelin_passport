# Plettenberg Bay (district): ZA_district_plettenberg-bay

## Official hierarchy position
SAWIS Feb 2026: Greater Cape > Western Cape > Cape Coast > Cape South Coast > Plettenberg Bay/Plettenbergbaai (district), no wards.

## Official text
- Board Notice 8 of 2006 (Gazette 28552, 3 Mar 2006).

## Boundary dataset
- Layer `Districts20260626` (layer 2) of the ArcGIS FeatureServer "WINE OF ORIGIN SYSTEM 20260626", https://services-eu1.arcgis.com/u4YTgbzxcollBKYL/arcgis/rest/services/WINE_OF_ORIGIN_SYSTEM_20260626/FeatureServer (item d038d5ed1b9e4e54b86be7da14cf97fb, owner heinrich_vinpro, 26 June 2026): boundaries "as demarcated under the Wine of Origin Scheme administered by SAWIS", maintained by VinPro with SAWIS. The same layer rounds 1 and 7 used.
- Re-fetched 2026-11-29 (all six layers, GeoJSON, outSR 4326). Checked against the copies earlier rounds stored: each of the 15 ZA units already in the repo, simplified the same way from today's fetch, matches its stored geometry (symmetric difference 0 for 13, 0.004% Robertson, 0.07% Elgin).
- **Licence: none stated** (licenseInfo and accessInformation empty). Public item. Must be cleared with SAWIS/VinPro before shipping, as for the earlier ZA regions.
- Status: no gazetted geometry exists; Wine of Origin schedules are written metes and bounds descriptions. This is the scheme administrator's published map, not a legal instrument.
- The dataset matches SAWIS, *Production areas defined in terms of the Wine of Origin Scheme*, February 2026 (https://www.sawis.co.za/cert/download/Production_areas_-_Eng_&_Afr_-_Feb26.pdf).
- Processing: make_valid, Douglas Peucker 100 m in a local equirectangular metre projection (lat0 -33.8), topology preserved, coordinates rounded to 5 decimals (`world_batch/za8/prep_units.py`).

## Unit
- unit_id ZA_district_plettenberg-bay: OBJECTID 17, attributes {"District": "Plettenberg Bay", "Distrik": "Plettenbergbaai", "Region": "Cape South Coast", "Streek": "Kaap Suidkus", "Geographic": "Western Cape", "Area": 342.062636038}. Area 341.2 km2, after simplification 341.6 km2; Hausdorff 100 m; 1 part(s); valid True. Official units inside it (share of each inside): {}. Overlap with ZA units already in the repo: none.

## Judgement calls
- Summary: first vines 2000 at Bramon (WOSA, The Citizen, Knysna-Plett Herald); about 3 km from the sea, cooled by breezes (WOSA, The Citizen, Wesgro/Inside Guide, G&G); Harkerville to The Crags (Wesgro/Inside Guide, The Citizen; WOSA's "20 km east" describes The Crags only); Sauvignon Blanc (all); Cap Classique (Wesgro/Inside Guide, The Citizen, Knysna-Plett Herald).
- Grapes: no planting figure. Sauvignon Blanc first is well supported; Chardonnay and Pinot Noir from G&G and the Herald's producer list, order between them not established.
- Style rule: every claim in the summary, label note and grape notes has two independent sources (one organisation counts once: all wosa.co.za pages are WOSA; Wesgro and Inside Guide are one; Decanter's articles are one). Quotes were gathered by research subagents from raw page or PDF text on 2026-11-29 (`world_batch/za8/research/`); the summaries were written from those quotes. Red scores and pairing null: no two sources give a level.

## Held back
- 58 ha (The Citizen, one producer quoted); "the country's smallest wine of origin region" (Inside Guide only, and wards are smaller); "high carbon content of the soils" (WOSA only).
