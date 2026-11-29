# Worcester (district): ZA_district_worcester

## Official hierarchy position
SAWIS Feb 2026: Greater Cape > Western Cape > Breede River Valley > Worcester (district) > wards Hex River Valley, Keeromsberg, Moordkuil, Nuy, Rooikrans, Scherpenheuvel, Stettyn.

## Official text
- Defining notice not located. Breedekloof was cut from Worcester after the 2006 application (Board Notice 31 of 2006). Newer wards: Keeromsberg and Rooikrans (Board Notices 485 and 487 of 2023), Moordkuil (Board Notice 614 of 2024).

## Boundary dataset
- Layer `Districts20260626` (layer 2) of the ArcGIS FeatureServer "WINE OF ORIGIN SYSTEM 20260626", https://services-eu1.arcgis.com/u4YTgbzxcollBKYL/arcgis/rest/services/WINE_OF_ORIGIN_SYSTEM_20260626/FeatureServer (item d038d5ed1b9e4e54b86be7da14cf97fb, owner heinrich_vinpro, 26 June 2026): boundaries "as demarcated under the Wine of Origin Scheme administered by SAWIS", maintained by VinPro with SAWIS. The same layer rounds 1 and 7 used.
- Re-fetched 2026-11-29 (all six layers, GeoJSON, outSR 4326). Checked against the copies earlier rounds stored: each of the 15 ZA units already in the repo, simplified the same way from today's fetch, matches its stored geometry (symmetric difference 0 for 13, 0.004% Robertson, 0.07% Elgin).
- **Licence: none stated** (licenseInfo and accessInformation empty). Public item. Must be cleared with SAWIS/VinPro before shipping, as for the earlier ZA regions.
- Status: no gazetted geometry exists; Wine of Origin schedules are written metes and bounds descriptions. This is the scheme administrator's published map, not a legal instrument.
- The dataset matches SAWIS, *Production areas defined in terms of the Wine of Origin Scheme*, February 2026 (https://www.sawis.co.za/cert/download/Production_areas_-_Eng_&_Afr_-_Feb26.pdf).
- Processing: make_valid, Douglas Peucker 100 m in a local equirectangular metre projection (lat0 -33.8), topology preserved, coordinates rounded to 5 decimals (`world_batch/za8/prep_units.py`).

## Unit
- unit_id ZA_district_worcester: OBJECTID 15, attributes {"District": "Worcester", "Distrik": "Worcester", "Region": "Breede River Valley", "Streek": "Breëriviervallei", "Geographic": "Western Cape", "Area": 3181.01110144}. Area 3159.1 km2, after simplification 3160.2 km2; Hausdorff 98 m; 1 part(s); valid True. Official units inside it (share of each inside): {"Nuy (ward)": 1.0, "Scherpenheuvel (ward)": 1.0, "Hex River Valley (ward)": 1.0, "Stettyn (ward)": 0.9989, "Moordkuil (ward)": 1.0, "Rooikrans (ward)": 1.0, "Keeromsberg (ward)": 1.0}. Overlap with ZA units already in the repo: {"ZA_district_robertson": {"share_of_existing": 0.0, "share_of_new": 0.0}, "ZA_district_breedekloof": {"share_of_existing": 0.0001, "share_of_new": 0.0}}.

## Judgement calls
- Summary: hot, dry, irrigated from the Breede (WOSA Terroir Talk, SA Tourism, Berry Bros); Hex River Mountains (WOSA, SA Tourism); brandy (WOSA, Berry Bros); co-operatives and bulk wine (WOSA, SA Tourism, Berry Bros); mainly white (SAWIS 2025, WOSA).
- Grapes: SAWIS 2025, "Worcester" statistics area, 6,408 ha: Chenin Blanc 1,753, Colombard 1,047, Sauvignon Blanc 796, Chardonnay 459, Pinotage 444, Shiraz 363. The statistics area is matched to the district by name and by the 2025 SAWIS statistical districts map, as round 7 did for Breedekloof; SAWIS does not say in words that they coincide. WOSA's shares (27%, 16%, 12%, 7%) equal SAWIS's and are probably quoted from it.
- Style rule: every claim in the summary, label note and grape notes has two independent sources (one organisation counts once: all wosa.co.za pages are WOSA; Wesgro and Inside Guide are one; Decanter's articles are one). Quotes were gathered by research subagents from raw page or PDF text on 2026-11-29 (`world_batch/za8/research/`); the summaries were written from those quotes. Red scores and pairing null: no two sources give a level.

## Held back
- "Just under 20 000 hectares, the largest district" (WOSA) and "just over 20% of South Africa's vineyards" (Berry Bros): contradicted by SAWIS 2025 (6,404 ha); they very probably predate the Breedekloof split. Not used.
- "Largest distillery of its kind in the southern hemisphere", spring frost: WOSA only. Ward one liners: one source each (WOSA Terroir Talk), so the appellations carry the plain official note.
