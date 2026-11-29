# Bamboes Bay (ward, no district): ZA_ward_bamboes-bay

## Official hierarchy position
SAWIS Feb 2026: Greater Cape > Western Cape > Cape Coast > Coastal Region > Cape West Coast (subregion) > Bamboes Bay/Bamboesbaai (ward, no district).

## Official text
- Defining notice not located. Named as a ward of the Coastal Region in Board Notice 11 of 2019 (Gazette 42217) and in the Cape West Coast subregion's Board Notice 13 of 2020 (Gazette 43050).

## Boundary dataset
- Layer `Wards20260626` (layer 1) of the ArcGIS FeatureServer "WINE OF ORIGIN SYSTEM 20260626", https://services-eu1.arcgis.com/u4YTgbzxcollBKYL/arcgis/rest/services/WINE_OF_ORIGIN_SYSTEM_20260626/FeatureServer (item d038d5ed1b9e4e54b86be7da14cf97fb, owner heinrich_vinpro, 26 June 2026): boundaries "as demarcated under the Wine of Origin Scheme administered by SAWIS", maintained by VinPro with SAWIS. The same layer rounds 1 and 7 used.
- Re-fetched 2026-11-29 (all six layers, GeoJSON, outSR 4326). Checked against the copies earlier rounds stored: each of the 15 ZA units already in the repo, simplified the same way from today's fetch, matches its stored geometry (symmetric difference 0 for 13, 0.004% Robertson, 0.07% Elgin).
- **Licence: none stated** (licenseInfo and accessInformation empty). Public item. Must be cleared with SAWIS/VinPro before shipping, as for the earlier ZA regions.
- Status: no gazetted geometry exists; Wine of Origin schedules are written metes and bounds descriptions. This is the scheme administrator's published map, not a legal instrument.
- The dataset matches SAWIS, *Production areas defined in terms of the Wine of Origin Scheme*, February 2026 (https://www.sawis.co.za/cert/download/Production_areas_-_Eng_&_Afr_-_Feb26.pdf).
- Processing: make_valid, Douglas Peucker 100 m in a local equirectangular metre projection (lat0 -33.8), topology preserved, coordinates rounded to 5 decimals (`world_batch/za8/prep_units.py`).

## Unit
- unit_id ZA_ward_bamboes-bay: OBJECTID 45, attributes {"Ward": "Bamboes Bay", "Wyk": "Bamboesbaai", "District": "None", "Distrik": "Geen", "Region": "Coastal Region", "Streek": "Kusstreek", "Geographic": "Western Cape", "Area_ha": 4729.50816264}. Area 46.1 km2, after simplification 45.9 km2; Hausdorff 98 m; 1 part(s); valid True. Official units inside it (share of each inside): {}. Overlap with ZA units already in the repo: none.

## Judgement calls
- Summary: smallest WO ward (WOSA's Fryer's Cove blog, Decanter 2022); a few hundred metres from the sea (WOSA 500 m, Decanter 600 m: no figure stated); near Doringbaai (WOSA, Decanter); Sauvignon Blanc (WOSA, Decanter, SA Tourism); kelp, salty character (WOSA, Decanter).
- Grapes: Sauvignon Blanc and Pinot Noir, both named by WOSA and Decanter. No planting figure.
- The unit is 46 km2 on the map (the ward), against about 9 to 10 ha of vines.
- Style rule: every claim in the summary, label note and grape notes has two independent sources (one organisation counts once: all wosa.co.za pages are WOSA; Wesgro and Inside Guide are one; Decanter's articles are one). Quotes were gathered by research subagents from raw page or PDF text on 2026-11-29 (`world_batch/za8/research/`); the summaries were written from those quotes. Red scores and pairing null: no two sources give a level.

## Held back
- Vineyard size: 10 ha (Decanter) against 8.65 ha (WOSA blog). First planted 1999: WOSA only. Only one producer (Fryer's Cove): not stated by either source.
