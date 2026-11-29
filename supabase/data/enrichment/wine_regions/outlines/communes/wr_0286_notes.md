# Piekenierskloof (ward, Citrusdal Mountain district): ZA_ward_piekenierskloof

## Official hierarchy position
SAWIS Feb 2026: Greater Cape > Western Cape > Olifants River > Citrusdal Mountain (district) > Piekenierskloof (ward).

## Official text
- Defining notice not located. Citrusdal Mountain application: Notice 44 of 2003.

## Boundary dataset
- Layer `Wards20260626` (layer 1) of the ArcGIS FeatureServer "WINE OF ORIGIN SYSTEM 20260626", https://services-eu1.arcgis.com/u4YTgbzxcollBKYL/arcgis/rest/services/WINE_OF_ORIGIN_SYSTEM_20260626/FeatureServer (item d038d5ed1b9e4e54b86be7da14cf97fb, owner heinrich_vinpro, 26 June 2026): boundaries "as demarcated under the Wine of Origin Scheme administered by SAWIS", maintained by VinPro with SAWIS. The same layer rounds 1 and 7 used.
- Re-fetched 2026-11-29 (all six layers, GeoJSON, outSR 4326). Checked against the copies earlier rounds stored: each of the 15 ZA units already in the repo, simplified the same way from today's fetch, matches its stored geometry (symmetric difference 0 for 13, 0.004% Robertson, 0.07% Elgin).
- **Licence: none stated** (licenseInfo and accessInformation empty). Public item. Must be cleared with SAWIS/VinPro before shipping, as for the earlier ZA regions.
- Status: no gazetted geometry exists; Wine of Origin schedules are written metes and bounds descriptions. This is the scheme administrator's published map, not a legal instrument.
- The dataset matches SAWIS, *Production areas defined in terms of the Wine of Origin Scheme*, February 2026 (https://www.sawis.co.za/cert/download/Production_areas_-_Eng_&_Afr_-_Feb26.pdf).
- Processing: make_valid, Douglas Peucker 100 m in a local equirectangular metre projection (lat0 -33.8), topology preserved, coordinates rounded to 5 decimals (`world_batch/za8/prep_units.py`).

## Unit
- unit_id ZA_ward_piekenierskloof: OBJECTID 11, attributes {"Ward": "Piekenierskloof", "Wyk": "Piekenierskloof", "District": "Citrusdal Mountain", "Distrik": "Citrusdalberg", "Region": "Olifants River", "Streek": "Olifantsrivier", "Geographic": "Western Cape", "Area_ha": 19731.3667912}. Area 193.6 km2, after simplification 193.7 km2; Hausdorff 96 m; 1 part(s); valid True. Official units inside it (share of each inside): {"Citrusdal Mountain (district)": 0.2664}. Overlap with ZA units already in the repo: {"ZA_district_swartland": {"share_of_existing": 0.0, "share_of_new": 0.0001}}.

## Judgement calls
- A region of its own inside Olifants River (nested), as the brief asked; Olifants River also lists it as an appellation.
- Summary: plateau at 650 to 700 m (winemag 2025) and up to 750 m (Decanter 2022): stated as "about 650 to 750 metres"; sandstone, sandy soils (winemag, Decanter); citrus and rooibos (winemag, Decanter); old dry farmed bush vine Grenache (winemag, Decanter).
- Grape: Grenache 92 ha in 2025 (winemag "92 ha", Decanter 2025 "92.21ha").
- Style rule: every claim in the summary, label note and grape notes has two independent sources (one organisation counts once: all wosa.co.za pages are WOSA; Wesgro and Inside Guide are one; Decanter's articles are one). Quotes were gathered by research subagents from raw page or PDF text on 2026-11-29 (`world_batch/za8/research/`); the summaries were written from those quotes. Red scores and pairing null: no two sources give a level.

## Held back
- "South Africa's oldest Grenache": Decanter's own article puts the oldest block in the Swartland (1952). Left out. "Largest concentration of old dryland Grenache": Decanter only. Total plantings "just over 500 ha": winemag only. Other grapes: one source each.
