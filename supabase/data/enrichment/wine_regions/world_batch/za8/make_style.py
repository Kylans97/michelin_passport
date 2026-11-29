"""Writes round8/za8/style.json and new_grapes.json from the research in
round8/research/ (group_a_coastal.md, group_b_south_coast.md,
group_c_inland.md, tinta_barocca.json). Every claim below is one the
research sourced twice; see each region's notes for the quotes.
"""
import json
import pathlib
import sys

OUT = pathlib.Path(sys.argv[1]) / 'round8' / 'za8'

SAWIS_PA = 'https://www.sawis.co.za/cert/download/Production_areas_-_Eng_&_Afr_-_Feb26.pdf'
SAWIS_X = ('https://sawis.co.za/info/download/VERSPREIDING_VAN_WYNDRUIF_HEKTAAR_'
           'PER_WYNDISTRIK_EN_KULTIVAR_2015-2025_eng.xlsx')
SAWIS_BOOK = 'https://www.sawis.co.za/info/download/Book_2025_Final.pdf'
WOSA = 'https://www.wosa.co.za/The-Industry/Winegrowing-Areas/Winelands-of-South-Africa/'
WESGRO_MAP = 'https://www.wesgro.co.za/uploads/files/SA-Wine-Routes-Map-2026.pdf'
DECANTER_WC = 'https://www.decanter.com/premium/regional-profile-cape-west-coast-487766/'
GOV = 'https://www.gov.za/sites/default/files/gcis_document/'


def ward(name, district, kind='ward', parent='district'):
    return {'name': name, 'colour': 'mixed',
            'note': f'Official {kind} of the {district} {parent} (SAWIS, Feb '
                    f'2026); no colour rule in the {kind} list'}


def g(name, note=None):
    return {'name': name, 'local_note': note}


def region(slug, name, aliases, summary, label_note, grapes, apps, sources):
    return {'slug': slug, 'name': name, 'country': 'ZA', 'aliases': aliases,
            'summary': summary, 'red_body': None, 'red_acidity': None,
            'red_tannin': None, 'pairing': None, 'label_note': label_note,
            'grapes': grapes, 'appellations': apps, 'sources': sources}


STYLE = [
    region(
        'wellington', 'Wellington', [],
        'A district at the foot of the Hawequa Mountains, where snow sometimes '
        'covers the peaks in winter. It is the heart of South Africa\'s vine '
        'nurseries and supplies most of the country\'s vine cuttings.',
        'Production area (district) Wellington, Coastal Region, with five '
        'wards (Board Notice 16 of 2012, last amended by Board Notice 616 of '
        '2024; SAWIS Feb 2026).',
        [g('Chenin Blanc')],
        [ward('Blouvlei', 'Wellington'),
         {'name': 'Bovlei', 'colour': 'mixed',
          'note': 'Official ward on the foothills of the Groenberg, climbing '
                  'toward Bainskloof'},
         ward('Groenberg', 'Wellington'), ward('Limietberg', 'Wellington'),
         ward('Mid-Berg River', 'Wellington')],
        {'summary': [WOSA,
                     'https://southafrica.net/gl/en/travel/article/go-wellington',
                     'https://wesgro.co.za/travel/blog/discover-wellingtons-wine-route',
                     WESGRO_MAP],
         'grapes': ['https://www.wosa.co.za/WOSA-News/Blogs/Cape-Chatter/Welcome-to-Wellington/',
                    'https://bosmanwines.com/seasonal-newsletters/cape-winelands-best-kept-secret-wellington-wine-farms/'],
         'label_note': [SAWIS_PA, GOV + '201409/35031bn16.pdf',
                        GOV + '202406/50741bn616.pdf'],
         'appellations': [SAWIS_PA,
                          'https://www.wosa.co.za/WOSA-News/Blogs/Cape-Chatter/Welcome-to-Wellington/',
                          'https://www.timeslive.co.za/sunday-times/lifestyle/travel/2011-12-11-wellington-a-cape-wine-route-with-a-difference/']}),
    region(
        'darling', 'Darling', [],
        'A district close to the cold Atlantic, cooled by afternoon sea breezes '
        'and morning mists, with dryland bush vines further inland. It is best '
        'known for Sauvignon Blanc, above all from the higher Groenekloof ward.',
        'Production area (district) Darling, Coastal Region, Cape West Coast '
        'subregion, with the ward Groenekloof (Board Notice 56 of 2003, '
        'amended by Board Notice 121 of 2017; SAWIS Feb 2026). Until 2003 it '
        'was part of the Swartland.',
        [g('Sauvignon Blanc', 'The most planted grape, at its best from the '
                              'Groenekloof ward.'),
         g('Cabernet Sauvignon', 'The second most planted grape.'),
         g('Syrah')],
        [{'name': 'Groenekloof', 'colour': 'mixed',
          'note': 'Official ward, higher lying and among the closest to the '
                  'Atlantic, known for Sauvignon Blanc'}],
        {'summary': ['https://www.wosa.co.za/WOSA-News/Blogs/Cape-Chatter/Darling/',
                     'https://southafrica.net/gl/en/travel/article/wine-and-wildflowers-the-darling-wine-route',
                     WESGRO_MAP, 'https://winemag.co.za/?p=18838', WOSA],
         'grapes': ['https://winemag.co.za/?p=18838', DECANTER_WC,
                    'https://southafrica.net/gl/en/travel/article/wine-and-wildflowers-the-darling-wine-route'],
         'label_note': [SAWIS_PA, GOV + '201409/25164l0.pdf',
                        GOV + '201706/40945bn121.pdf',
                        'https://www.wosa.co.za/WOSA-News/Blogs/Cape-Chatter/Darling/',
                        'https://winemag.co.za/?p=18838'],
         'appellations': [SAWIS_PA, WOSA, 'https://winemag.co.za/?p=18838']}),
    region(
        'bot-river', 'Bot River', ['Botrivier'],
        'A ward of the Walker Bay district running from the Bot River lagoon up '
        'into the mountain foothills, cooled by breezes off the lagoon and the '
        'sea. Soils are mostly shale, and Chenin Blanc is its best known wine.',
        'A ward (production area) named Bot River, in the Walker Bay district, '
        'Cape South Coast region (Board Notice 111 of 2007; SAWIS Feb 2026). '
        'SAWIS also gives the Afrikaans form Botrivier.',
        [g('Chenin Blanc', 'The valley\'s best known wine.'),
         g('Sauvignon Blanc'), g('Syrah')],
        [],
        {'summary': [WOSA,
                     'https://southafrica.net/gl/en/travel/article/bot-river-wine-route-western-cape-enjoy-a-glass-or-two-in-the-overberg',
                     WESGRO_MAP,
                     'https://broadbent.com/stories/bot-river-walker-bay-robertson-a-deep-dive-into-south-africas-cape-south-coast/'],
         'grapes': [WOSA,
                    'https://southafrica.net/gl/en/travel/article/bot-river-wine-route-western-cape-enjoy-a-glass-or-two-in-the-overberg',
                    WESGRO_MAP],
         'label_note': [SAWIS_PA, GOV + '201409/30513e.pdf']}),
    region(
        'bamboes-bay', 'Bamboes Bay', ['Bamboesbaai'],
        'South Africa\'s smallest Wine of Origin ward, on the far West Coast '
        'near Doringbaai, with vineyards only a few hundred metres from the '
        'Atlantic. Known for Sauvignon Blanc with a salty, kelp like sea '
        'character.',
        'A ward (production area) named Bamboes Bay that belongs to no '
        'district, in the Coastal Region, Cape West Coast subregion (SAWIS, '
        'Feb 2026). Defining notice not located.',
        [g('Sauvignon Blanc'), g('Pinot Noir')],
        [],
        {'summary': ['https://www.wosa.co.za/WOSA-News/Blogs/Cape-Chatter/Fryers-Cove/',
                     DECANTER_WC, WOSA,
                     'https://southafrica.net/uk/en/travel/article/west-coast-wine-route'],
         'grapes': ['https://www.wosa.co.za/WOSA-News/Blogs/Cape-Chatter/Fryers-Cove/',
                    DECANTER_WC],
         'label_note': [SAWIS_PA, GOV + '201902/42217bon11.pdf',
                        GOV + '202002/43050bn13.pdf']}),
    region(
        'cape-agulhas', 'Cape Agulhas', ['Kaap Agulhas'],
        'A coastal district near Cape Agulhas, Africa\'s southernmost point, '
        'with most of its vineyards in the Elim ward. Strong sea winds keep it '
        'cool and yields low, on mixed soils of iron rich ferricrete, shale and '
        'quartzite. Sauvignon Blanc is its signature wine, with Semillon and '
        'Shiraz.',
        'Production area (district) Cape Agulhas, Cape South Coast region '
        '(Board Notice 105 of 2004; SAWIS Feb 2026). Its only ward is Elim '
        '(Board Notice 34 of 2007).',
        [g('Sauvignon Blanc', 'The district\'s signature grape.'),
         g('Semillon'), g('Syrah')],
        [{'name': 'Elim', 'colour': 'mixed',
          'note': 'Official ward close to Cape Agulhas, cooled by near '
                  'constant sea winds, best known for Sauvignon Blanc'}],
        {'summary': [WOSA,
                     'https://www.gilbertgaillard.com/en/resultats/cape-agulhas-elim',
                     'https://wineanorak.com/southafrica/visiting_elim.htm',
                     'https://www.decanter.com/premium/agulhas-wine-triangle-south-africas-southernmost-wines-463070',
                     'https://southafrica.net/gl/en/travel/article/the-elim-wine-route'],
         'grapes': [WOSA,
                    'https://www.gilbertgaillard.com/en/resultats/cape-agulhas-elim',
                    'https://www.decanter.com/premium/agulhas-wine-triangle-south-africas-southernmost-wines-463070'],
         'label_note': [SAWIS_PA, GOV + '201409/26896w.pdf',
                        GOV + '201409/29747d.pdf'],
         'appellations': [SAWIS_PA, WOSA,
                          'https://www.gilbertgaillard.com/en/resultats/cape-agulhas-elim',
                          'https://southafrica.net/gl/en/travel/article/the-elim-wine-route']}),
    region(
        'plettenberg-bay', 'Plettenberg Bay', ['Plettenbergbaai'],
        'A young coastal district near Plettenberg Bay, with vineyards between '
        'Harkerville and The Crags a few kilometres from the sea, cooled by its '
        'breezes. First planted in 2000, it is known for Sauvignon Blanc and '
        'Cap Classique sparkling wine.',
        'Production area (district) Plettenberg Bay, Cape South Coast region, '
        'with no wards (Board Notice 8 of 2006; SAWIS Feb 2026).',
        [g('Sauvignon Blanc', 'The first grape planted here, also made as Cap '
                              'Classique sparkling wine.'),
         g('Chardonnay'), g('Pinot Noir')],
        [],
        {'summary': [WOSA, 'https://citizen.co.za/travel/plett-wines-have-fans-fizzing',
                     'https://www.knysnaplettherald.com/News/Article/Holiday%20Guide/wine-estates-bring-fame-to-the-garden-route-20171210',
                     'https://www.gilbertgaillard.com/en/resultats/plettenberg-bay'],
         'grapes': [WOSA, 'https://citizen.co.za/travel/plett-wines-have-fans-fizzing',
                    'https://www.gilbertgaillard.com/en/resultats/plettenberg-bay',
                    'https://www.knysnaplettherald.com/News/Article/Holiday%20Guide/wine-estates-bring-fame-to-the-garden-route-20171210'],
         'label_note': [SAWIS_PA, GOV + '201409/28552q.pdf']}),
    region(
        'worcester', 'Worcester', [],
        'A hot, dry inland district along the Breede River below the Hex River '
        'Mountains, where the vineyards rely on irrigation from the river. Long '
        'a source of brandy and of bulk wine from large co-operatives, it is '
        'mainly white wine country, led by Chenin Blanc.',
        'Production area (district) Worcester, Breede River Valley region, '
        'with seven wards (SAWIS, Feb 2026). Defining notice not located.',
        [g('Chenin Blanc'), g('Colombard'),
         g('Sauvignon Blanc'), g('Chardonnay'), g('Pinotage'), g('Syrah')],
        [ward(w, 'Worcester') for w in (
            'Hex River Valley', 'Keeromsberg', 'Moordkuil', 'Nuy', 'Rooikrans',
            'Scherpenheuvel', 'Stettyn')],
        {'summary': ['https://www.wosa.co.za/WOSA-News/Blogs/Cape-Chatter/Terroir-Talk-Worcester/',
                     'https://southafrica.net/gl/en/travel/article/beauty-of-the-boland-the-worcester-wine-route',
                     'https://www.bbr.com/region-4979-worcester', WOSA, SAWIS_X],
         'grapes': [SAWIS_X, SAWIS_BOOK,
                    'https://www.wosa.co.za/WOSA-News/Blogs/Cape-Chatter/Terroir-Talk-Worcester/'],
         'label_note': [SAWIS_PA],
         'appellations': [SAWIS_PA]}),
    region(
        'klein-karoo', 'Klein Karoo', [],
        'A long inland region along Route 62 between the Swartberg and '
        'Langeberg mountains, where vines grow mainly in kloofs, valleys and '
        'along rivers. It is known for sweet Muscat wines, port style fortified '
        'wines and pot still brandy, with a growing focus on Chenin Blanc.',
        'Production area (region) Klein Karoo, with the districts Calitzdorp '
        'and Langeberg-Garcia and seven wards in no district (SAWIS, Feb 2026). '
        'Defining notice not located.',
        [g('Colombard'), g('Chenin Blanc'),
         g('Muscat of Alexandria'), g('Sauvignon Blanc'), g('Syrah'),
         g('Chardonnay')],
        [ward('Calitzdorp', 'Klein Karoo', 'district', 'region'),
         ward('Langeberg-Garcia', 'Klein Karoo', 'district', 'region')]
        + [{'name': w, 'colour': 'mixed',
            'note': 'Official ward of the Klein Karoo region, in no district '
                    '(SAWIS, Feb 2026); no colour rule in the ward list'}
           for w in ('Cango Valley', 'Koo Plateau', 'Montagu', 'Outeniqua',
                     'Tradouw', 'Tradouw Highlands', 'Upper Langkloof')],
        {'summary': [WOSA,
                     'https://southafrica.net/gl/en/travel/article/klein-karoo-wine-route-is-known-for-its-sweet-wines',
                     WESGRO_MAP],
         'grapes': [SAWIS_X, SAWIS_BOOK, WOSA,
                    'https://southafrica.net/gl/en/travel/article/klein-karoo-wine-route-is-known-for-its-sweet-wines'],
         'label_note': [SAWIS_PA],
         'appellations': [SAWIS_PA]}),
    region(
        'calitzdorp', 'Calitzdorp', [],
        'A hot, dry district of the Klein Karoo, its climate often likened to '
        'that of Portugal\'s Douro Valley. Known as South Africa\'s port '
        'capital, it makes port style fortified wines mainly from Tinta '
        'Barocca and Touriga Nacional.',
        'Production area (district) Calitzdorp, Klein Karoo region, with the '
        'ward Groenfontein (SAWIS, Feb 2026); defining notice not located. '
        'South African fortified wines in the port style no longer carry the '
        'word Port and are labelled with terms such as Cape Vintage, Cape Ruby '
        'and Cape Tawny.',
        [g('Tinta Barroca', 'Called Tinta Barocca here. A main grape of the '
                            'district\'s port style wines.'),
         g('Touriga Nacional', 'Used for port style wines and for dry reds.')],
        [{'name': 'Groenfontein', 'colour': 'mixed',
          'note': 'Official ward of the Calitzdorp district (SAWIS, Feb 2026); '
                  'no colour rule in the ward list'}],
        {'summary': ['https://www.wosa.co.za/WOSA-News/Blogs/Cape-Chatter/Port-Varieties-Fortified-and-Unfortified/',
                     'https://calitzdorp.co.za/winecellars.htm',
                     'https://citizen.co.za/travel/western-capes-sweet-and-succulent-calitzdorp',
                     'https://southafrica.net/gl/en/travel/article/klein-karoo-wine-route-is-known-for-its-sweet-wines',
                     'https://www.businessday.co.za/bd/opinion/columnists/2024-02-28-michael-fridjhon-the-painstaking-process-to-produce-immortal-ports/'],
         'grapes': ['https://southafrica.net/gl/en/travel/article/klein-karoo-wine-route-is-known-for-its-sweet-wines',
                    'https://calitzdorp.co.za/winecellars.htm',
                    'https://www.wosa.co.za/WOSA-News/Blogs/Cape-Chatter/Port-Varieties-Fortified-and-Unfortified/',
                    'https://www.businessday.co.za/bd/opinion/columnists/2024-02-28-michael-fridjhon-the-painstaking-process-to-produce-immortal-ports/'],
         'label_note': [SAWIS_PA,
                        'https://www.wosa.co.za/WOSA-News/Blogs/Cape-Chatter/Port-Varieties-Fortified-and-Unfortified/',
                        'https://citizen.co.za/travel/western-capes-sweet-and-succulent-calitzdorp',
                        'https://southafrica.net/gl/en/travel/article/klein-karoo-wine-route-is-known-for-its-sweet-wines'],
         'appellations': [SAWIS_PA, GOV + '202108/44981bn103.pdf']}),
    region(
        'olifants-river', 'Olifants River', ['Olifantsrivier'],
        'A region stretching north to south along the broad valley of the '
        'Olifants River, where rainfall is low and the vineyards are irrigated, '
        'mostly on sandy soils. It is known for good value wines, above all '
        'Chenin Blanc and Colombard.',
        'Production area (region) Olifants River: the area within 20 km either '
        'side of the Olifants River in the Clanwilliam and Van Rhynsdorp '
        'districts, outside the Coastal Region (Board Notice 10 of 2019; SAWIS '
        'Feb 2026). Lutzville Valley moved to the Coastal Region in 2019.',
        [g('Chenin Blanc'), g('Colombard'),
         g('Sauvignon Blanc')],
        [ward('Citrusdal Mountain', 'Olifants River', 'district', 'region'),
         ward('Citrusdal Valley', 'Olifants River', 'district', 'region'),
         {'name': 'Piekenierskloof', 'colour': 'mixed',
          'note': 'Official ward of the Citrusdal Mountain district (SAWIS, '
                  'Feb 2026); no colour rule in the ward list'}]
        + [{'name': w, 'colour': 'mixed',
            'note': 'Official ward of the Olifants River region, in no '
                    'district (SAWIS, Feb 2026); no colour rule in the ward '
                    'list'} for w in ('Spruitdrift', 'Vredendal')],
        {'summary': [WOSA, DECANTER_WC, WESGRO_MAP],
         'grapes': [SAWIS_X, SAWIS_BOOK, DECANTER_WC],
         'label_note': [SAWIS_PA, GOV + '201902/42217bon10.pdf',
                        GOV + '201902/42217bon11.pdf'],
         'appellations': [SAWIS_PA]}),
    region(
        'piekenierskloof', 'Piekenierskloof', [],
        'A high plateau ward in the Citrusdal mountains, at about 650 to 750 '
        'metres, on sandy soils over sandstone, in country better known for '
        'citrus and rooibos. It is known above all for old, dry farmed bush '
        'vine Grenache.',
        'A ward (production area) named Piekenierskloof, in the Citrusdal '
        'Mountain district, Olifants River region (SAWIS, Feb 2026). Defining '
        'notice not located.',
        [g('Grenache', 'The ward\'s focus grape, about 92 ha in 2025, much of '
                       'it old, dry farmed bush vines.')],
        [],
        {'summary': ['https://winemag.co.za/wine/industry-news/launch-of-the-piekenierskloof-grenache-gilde/',
                     DECANTER_WC,
                     'https://www.decanter.com/wine/south-africa-gets-serious-about-great-grenache-554732/'],
         'grapes': ['https://winemag.co.za/wine/industry-news/launch-of-the-piekenierskloof-grenache-gilde/',
                    'https://www.decanter.com/wine/south-africa-gets-serious-about-great-grenache-554732/',
                    DECANTER_WC],
         'label_note': [SAWIS_PA]}),
    region(
        'central-orange-river', 'Central Orange River', ['Sentraal-Oranjerivier'],
        'A strip about 5 km either side of the Orange River in the arid '
        'Northern Cape, from Boegoeberg Dam to the Augrabies Falls, where '
        'irrigated vineyards on alluvial soils are shaded by large trellises. '
        'Mostly white grapes are grown, led by Colombard and Chenin Blanc, '
        'with Muscadel and Hanepoot.',
        'Production area (district) Central Orange River, Northern Cape, in no '
        'region, with five wards (SAWIS, Feb 2026). It was a ward until 2020, '
        'when it was reclassified as a district with the same boundaries.',
        [g('Colombard'), g('Chenin Blanc'), g('Muscat of Alexandria')],
        [ward(w, 'Central Orange River') for w in (
            'Groblershoop', 'Grootdrink', 'Kakamas', 'Keimoes', 'Upington')],
        {'summary': ['https://www.sawis.co.za/winelaw/download/86_New_demarcations.pdf',
                     WOSA, WESGRO_MAP,
                     'https://www.farmersweekly.co.za/archive/oranjerivier-wine-cellars-the-stepchild-is-a-winner/',
                     'https://www.dailymaverick.co.za/article/2021-11-26-quality-perception-when-wines-of-keimoes-and-kanoneiland-came-to-dinner-in-the-deep-karoo/'],
         'grapes': [WOSA, SAWIS_X,
                    'https://www.dailymaverick.co.za/article/2021-11-26-quality-perception-when-wines-of-keimoes-and-kanoneiland-came-to-dinner-in-the-deep-karoo/'],
         'label_note': [SAWIS_PA, GOV + '202002/43050bn19.pdf'],
         'appellations': [SAWIS_PA, GOV + '202002/43050bn14.pdf']}),
]

TINTA = [{
    'name': 'Tinta Barroca',
    'aliases': ['Tinta Barocca', 'Tinta das Baroccas', 'Baroccas',
                'Boca de Mina', 'Tinta Gorda', 'Tinta Vigaria'],
    'colour': 'red',
    'summary': ('A red grape from Portugal\'s Douro Valley, one of the most '
                'planted there and used for port. In South Africa, where it is '
                'usually spelled Tinta Barocca, it makes port style wines and '
                'dry reds, on its own and in blends.'),
    'tastes': ['Plum', 'Cherry'],
    'aged_note': None, 'body': None, 'acidity': None, 'tannin': None,
    'similar': None,
    'sources': {
        'aliases': ['https://www.vivc.de/index.php?r=passport%2Fview&id=12462',
                    'https://southafrica.co.za/tinta-barocca.html',
                    'https://app.ckbk.com/reference/wine05383c20s001e114'],
        'summary': ['https://winesofportugal.com/en/portuguese-wines/grape-varieties/tinta-barroca',
                    'https://app.ckbk.com/reference/wine05383c20s001e114',
                    'https://southafrica.co.za/tinta-barocca.html',
                    'https://www.wosa.co.za/The-Industry/Varieties-and-Styles/Red-Wine-Varieties/'],
        'tastes': ['https://winesofportugal.com/en/portuguese-wines/grape-varieties/tinta-barroca',
                   'https://www.viniou.co.uk/grape-varieties/289_tinta-barroca',
                   'https://vinovoss.com/grapes/tinta-barroca/',
                   'https://winemaps.com/red-varieties/tinta-barroca']}}]

OUT.mkdir(parents=True, exist_ok=True)
(OUT / 'style.json').write_text(json.dumps(STYLE, ensure_ascii=False, indent=1),
                                encoding='utf-8')
(OUT / 'new_grapes.json').write_text(json.dumps(TINTA, ensure_ascii=False, indent=1),
                                     encoding='utf-8')
for s in STYLE:
    assert '—' not in s['summary'] and ' – ' not in s['summary'], s['slug']
    print(s['slug'], len(s['summary']), [x['name'] for x in s['grapes']], len(s['appellations']))
