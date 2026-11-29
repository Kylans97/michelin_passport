# Wellington (district): ZA_district_wellington

## Official hierarchy position
SAWIS Feb 2026: Greater Cape > Western Cape > Cape Coast > Coastal Region > Wellington (district) > wards Blouvlei, Bovlei, Groenberg, Limietberg, Mid-Berg River.

## Official text
- District by Board Notice 16 of 2012 (Gazette 35031, 17 Feb 2012), repealing GN R. 1063 of 1989 (then a ward); current text Board Notice 616 of 2024 (Gazette 50741, 31 May 2024). Wards by Board Notices 109, 110 (Gazette 40898, 9 June 2017), 116, 117, 118 (Gazette 40930, 23 June 2017). All read from gov.za PDFs.

## Boundary dataset
- Layer `Districts20260626` (layer 2) of the ArcGIS FeatureServer "WINE OF ORIGIN SYSTEM 20260626", https://services-eu1.arcgis.com/u4YTgbzxcollBKYL/arcgis/rest/services/WINE_OF_ORIGIN_SYSTEM_20260626/FeatureServer (item d038d5ed1b9e4e54b86be7da14cf97fb, owner heinrich_vinpro, 26 June 2026): boundaries "as demarcated under the Wine of Origin Scheme administered by SAWIS", maintained by VinPro with SAWIS. The same layer rounds 1 and 7 used.
- Re-fetched 2026-11-29 (all six layers, GeoJSON, outSR 4326). Checked against the copies earlier rounds stored: each of the 15 ZA units already in the repo, simplified the same way from today's fetch, matches its stored geometry (symmetric difference 0 for 13, 0.004% Robertson, 0.07% Elgin).
- **Licence: none stated** (licenseInfo and accessInformation empty). Public item. Must be cleared with SAWIS/VinPro before shipping, as for the earlier ZA regions.
- Status: no gazetted geometry exists; Wine of Origin schedules are written metes and bounds descriptions. This is the scheme administrator's published map, not a legal instrument.
- The dataset matches SAWIS, *Production areas defined in terms of the Wine of Origin Scheme*, February 2026 (https://www.sawis.co.za/cert/download/Production_areas_-_Eng_&_Afr_-_Feb26.pdf).
- Processing: make_valid, Douglas Peucker 100 m in a local equirectangular metre projection (lat0 -33.8), topology preserved, coordinates rounded to 5 decimals (`world_batch/za8/prep_units.py`).

## Unit
- unit_id ZA_district_wellington: OBJECTID 23, attributes {"District": "Wellington", "Distrik": "Wellington", "Region": "Coastal Region", "Streek": "Kusstreek", "Geographic": "Western Cape", "Area": 452.419299682}. Area 449.1 km2, after simplification 448.9 km2; Hausdorff 98 m; 1 part(s); valid True. Official units inside it (share of each inside): {"Mid-Berg River (ward)": 0.9997, "Limietberg (ward)": 0.9999, "Groenberg (ward)": 1.0, "Bovlei (ward)": 1.0, "Blouvlei (ward)": 0.9998}. Overlap with ZA units already in the repo: {"ZA_district_paarl": {"share_of_existing": 0.0, "share_of_new": 0.0}, "ZA_district_swartland": {"share_of_existing": 0.0, "share_of_new": 0.0001}}.

## Judgement calls
- Summary: Hawequa Mountains (WOSA, SA Tourism, Wesgro); snow on the peaks in winter (WOSA, SA Tourism); most of the country's vine cuttings (WOSA "over 85%", Wesgro "the majority", SA Tourism "more than 80%" for one nursery): stated without a share.
- Grapes: only Chenin Blanc, from WOSA's Wellington blog ("Chenin Blanc contributes 22%" of "over 4,500ha") and Bosman's own newsletter ("the most-planted varietal in the Wellington region"). **The second source is a single winery: weak.** SAWIS folds Wellington into its Paarl statistics area, so no official district figure exists.
- Bovlei note: Groenberg foothills (WOSA blog), toward Bainskloof (Sunday Times 2011).
- Style rule: every claim in the summary, label note and grape notes has two independent sources (one organisation counts once: all wosa.co.za pages are WOSA; Wesgro and Inside Guide are one; Decanter's articles are one). Quotes were gathered by research subagents from raw page or PDF text on 2026-11-29 (`world_batch/za8/research/`); the summaries were written from those quotes. Red scores and pairing null: no two sources give a level.

## Held back
- Hectares: 4,500 (WOSA blog) against about 4,200 (a page that could not be fetched). Not stated.
- Warm, dry climate: both quotes trace to one winery. Alluvial terraces: WOSA only. Granite soils: Groenberg area only.
- Pinotage, Shiraz, Cabernet Sauvignon: no two sources name them as main grapes. Producer counts conflict (30, 11, 13).
- Ward lines for Blouvlei, Groenberg, Limietberg, Mid-Berg River: no two sources.
