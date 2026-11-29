"""Writes round8/za8/<slug>_notes.md, in the layout of round 7's notes."""
import json
import pathlib
import sys

OUT = pathlib.Path(sys.argv[1]) / 'round8' / 'za8'
U = json.load(open(OUT / 'units.json', encoding='utf-8'))
SERVICE = ('https://services-eu1.arcgis.com/u4YTgbzxcollBKYL/arcgis/rest/'
           'services/WINE_OF_ORIGIN_SYSTEM_20260626/FeatureServer')
LAYER = {1: 'Wards20260626', 2: 'Districts20260626', 4: 'Regions20260626'}

DATASET = f"""## Boundary dataset
- Layer `{{layer}}` (layer {{n}}) of the ArcGIS FeatureServer "WINE OF ORIGIN SYSTEM 20260626", {SERVICE} (item d038d5ed1b9e4e54b86be7da14cf97fb, owner heinrich_vinpro, 26 June 2026): boundaries "as demarcated under the Wine of Origin Scheme administered by SAWIS", maintained by VinPro with SAWIS. The same layer rounds 1 and 7 used.
- Re-fetched 2026-11-29 (all six layers, GeoJSON, outSR 4326). Checked against the copies earlier rounds stored: each of the 15 ZA units already in the repo, simplified the same way from today's fetch, matches its stored geometry (symmetric difference 0 for 13, 0.004% Robertson, 0.07% Elgin).
- **Licence: none stated** (licenseInfo and accessInformation empty). Public item. Must be cleared with SAWIS/VinPro before shipping, as for the earlier ZA regions.
- Status: no gazetted geometry exists; Wine of Origin schedules are written metes and bounds descriptions. This is the scheme administrator's published map, not a legal instrument.
- The dataset matches SAWIS, *Production areas defined in terms of the Wine of Origin Scheme*, February 2026 (https://www.sawis.co.za/cert/download/Production_areas_-_Eng_&_Afr_-_Feb26.pdf).
- Processing: make_valid, Douglas Peucker 100 m in a local equirectangular metre projection (lat0 -33.8), topology preserved, coordinates rounded to 5 decimals (`world_batch/za8/prep_units.py`).
"""

STYLE_RULE = ("- Style rule: every claim in the summary, label note and grape notes has two "
              "independent sources (one organisation counts once: all wosa.co.za pages are "
              "WOSA; Wesgro and Inside Guide are one; Decanter's articles are one). Quotes were "
              "gathered by research subagents from raw page or PDF text on 2026-11-29 "
              "(`world_batch/za8/research/`); the summaries were written "
              "from those quotes. Red scores and pairing null: no two sources give a level.")

TEXT = {
    'wellington': dict(
        title='Wellington (district)',
        hierarchy='Greater Cape > Western Cape > Cape Coast > Coastal Region > Wellington (district) > wards Blouvlei, Bovlei, Groenberg, Limietberg, Mid-Berg River.',
        official='- District by Board Notice 16 of 2012 (Gazette 35031, 17 Feb 2012), repealing GN R. 1063 of 1989 (then a ward); current text Board Notice 616 of 2024 (Gazette 50741, 31 May 2024). Wards by Board Notices 109, 110 (Gazette 40898, 9 June 2017), 116, 117, 118 (Gazette 40930, 23 June 2017). All read from gov.za PDFs.',
        calls='- Summary: Hawequa Mountains (WOSA, SA Tourism, Wesgro); snow on the peaks in winter (WOSA, SA Tourism); most of the country\'s vine cuttings (WOSA "over 85%", Wesgro "the majority", SA Tourism "more than 80%" for one nursery): stated without a share.\n- Grapes: only Chenin Blanc, from WOSA\'s Wellington blog ("Chenin Blanc contributes 22%" of "over 4,500ha") and Bosman\'s own newsletter ("the most-planted varietal in the Wellington region"). **The second source is a single winery: weak.** SAWIS folds Wellington into its Paarl statistics area, so no official district figure exists.\n- Bovlei note: Groenberg foothills (WOSA blog), toward Bainskloof (Sunday Times 2011).',
        held='- Hectares: 4,500 (WOSA blog) against about 4,200 (a page that could not be fetched). Not stated.\n- Warm, dry climate: both quotes trace to one winery. Alluvial terraces: WOSA only. Granite soils: Groenberg area only.\n- Pinotage, Shiraz, Cabernet Sauvignon: no two sources name them as main grapes. Producer counts conflict (30, 11, 13).\n- Ward lines for Blouvlei, Groenberg, Limietberg, Mid-Berg River: no two sources.'),
    'darling': dict(
        title='Darling (district)',
        hierarchy='Greater Cape > Western Cape > Cape Coast > Coastal Region > Cape West Coast (subregion) > Darling (district) > ward Groenekloof.',
        official='- Board Notice 56 of 2003 (Gazette 25164, 11 July 2003), amended by Board Notice 121 of 2017 (Gazette 40945, 30 June 2017; Afrikaans text read). Groenekloof\'s own notice not located (WOSA\'s Darling blog: delimited in 1978 within the Swartland, one source).',
        calls='- Summary: Atlantic breezes (WOSA blog, SA Tourism, Wesgro); morning mist or fog (SA Tourism, Wesgro); dryland bush vines inland (winemag 2017, SA Tourism); Sauvignon Blanc above all from Groenekloof (WOSA, winemag, SA Tourism, Wesgro).\n- Label note "part of the Swartland until 2003": WOSA blog and winemag, plus the 2003 notice.\n- Grapes: the only district with planting figures from two sources: winemag 2017 (Sauvignon Blanc 514 ha, Cabernet Sauvignon 491 ha of 2,632) and Decanter 2022 citing the West Coast Wine Route and Vinpro (570 ha, 470 ha of 2,753; Shiraz 424 ha third). Shiraz third is Decanter only, but Shiraz as a Darling grape is also SA Tourism. SAWIS folds Darling into its Swartland statistics area.',
        held='- Soils: SA Tourism "lime-rich, red-clay" against Decanter "decomposed granite, Oakleaf, sand, loam". Left out.\n- Pinotage as a main grape: SA Tourism only. Old vine Chenin and Cinsault: present, not main.'),
    'bot-river': dict(
        title='Bot River (ward, Walker Bay district)',
        hierarchy='Greater Cape > Western Cape > Cape Coast > Cape South Coast > Walker Bay (district) > Bot River/Botrivier (ward).',
        official='- Notice 111 of 2007 (Gazette 30513, 30 Nov 2007), repealing Board Notice 48 of 2006; application Board Notice 96 of 2007 by the Botrivier Valley Vineyards Association.',
        calls='- A region of its own inside Walker Bay, as Hemel-en-Aarde was in round 7: the outline nests in Walker Bay (99.9% inside; 26% of Walker Bay), and Walker Bay keeps its appellation `wa_0063 Bot River`, so both the region and the appellation will be found by search. Not a duplicate row: no region named Bot River existed.\n- Summary: lagoon to foothills (WOSA, SA Tourism, Wesgro; SA Tourism\'s wording tracks WOSA\'s, so Wesgro is the independent one); lagoon and sea breezes (WOSA, SA Tourism, Wesgro, Broadbent); shale (WOSA, SA Tourism, Wesgro, Broadbent); Chenin Blanc best known (SA Tourism "the star of the valley", WOSA lists it first, Broadbent).\n- Grapes: no planting figure. Order by how the sources rank them, not by area: Chenin Blanc, Sauvignon Blanc, Shiraz (WOSA, SA Tourism, Wesgro).',
        held='- Pinotage: WOSA lists it, SA Tourism says "small quantities". Left out. Pinot Noir, Cabernet Sauvignon, Mourvèdre: one source each.\n- "Frost free winters": SA Tourism only.\n- The Bot River wine route site (botriverwines.com) carries injected spam links and looks compromised; not used.'),
    'bamboes-bay': dict(
        title='Bamboes Bay (ward, no district)',
        hierarchy='Greater Cape > Western Cape > Cape Coast > Coastal Region > Cape West Coast (subregion) > Bamboes Bay/Bamboesbaai (ward, no district).',
        official='- Defining notice not located. Named as a ward of the Coastal Region in Board Notice 11 of 2019 (Gazette 42217) and in the Cape West Coast subregion\'s Board Notice 13 of 2020 (Gazette 43050).',
        calls='- Summary: smallest WO ward (WOSA\'s Fryer\'s Cove blog, Decanter 2022); a few hundred metres from the sea (WOSA 500 m, Decanter 600 m: no figure stated); near Doringbaai (WOSA, Decanter); Sauvignon Blanc (WOSA, Decanter, SA Tourism); kelp, salty character (WOSA, Decanter).\n- Grapes: Sauvignon Blanc and Pinot Noir, both named by WOSA and Decanter. No planting figure.\n- The unit is 46 km2 on the map (the ward), against about 9 to 10 ha of vines.',
        held='- Vineyard size: 10 ha (Decanter) against 8.65 ha (WOSA blog). First planted 1999: WOSA only. Only one producer (Fryer\'s Cove): not stated by either source.'),
    'cape-agulhas': dict(
        title='Cape Agulhas (district)',
        hierarchy='Greater Cape > Western Cape > Cape Coast > Cape South Coast > Cape Agulhas/Kaap Agulhas (district) > ward Elim.',
        official='- District: Board Notice 105 of 2004 (Gazette 26896, 22 Oct 2004). Elim: Board Notice 34 of 2007 (Gazette 29747, 5 Apr 2007), repealing notices of 2000 (or 2002) and 2004.',
        calls='- Summary: near Cape Agulhas, most vines in Elim (WOSA, Gilbert & Gaillard, wineanorak); strong cool sea winds (WOSA, wineanorak, G&G, SA Tourism, Decanter); low yields (Decanter, wineanorak); ferricrete, shale and quartzite (wineanorak, G&G, Decanter); Sauvignon Blanc signature with Semillon and Shiraz (WOSA, G&G, Decanter).\n- Grapes: no planting figure; order as WOSA and G&G list them.',
        held='- Decanter\'s Agulhas Wine Triangle hectares (284 ha, Sauvignon Blanc 118.4 ha) cover a producers\' group across several WO units, not this district. Not used.\n- "Coldest region" (wineanorak only). First vines 1996 or 1998: conflict. Elim\'s first notice: 2000 or 2002, conflict in later gazettes.\n- **wineanorak puts Elim in the Overberg district**, against the 2004 notice and SAWIS. Not used for the hierarchy.'),
    'plettenberg-bay': dict(
        title='Plettenberg Bay (district)',
        hierarchy='Greater Cape > Western Cape > Cape Coast > Cape South Coast > Plettenberg Bay/Plettenbergbaai (district), no wards.',
        official='- Board Notice 8 of 2006 (Gazette 28552, 3 Mar 2006).',
        calls='- Summary: first vines 2000 at Bramon (WOSA, The Citizen, Knysna-Plett Herald); about 3 km from the sea, cooled by breezes (WOSA, The Citizen, Wesgro/Inside Guide, G&G); Harkerville to The Crags (Wesgro/Inside Guide, The Citizen; WOSA\'s "20 km east" describes The Crags only); Sauvignon Blanc (all); Cap Classique (Wesgro/Inside Guide, The Citizen, Knysna-Plett Herald).\n- Grapes: no planting figure. Sauvignon Blanc first is well supported; Chardonnay and Pinot Noir from G&G and the Herald\'s producer list, order between them not established.',
        held='- 58 ha (The Citizen, one producer quoted); "the country\'s smallest wine of origin region" (Inside Guide only, and wards are smaller); "high carbon content of the soils" (WOSA only).'),
    'worcester': dict(
        title='Worcester (district)',
        hierarchy='Greater Cape > Western Cape > Breede River Valley > Worcester (district) > wards Hex River Valley, Keeromsberg, Moordkuil, Nuy, Rooikrans, Scherpenheuvel, Stettyn.',
        official='- Defining notice not located. Breedekloof was cut from Worcester after the 2006 application (Board Notice 31 of 2006). Newer wards: Keeromsberg and Rooikrans (Board Notices 485 and 487 of 2023), Moordkuil (Board Notice 614 of 2024).',
        calls='- Summary: hot, dry, irrigated from the Breede (WOSA Terroir Talk, SA Tourism, Berry Bros); Hex River Mountains (WOSA, SA Tourism); brandy (WOSA, Berry Bros); co-operatives and bulk wine (WOSA, SA Tourism, Berry Bros); mainly white (SAWIS 2025, WOSA).\n- Grapes: SAWIS 2025, "Worcester" statistics area, 6,408 ha: Chenin Blanc 1,753, Colombard 1,047, Sauvignon Blanc 796, Chardonnay 459, Pinotage 444, Shiraz 363. The statistics area is matched to the district by name and by the 2025 SAWIS statistical districts map, as round 7 did for Breedekloof; SAWIS does not say in words that they coincide. WOSA\'s shares (27%, 16%, 12%, 7%) equal SAWIS\'s and are probably quoted from it.',
        held='- "Just under 20 000 hectares, the largest district" (WOSA) and "just over 20% of South Africa\'s vineyards" (Berry Bros): contradicted by SAWIS 2025 (6,404 ha); they very probably predate the Breedekloof split. Not used.\n- "Largest distillery of its kind in the southern hemisphere", spring frost: WOSA only. Ward one liners: one source each (WOSA Terroir Talk), so the appellations carry the plain official note.'),
    'klein-karoo': dict(
        title='Klein Karoo (region)',
        hierarchy='Greater Cape > Western Cape > Klein Karoo (region) > districts Calitzdorp (ward Groenfontein) and Langeberg-Garcia; wards in no district Cango Valley, Koo Plateau, Montagu, Outeniqua, Tradouw, Tradouw Highlands, Upper Langkloof.',
        official='- Region\'s defining notice not located.',
        calls='- A region row, the first above district level in ZA, because most of its wards belong to no district and the region is the name on labels and in every source. Calitzdorp is drawn inside it as well (nested, as Hemel-en-Aarde in Walker Bay).\n- Summary: Route 62 between the Swartberg and Langeberg (WOSA, SA Tourism, Wesgro); kloofs, valleys, rivers (WOSA, SA Tourism); sweet Muscat wines and port style wines (WOSA, SA Tourism, Wesgro); pot still brandy (WOSA, SA Tourism); Chenin focus (WOSA, Wesgro).\n- Grapes: SAWIS 2025, "Klein Karoo" statistics area, 1,974 ha: Colombard 714, Chenin Blanc 441, Muscat d\'Alexandrie 94, Sauvignon Blanc 77, Shiraz 76, Chardonnay 65. Matched by name and the SAWIS map, as Worcester.',
        held='- Red Muscadel (66 ha) and SAWIS\'s "Muscat blanc" (60 ha): left out. The catalogue has Muscat à Petits Grains Rouges and Muscat Blanc à Petits Grains, but no source read ties SAWIS\'s names to them; matching would be a guess.\n- Colombard leads by area but no prose source mentions it; listed from SAWIS only, without a note.\n- "Semi arid": SA Tourism only. Ward one liners: one source each or none.'),
    'calitzdorp': dict(
        title='Calitzdorp (district, Klein Karoo)',
        hierarchy='Greater Cape > Western Cape > Klein Karoo > Calitzdorp (district) > ward Groenfontein.',
        official='- District notice not located. Groenfontein: Board Notice 103 of 2021 (Gazette 44981, 13 Aug 2021).',
        calls='- Summary: hot and dry, likened to the Douro (WOSA, Calitzdorp tourism, SA Tourism, Business Day); "port capital" (WOSA, Calitzdorp tourism, The Citizen); Tinta Barocca and Touriga Nacional (SA Tourism, Calitzdorp tourism, WOSA, Business Day).\n- Label note: "Port" no longer used (WOSA, SA Tourism, The Citizen); the reason is left out because the sources disagree (an agreement with Portugal, an EU ruling).\n- Grapes: no planting figure; SAWIS\'s Klein Karoo area is not used for the district. **Tinta Barroca is a new catalogue grape** (VIVC prime name; "Tinta Barocca" is the South African spelling, kept as an alias, so wine lists match it).',
        held='- Souzão: named by WOSA and Business Day, but not in the catalogue; a new grape entry was not researched this round. Muscadel: one good source.\n- The mid 1980s revival by Boplaas and De Krans (WOSA, Business Day): true to two sources, left out to keep the summary short.\n- Gamka River valley: tourism site plus producer pages only. Rainfall 233 mm: one producer.'),
    'olifants-river': dict(
        title='Olifants River (region)',
        hierarchy='Greater Cape > Western Cape > Olifants River (region) > districts Citrusdal Mountain (ward Piekenierskloof) and Citrusdal Valley; wards in no district Spruitdrift, Vredendal.',
        official='- Board Notice 10 of 2019 (Gazette 42217, 8 Feb 2019; Afrikaans text read): the area 20 km either side of the Olifants River in the Clanwilliam and Van Rhynsdorp districts, excluding what falls in the Coastal Region; repeals Board Notice 3569 of 1972. The same gazette\'s Board Notice 11 of 2019 puts Lutzville Valley in the Coastal Region.',
        calls='- **Near-miss, from the brief:** the brief listed Lutzville Valley and Bamboes Bay under Olifants River. Since 2019 both are in the Coastal Region (Cape West Coast subregion, SAWIS Feb 2026); the Olifants River polygon does not contain them.\n- Summary: north to south along the valley, low rainfall (WOSA); irrigation (Decanter 2022, WOSA via the Clanwilliam dam); sandy soils (WOSA, Decanter); good value wines (WOSA "quality, affordable", Decanter "bulk").\n- Grapes: Chenin Blanc, Colombard, Sauvignon Blanc: the same top three in SAWIS 2025 ("Olifants River" statistics area, 8,236 ha: 2,523, 2,176, 770) and Decanter 2022 (2,500, 2,300, 550 ha). **Both figures include the Lutzville area**, which is no longer in this WO region, so only the order of the top three is used, with no shares.\n- The outline overlaps Cederberg (wr_0263) by 2.5% of Cederberg\'s area; the outline builder gives that sliver to Cederberg, so Cederberg is unchanged.',
        held='- Temperature: WOSA "relatively warm to cool" against Decanter "averaging on 35 degrees" at one site. Left out.\n- Co-operatives, old vine parcels: Decanter only. Ward lines for Spruitdrift, Vredendal: none found.'),
    'piekenierskloof': dict(
        title='Piekenierskloof (ward, Citrusdal Mountain district)',
        hierarchy='Greater Cape > Western Cape > Olifants River > Citrusdal Mountain (district) > Piekenierskloof (ward).',
        official='- Defining notice not located. Citrusdal Mountain application: Notice 44 of 2003.',
        calls='- A region of its own inside Olifants River (nested), as the brief asked; Olifants River also lists it as an appellation.\n- Summary: plateau at 650 to 700 m (winemag 2025) and up to 750 m (Decanter 2022): stated as "about 650 to 750 metres"; sandstone, sandy soils (winemag, Decanter); citrus and rooibos (winemag, Decanter); old dry farmed bush vine Grenache (winemag, Decanter).\n- Grape: Grenache 92 ha in 2025 (winemag "92 ha", Decanter 2025 "92.21ha").',
        held='- "South Africa\'s oldest Grenache": Decanter\'s own article puts the oldest block in the Swartland (1952). Left out. "Largest concentration of old dryland Grenache": Decanter only. Total plantings "just over 500 ha": winemag only. Other grapes: one source each.'),
    'central-orange-river': dict(
        title='Central Orange River (district, Northern Cape)',
        hierarchy='Greater Cape > Northern Cape > (no region) > Central Orange River/Sentraal-Oranjerivier (district) > wards Groblershoop, Grootdrink, Kakamas, Keimoes, Upington.',
        official='- Reclassified from ward to district with the same boundaries in 2020 (gov.za file 43050bn19.pdf, Gazette 43050; the extracted text prints no notice number or date, so none is given in the label note). Wards: Board Notices in the same gazette (files 43050bn14 to bn18). The district description (SAWIS Wine Law 5 of 2019): "a 5km buffer strip, on both sides of the Orange River ... from Boegoeberg Dam to the Augrabies waterfalls".',
        calls='- Not in the brief\'s list; added because WOSA gives it a full entry and it is the main wine area outside the Western Cape.\n- Summary: the 5 km strip (SAWIS wine law, ward notices, WOSA, Wesgro); arid (Wesgro, Daily Maverick setting); irrigation and alluvial soils (Farmer\'s Weekly 2009, Wesgro); large T and gable trellises (WOSA, Farmer\'s Weekly); mostly white, Colombard and Chenin Blanc (WOSA, SAWIS, Daily Maverick); Muscadel and Hanepoot (WOSA, Daily Maverick).\n- Grapes: order from SAWIS 2025\'s "Northern Cape" statistics area (Colombard 1,012, Chenin Blanc 678 of 2,347 ha), which also covers other Northern Cape units and four other provinces: an upper bound, so no shares are stated.',
        held='- **WOSA\'s "some 6 029 ha" conflicts with SAWIS** (at most about 2,350 ha of wine grapes in 2025 for the whole statistics area; 2,426 ha of Sultana counted apart). No hectare figure is stated.\n- River length 275 km (official), "more than 300" (Orange River Cellars), "350km" (WOSA): not stated. "Largest by volume": contradicted by SAWIS tonnes. Villard Blanc, third by SAWIS area: named by no prose source, left out.'),
}


def main():
    for slug, t in TEXT.items():
        u = U[slug]
        n = u['layer']
        lines = [f"# {t['title']}: {u['unit_id']}", '',
                 '## Official hierarchy position', f"SAWIS Feb 2026: {t['hierarchy']}", '',
                 '## Official text', t['official'], '',
                 DATASET.format(layer=LAYER[n], n=n),
                 '## Unit',
                 f"- unit_id {u['unit_id']}: OBJECTID {u['objectid']}, attributes {json.dumps(u['attrs'], ensure_ascii=False)}. "
                 f"Area {u['area_raw_km2']} km2, after simplification {u['area_simple_km2']} km2; Hausdorff {u['hausdorff_m']} m; "
                 f"{u['parts']} part(s); valid {u['valid']}. Official units inside it (share of each inside): "
                 f"{json.dumps(u['units_inside_share'], ensure_ascii=False) or 'none'}. Overlap with ZA units already in the repo: "
                 f"{json.dumps(u['overlap_existing']) if u['overlap_existing'] else 'none'}.",
                 '', '## Judgement calls', t['calls'], STYLE_RULE, '', '## Held back', t['held'], '']
        (OUT / f'{slug}_notes.md').write_text('\n'.join(lines), encoding='utf-8')
        print(slug)


if __name__ == '__main__':
    main()
