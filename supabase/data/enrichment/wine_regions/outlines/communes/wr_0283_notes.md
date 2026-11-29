# Klein Karoo (region): ZA_region_klein-karoo

## Official hierarchy position
SAWIS Feb 2026: Greater Cape > Western Cape > Klein Karoo (region) > districts Calitzdorp (ward Groenfontein) and Langeberg-Garcia; wards in no district Cango Valley, Koo Plateau, Montagu, Outeniqua, Tradouw, Tradouw Highlands, Upper Langkloof.

## Official text
- Region's defining notice not located.

## Boundary dataset
- Layer `Regions20260626` (layer 4) of the ArcGIS FeatureServer "WINE OF ORIGIN SYSTEM 20260626", https://services-eu1.arcgis.com/u4YTgbzxcollBKYL/arcgis/rest/services/WINE_OF_ORIGIN_SYSTEM_20260626/FeatureServer (item d038d5ed1b9e4e54b86be7da14cf97fb, owner heinrich_vinpro, 26 June 2026): boundaries "as demarcated under the Wine of Origin Scheme administered by SAWIS", maintained by VinPro with SAWIS. The same layer rounds 1 and 7 used.
- Re-fetched 2026-11-29 (all six layers, GeoJSON, outSR 4326). Checked against the copies earlier rounds stored: each of the 15 ZA units already in the repo, simplified the same way from today's fetch, matches its stored geometry (symmetric difference 0 for 13, 0.004% Robertson, 0.07% Elgin).
- **Licence: none stated** (licenseInfo and accessInformation empty). Public item. Must be cleared with SAWIS/VinPro before shipping, as for the earlier ZA regions.
- Status: no gazetted geometry exists; Wine of Origin schedules are written metes and bounds descriptions. This is the scheme administrator's published map, not a legal instrument.
- The dataset matches SAWIS, *Production areas defined in terms of the Wine of Origin Scheme*, February 2026 (https://www.sawis.co.za/cert/download/Production_areas_-_Eng_&_Afr_-_Feb26.pdf).
- Processing: make_valid, Douglas Peucker 100 m in a local equirectangular metre projection (lat0 -33.8), topology preserved, coordinates rounded to 5 decimals (`world_batch/za8/prep_units.py`).

## Unit
- unit_id ZA_region_klein-karoo: OBJECTID 5, attributes {"Region": "Klein Karoo", "Streek": "Klein Karoo", "Area_in_km2": 17397.284361870894}. Area 17260.7 km2, after simplification 17258.7 km2; Hausdorff 99 m; 1 part(s); valid True. Official units inside it (share of each inside): {"Montagu (ward)": 1.0, "Tradouw (ward)": 1.0, "Outeniqua (ward)": 0.9967, "Upper Langkloof (ward)": 0.998, "Tradouw Highlands (ward)": 1.0, "Cango Valley (ward)": 0.9948, "Koo Plateau (ward)": 0.9997, "Groenfontein (ward)": 1.0, "Calitzdorp (district)": 1.0, "Langeberg-Garcia (district)": 1.0}. Overlap with ZA units already in the repo: {"ZA_district_robertson": {"share_of_existing": 0.0002, "share_of_new": 0.0}}.

## Judgement calls
- A region row, the first above district level in ZA, because most of its wards belong to no district and the region is the name on labels and in every source. Calitzdorp is drawn inside it as well (nested, as Hemel-en-Aarde in Walker Bay).
- Summary: Route 62 between the Swartberg and Langeberg (WOSA, SA Tourism, Wesgro); kloofs, valleys, rivers (WOSA, SA Tourism); sweet Muscat wines and port style wines (WOSA, SA Tourism, Wesgro); pot still brandy (WOSA, SA Tourism); Chenin focus (WOSA, Wesgro).
- Grapes: SAWIS 2025, "Klein Karoo" statistics area, 1,974 ha: Colombard 714, Chenin Blanc 441, Muscat d'Alexandrie 94, Sauvignon Blanc 77, Shiraz 76, Chardonnay 65. Matched by name and the SAWIS map, as Worcester.
- Style rule: every claim in the summary, label note and grape notes has two independent sources (one organisation counts once: all wosa.co.za pages are WOSA; Wesgro and Inside Guide are one; Decanter's articles are one). Quotes were gathered by research subagents from raw page or PDF text on 2026-11-29 (`world_batch/za8/research/`); the summaries were written from those quotes. Red scores and pairing null: no two sources give a level.

## Held back
- Red Muscadel (66 ha) and SAWIS's "Muscat blanc" (60 ha): left out. The catalogue has Muscat à Petits Grains Rouges and Muscat Blanc à Petits Grains, but no source read ties SAWIS's names to them; matching would be a guess.
- Colombard leads by area but no prose source mentions it; listed from SAWIS only, without a note.
- "Semi arid": SA Tourism only. Ward one liners: one source each or none.
