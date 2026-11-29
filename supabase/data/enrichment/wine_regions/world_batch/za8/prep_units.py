"""Round 8: South African units from the SAWIS/VinPro Wine of Origin layer.

Writes <scratch>/round8/za8/za8_units.geojson, <slug>.csv and a units
report (units.json) used for the notes. Same processing as round 7:
make_valid, Douglas Peucker 100 m in a local equirectangular metre
projection (lat0 -33.8), topology preserved, coordinates to 5 decimals.
Run: <venv with shapely>/bin/python -I prep_units.py <scratch> <repo>/supabase/data/enrichment/wine_regions/outlines/geometry
(the six layers fetched first into <scratch>/raw/za/layer1..6.geojson with
where=1=1, outFields=*, outSR=4326, f=geojson)
"""
import csv
import json
import math
import pathlib
import sys

from shapely.geometry import mapping, shape
from shapely.ops import transform
from shapely.validation import make_valid

S = pathlib.Path(sys.argv[1])
RAW = S / 'raw' / 'za'
OUT = S / 'round8' / 'za8'
OUT.mkdir(parents=True, exist_ok=True)
REPO_GEOM = pathlib.Path(sys.argv[2])
SERVICE = ('https://services-eu1.arcgis.com/u4YTgbzxcollBKYL/arcgis/rest/'
           'services/WINE_OF_ORIGIN_SYSTEM_20260626/FeatureServer/')
LAT0 = -33.8
KX = 111320 * math.cos(math.radians(LAT0))
KY = 110540
LEVEL = {1: 'ward', 2: 'district', 4: 'region'}
NAMEKEY = {1: 'Ward', 2: 'District', 4: 'Region'}

# slug, layer, name in the layer, province, official label for the csv
UNITS = [
    ('wellington', 2, 'Wellington', 'Western Cape'),
    ('darling', 2, 'Darling', 'Western Cape'),
    ('bot-river', 1, 'Bot River', 'Western Cape'),
    ('bamboes-bay', 1, 'Bamboes Bay', 'Western Cape'),
    ('cape-agulhas', 2, 'Cape Agulhas', 'Western Cape'),
    ('plettenberg-bay', 2, 'Plettenberg Bay', 'Western Cape'),
    ('worcester', 2, 'Worcester', 'Western Cape'),
    ('klein-karoo', 4, 'Klein Karoo', 'Western Cape'),
    ('calitzdorp', 2, 'Calitzdorp', 'Western Cape'),
    ('olifants-river', 4, 'Olifants River', 'Western Cape'),
    ('piekenierskloof', 1, 'Piekenierskloof', 'Western Cape'),
    ('central-orange-river', 2, 'Central Orange River', 'Northern Cape'),
]


def to_m(x, y, z=None):
    return x * KX, y * KY


def to_deg(x, y, z=None):
    return x / KX, y / KY


def rnd(g):
    return transform(lambda x, y, z=None: (round(x, 5), round(y, 5)), g)


def layer(n):
    return json.load(open(RAW / f'layer{n}.geojson', encoding='utf-8'))['features']


def area_km2(g):
    return transform(to_m, g).area / 1e6


def hausdorff_m(a, b):
    return transform(to_m, a).hausdorff_distance(transform(to_m, b))


def simplify(g):
    g = make_valid(g)
    m = transform(to_m, g).simplify(100, preserve_topology=True)
    return rnd(make_valid(transform(to_deg, m)))


def find(n, name):
    hits = [f for f in layer(n) if f['properties'][NAMEKEY[n]] == name]
    assert len(hits) == 1, (n, name, len(hits))
    return hits[0]


def main():
    feats, report = [], {}
    wards, districts = layer(1), layer(2)
    # Existing ZA units in the repo, for overlap and unchanged-source checks.
    existing = {}
    for fn in ('za_units.geojson', 'au_za7_units.geojson'):
        for f in json.load(open(REPO_GEOM / fn, encoding='utf-8'))['features']:
            if f['properties']['unit_id'].startswith('ZA_'):
                existing[f['properties']['unit_id']] = shape(f['geometry'])
    for slug, n, name, prov in UNITS:
        f = find(n, name)
        raw = make_valid(shape(f['geometry']))
        simple = simplify(raw)
        uid = f'ZA_{LEVEL[n]}_{slug}'
        p = f['properties']
        info = {
            'unit_id': uid, 'layer': n, 'objectid': p['OBJECTID'],
            'attrs': {k: p.get(k) for k in ('Ward', 'Wyk', 'District', 'Distrik',
                                            'Region', 'Streek', 'Geographic',
                                            'Area', 'Area_ha', 'Area_in_km2')
                      if k in p},
            'area_raw_km2': round(area_km2(raw), 1),
            'area_simple_km2': round(area_km2(simple), 1),
            'hausdorff_m': round(hausdorff_m(raw, simple)),
            'parts': len(getattr(simple, 'geoms', [simple])),
            'valid': simple.is_valid,
        }
        # Which official units lie inside it (share of each unit inside).
        inside = {}
        for lay, key in ((wards, 'Ward'), (districts, 'District')):
            for g in lay:
                gg = make_valid(shape(g['geometry']))
                if gg.is_empty or gg.area == 0 or g['properties'][key] == name:
                    continue
                share = gg.intersection(raw).area / gg.area
                if share > 0.02:
                    inside[f"{g['properties'][key]} ({key.lower()})"] = round(share, 4)
        info['units_inside_share'] = inside
        # Overlap with the units already in the repo (share of the existing
        # unit inside this one, and of this one inside it).
        ov = {}
        for eid, eg in existing.items():
            inter = eg.intersection(simple).area
            if inter > 0:
                ov[eid] = {'share_of_existing': round(inter / eg.area, 4),
                           'share_of_new': round(inter / simple.area, 4)}
        info['overlap_existing'] = ov
        report[slug] = info
        feats.append({'type': 'Feature', 'properties': {
            'unit_id': uid, 'name': name,
            'source': ('SAWIS/VinPro Wine of Origin System 20260626 (ArcGIS '
                       'FeatureServer services-eu1.arcgis.com/u4YTgbzxcollBKYL/'
                       f'.../WINE_OF_ORIGIN_SYSTEM_20260626, layer {n}), '
                       'retrieved 2026-11-29')},
            'geometry': mapping(simple)})
        with open(OUT / f'{slug}.csv', 'w', newline='', encoding='utf-8') as fh:
            w = csv.writer(fh)
            w.writerow(['region_code', 'gisco_id', 'official_name', 'lau_name',
                        'province', 'partial', 'source_url'])
            w.writerow(['', uid, f'{name} ({LEVEL[n]})', name, prov, '',
                        SERVICE + str(n)])
    # The layer re-fetched today against the copies earlier rounds stored:
    # simplify each existing unit's source the same way and compare.
    same = {}
    for uid, eg in existing.items():
        slug = uid.split('_', 2)[2]
        lvl = uid.split('_')[1]
        n = {'ward': 1, 'district': 2}[lvl]
        names = [f['properties'][NAMEKEY[n]] for f in layer(n)]
        match = [nm for nm in names
                 if nm.lower().replace(' ', '-').replace("'", '') == slug]
        if not match:
            same[uid] = 'no unit of that name in the 2026-11-29 fetch'
            continue
        g = simplify(make_valid(shape(find(n, match[0])['geometry'])))
        same[uid] = {'sym_diff_share': round(g.symmetric_difference(eg).area / eg.area, 5)}
    report['_existing_units_vs_refetch'] = same
    json.dump({'type': 'FeatureCollection', 'features': feats},
              open(OUT / 'za8_units.geojson', 'w', encoding='utf-8'),
              separators=(',', ':'))
    json.dump(report, open(OUT / 'units.json', 'w', encoding='utf-8'),
              indent=1, ensure_ascii=False)
    print(json.dumps(report, indent=1, ensure_ascii=False))


if __name__ == '__main__':
    main()
