# Bot River (ward, Walker Bay district): ZA_ward_bot-river

## Official hierarchy position
SAWIS Feb 2026: Greater Cape > Western Cape > Cape Coast > Cape South Coast > Walker Bay (district) > Bot River/Botrivier (ward).

## Official text
- Notice 111 of 2007 (Gazette 30513, 30 Nov 2007), repealing Board Notice 48 of 2006; application Board Notice 96 of 2007 by the Botrivier Valley Vineyards Association.

## Boundary dataset
- Layer `Wards20260626` (layer 1) of the ArcGIS FeatureServer "WINE OF ORIGIN SYSTEM 20260626", https://services-eu1.arcgis.com/u4YTgbzxcollBKYL/arcgis/rest/services/WINE_OF_ORIGIN_SYSTEM_20260626/FeatureServer (item d038d5ed1b9e4e54b86be7da14cf97fb, owner heinrich_vinpro, 26 June 2026): boundaries "as demarcated under the Wine of Origin Scheme administered by SAWIS", maintained by VinPro with SAWIS. The same layer rounds 1 and 7 used.
- Re-fetched 2026-11-29 (all six layers, GeoJSON, outSR 4326). Checked against the copies earlier rounds stored: each of the 15 ZA units already in the repo, simplified the same way from today's fetch, matches its stored geometry (symmetric difference 0 for 13, 0.004% Robertson, 0.07% Elgin).
- **Licence: none stated** (licenseInfo and accessInformation empty). Public item. Must be cleared with SAWIS/VinPro before shipping, as for the earlier ZA regions.
- Status: no gazetted geometry exists; Wine of Origin schedules are written metes and bounds descriptions. This is the scheme administrator's published map, not a legal instrument.
- The dataset matches SAWIS, *Production areas defined in terms of the Wine of Origin Scheme*, February 2026 (https://www.sawis.co.za/cert/download/Production_areas_-_Eng_&_Afr_-_Feb26.pdf).
- Processing: make_valid, Douglas Peucker 100 m in a local equirectangular metre projection (lat0 -33.8), topology preserved, coordinates rounded to 5 decimals (`world_batch/za8/prep_units.py`).

## Unit
- unit_id ZA_ward_bot-river: OBJECTID 50, attributes {"Ward": "Bot River", "Wyk": "Botrivier", "District": "Walker Bay", "Distrik": "Walker Bay", "Region": "Cape South Coast", "Streek": "Kaap Suidkus", "Geographic": "Western Cape", "Area_ha": 21826.3235168}. Area 218.5 km2, after simplification 218.7 km2; Hausdorff 97 m; 1 part(s); valid True. Official units inside it (share of each inside): {"Walker Bay (district)": 0.2612}. Overlap with ZA units already in the repo: {"ZA_district_elgin": {"share_of_existing": 0.0002, "share_of_new": 0.0004}, "ZA_district_walker-bay": {"share_of_existing": 0.2611, "share_of_new": 0.9991}, "ZA_ward_upper-hemel-en-aarde-valley": {"share_of_existing": 0.0004, "share_of_new": 0.0001}}.

## Judgement calls
- A region of its own inside Walker Bay, as Hemel-en-Aarde was in round 7: the outline nests in Walker Bay (99.9% inside; 26% of Walker Bay), and Walker Bay keeps its appellation `wa_0063 Bot River`, so both the region and the appellation will be found by search. Not a duplicate row: no region named Bot River existed.
- Summary: lagoon to foothills (WOSA, SA Tourism, Wesgro; SA Tourism's wording tracks WOSA's, so Wesgro is the independent one); lagoon and sea breezes (WOSA, SA Tourism, Wesgro, Broadbent); shale (WOSA, SA Tourism, Wesgro, Broadbent); Chenin Blanc best known (SA Tourism "the star of the valley", WOSA lists it first, Broadbent).
- Grapes: no planting figure. Order by how the sources rank them, not by area: Chenin Blanc, Sauvignon Blanc, Shiraz (WOSA, SA Tourism, Wesgro).
- Style rule: every claim in the summary, label note and grape notes has two independent sources (one organisation counts once: all wosa.co.za pages are WOSA; Wesgro and Inside Guide are one; Decanter's articles are one). Quotes were gathered by research subagents from raw page or PDF text on 2026-11-29 (`world_batch/za8/research/`); the summaries were written from those quotes. Red scores and pairing null: no two sources give a level.

## Held back
- Pinotage: WOSA lists it, SA Tourism says "small quantities". Left out. Pinot Noir, Cabernet Sauvignon, Mourvèdre: one source each.
- "Frost free winters": SA Tourism only.
- The Bot River wine route site (botriverwines.com) carries injected spam links and looks compromised; not used.
