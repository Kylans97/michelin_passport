# Darling (district): ZA_district_darling

## Official hierarchy position
SAWIS Feb 2026: Greater Cape > Western Cape > Cape Coast > Coastal Region > Cape West Coast (subregion) > Darling (district) > ward Groenekloof.

## Official text
- Board Notice 56 of 2003 (Gazette 25164, 11 July 2003), amended by Board Notice 121 of 2017 (Gazette 40945, 30 June 2017; Afrikaans text read). Groenekloof's own notice not located (WOSA's Darling blog: delimited in 1978 within the Swartland, one source).

## Boundary dataset
- Layer `Districts20260626` (layer 2) of the ArcGIS FeatureServer "WINE OF ORIGIN SYSTEM 20260626", https://services-eu1.arcgis.com/u4YTgbzxcollBKYL/arcgis/rest/services/WINE_OF_ORIGIN_SYSTEM_20260626/FeatureServer (item d038d5ed1b9e4e54b86be7da14cf97fb, owner heinrich_vinpro, 26 June 2026): boundaries "as demarcated under the Wine of Origin Scheme administered by SAWIS", maintained by VinPro with SAWIS. The same layer rounds 1 and 7 used.
- Re-fetched 2026-11-29 (all six layers, GeoJSON, outSR 4326). Checked against the copies earlier rounds stored: each of the 15 ZA units already in the repo, simplified the same way from today's fetch, matches its stored geometry (symmetric difference 0 for 13, 0.004% Robertson, 0.07% Elgin).
- **Licence: none stated** (licenseInfo and accessInformation empty). Public item. Must be cleared with SAWIS/VinPro before shipping, as for the earlier ZA regions.
- Status: no gazetted geometry exists; Wine of Origin schedules are written metes and bounds descriptions. This is the scheme administrator's published map, not a legal instrument.
- The dataset matches SAWIS, *Production areas defined in terms of the Wine of Origin Scheme*, February 2026 (https://www.sawis.co.za/cert/download/Production_areas_-_Eng_&_Afr_-_Feb26.pdf).
- Processing: make_valid, Douglas Peucker 100 m in a local equirectangular metre projection (lat0 -33.8), topology preserved, coordinates rounded to 5 decimals (`world_batch/za8/prep_units.py`).

## Unit
- unit_id ZA_district_darling: OBJECTID 7, attributes {"District": "Darling", "Distrik": "Darling", "Region": "Coastal Region", "Streek": "Kusstreek", "Geographic": "Western Cape", "Area": 668.275284848}. Area 661.6 km2, after simplification 661.7 km2; Hausdorff 98 m; 1 part(s); valid True. Official units inside it (share of each inside): {"Groenekloof (ward)": 0.9998}. Overlap with ZA units already in the repo: none.

## Judgement calls
- Summary: Atlantic breezes (WOSA blog, SA Tourism, Wesgro); morning mist or fog (SA Tourism, Wesgro); dryland bush vines inland (winemag 2017, SA Tourism); Sauvignon Blanc above all from Groenekloof (WOSA, winemag, SA Tourism, Wesgro).
- Label note "part of the Swartland until 2003": WOSA blog and winemag, plus the 2003 notice.
- Grapes: the only district with planting figures from two sources: winemag 2017 (Sauvignon Blanc 514 ha, Cabernet Sauvignon 491 ha of 2,632) and Decanter 2022 citing the West Coast Wine Route and Vinpro (570 ha, 470 ha of 2,753; Shiraz 424 ha third). Shiraz third is Decanter only, but Shiraz as a Darling grape is also SA Tourism. SAWIS folds Darling into its Swartland statistics area.
- Style rule: every claim in the summary, label note and grape notes has two independent sources (one organisation counts once: all wosa.co.za pages are WOSA; Wesgro and Inside Guide are one; Decanter's articles are one). Quotes were gathered by research subagents from raw page or PDF text on 2026-11-29 (`world_batch/za8/research/`); the summaries were written from those quotes. Red scores and pairing null: no two sources give a level.

## Held back
- Soils: SA Tourism "lime-rich, red-clay" against Decanter "decomposed granite, Oakleaf, sand, loam". Left out.
- Pinotage as a main grape: SA Tourism only. Old vine Chenin and Cinsault: present, not main.
