"""Write prepared_wine_region_commune_centres.sql: a centre point for every
unit in public.wine_region_communes (the villages on the My wines globe).

Product owner, 2026-11-29: "Prepare it" (the village centres data step),
then "Yes, download both" for the two inputs below.

Method, nothing traced or guessed:
- Each unit's centre comes from its own official boundary: the same
  geometry the region outlines were built from. European units from
  Eurostat GISCO LAU 2024, 1:1M (LAU_RG_01M_2024_4326.geojson,
  (c) EuroGeographics), keyed on GISCO_ID; every other unit from the
  repo's own boundary files (wine_regions/outlines/geometry/*.geojson),
  keyed on unit_id. Never matched on a name.
- The point is the centroid of the unit (of its largest piece, for a
  unit in several pieces) when the centroid lies inside it; otherwise (a crescent, a coastal unit with islands) shapely's
  point_on_surface, which always does. Rounded to 5 decimals (~1 m).
- A unit that is in more than one region gets the same centre in each:
  it is the same place.
- A unit only partly inside its region (is_partial) gets the centre of
  the whole unit, which can sit outside the region's outline. Counted
  and listed in the report, not moved.

Run from the repo root, with shapely installed:
    python -I supabase/data/enrichment/vineyards_global/build_wine_region_commune_centres.py \\
        /path/to/LAU_RG_01M_2024_4326.geojson
"""
import csv
import glob
import json
import os
import sys

from shapely.geometry import Point, shape

HERE = os.path.dirname(os.path.abspath(__file__))
OUTLINES = os.path.join(HERE, '..', 'wine_regions', 'outlines')
OUT_SQL = os.path.join(HERE, 'prepared_wine_region_commune_centres.sql')
OUT_REPORT = os.path.join(HERE, 'wine_region_commune_centres_report.md')

# Units given no centre: their boundary does not stand for the place the
# list means. Held back, left NULL, logged; never guessed.
HELD = {
    'PT_310310': 'wr_0105 lists the whole municipality of Funchal under '
                 'the id of one parish, Funchal (Sé), whose land in LAU '
                 '2024 is mostly the Selvagens islands, 280 km south. A '
                 'centre would land there. Needs the list fixed first.',
}


def load_units():
    """(region_code, unit_id) -> partial, exactly as the village loader
    (build_wine_region_communes.py) reads them."""
    units = {}
    for path in sorted(glob.glob(os.path.join(OUTLINES, 'communes', 'wr_*.csv'))):
        for r in csv.DictReader(open(path, encoding='utf-8')):
            key = (r['region_code'], r['gisco_id'])
            units[key] = units.get(key, False) or bool(r['partial'].strip())
    return units


def load_geometry(lau_path, wanted):
    geoms, source = {}, {}
    for path in sorted(glob.glob(os.path.join(OUTLINES, 'geometry', '*.geojson'))):
        for f in json.load(open(path, encoding='utf-8'))['features']:
            gid = f['properties']['unit_id']
            if gid in wanted:
                geoms[gid] = shape(f['geometry']).buffer(0)
                source[gid] = os.path.basename(path)
    for f in json.load(open(lau_path, encoding='utf-8'))['features']:
        gid = f['properties']['GISCO_ID']
        if gid in wanted and gid not in geoms:
            geoms[gid] = shape(f['geometry']).buffer(0)
            source[gid] = 'GISCO LAU 2024'
    return geoms, source


def centre(g):
    # A unit in several pieces (islands, exclaves) is centred on its
    # largest piece: the whole's centroid can fall in the sea, and a point
    # on its surface can land on a far island (Funchal's municipality
    # includes the Selvagens, 280 km south; found 2026-11-29).
    if g.geom_type == 'MultiPolygon':
        g = max(g.geoms, key=lambda part: part.area)
    c = g.centroid
    if g.contains(c):
        return c, 'centroid'
    return g.point_on_surface(), 'point_on_surface'


def main(lau_path):
    units = load_units()
    wanted = {gid for _, gid in units}
    geoms, source = load_geometry(lau_path, wanted)
    missing = sorted(wanted - geoms.keys())
    if missing:
        sys.exit(f'{len(missing)} units have no boundary: {missing[:20]}')

    points, how = {}, {}
    for gid in sorted(wanted - HELD.keys()):
        p, method = centre(geoms[gid])
        if not geoms[gid].contains(p):
            sys.exit(f'{gid}: centre not inside its own unit')
        points[gid] = (round(p.y, 5), round(p.x, 5))
        how[gid] = method

    # Check against the region outlines: a whole unit's centre must lie in
    # its region (within ~1 km, the outlines' simplification); a partial
    # unit's may not, and is listed.
    outlines = json.load(open(os.path.join(OUTLINES, 'outlines.json'), encoding='utf-8'))
    region_shape = {code: shape({'type': 'MultiPolygon', 'coordinates': polys})
                    for code, polys in outlines.items()}
    outside_whole, outside_partial = [], []
    for (rc, gid), partial in sorted(units.items()):
        if gid in HELD:
            continue
        lat, lng = points[gid]
        if rc not in region_shape:
            continue
        if region_shape[rc].buffer(0.01).contains(Point(lng, lat)):
            continue
        km = region_shape[rc].distance(Point(lng, lat)) * 111
        (outside_partial if partial else outside_whole).append((rc, gid, km))

    held_sql = ', '.join(f"'{g}'" for g in sorted(HELD))
    rows = ',\n'.join(f"  ('{gid}', {lat}, {lng})" for gid, (lat, lng) in sorted(points.items()))
    n_rows = len(units)
    n_held = sum(1 for _, gid in units if gid in HELD)
    sql = f"""-- Centre points for public.wine_region_communes (migration
-- 20261101740000 left them NULL), for the village dots on the My wines
-- globe. Generated by build_wine_region_commune_centres.py, 2026-11-29:
-- {len(points)} distinct units covering {n_rows - n_held} of {n_rows} rows;
-- {n_held} held back on purpose (see the report). Each centre is
-- the unit's own official boundary's centroid (or a point on its surface
-- when the centroid falls outside it): GISCO LAU 2024 for Europe, the
-- repo's outlines/geometry files elsewhere. Keyed on the unit id, never a
-- name. See wine_region_commune_centres_report.md.
--
-- PREPARED -- review before applying. Data only, no schema change.
-- Fills only rows whose centre is still NULL (never overwrites), and
-- stops as a whole unless exactly the held back rows stay without one.

begin;

with src(commune_code, latitude, longitude) as (values
{rows}
)
update public.wine_region_communes c
set latitude = s.latitude, longitude = s.longitude
from src s
where c.commune_code = s.commune_code
  and c.latitude is null and c.longitude is null;

do $$
begin
  if (select count(*) from public.wine_region_communes
      where latitude is null or longitude is null) <> {n_held}
     or exists (select 1 from public.wine_region_communes
                where (latitude is null) <> (commune_code in ({held_sql}))) then
    raise exception 'expected exactly the {n_held} held back villages without a centre, stopping';
  end if;
end $$;

commit;
"""
    open(OUT_SQL, 'w', encoding='utf-8').write(sql)

    by_source = {}
    for gid in points:
        by_source[source[gid]] = by_source.get(source[gid], 0) + 1
    fallback = sorted(g for g, m in how.items() if m == 'point_on_surface')
    report = [
        '# Village centres: build report',
        '',
        f'Generated 2026-11-29 by `build_wine_region_commune_centres.py`.',
        f'GISCO file sha256 `{sha256(lau_path)}`.',
        '',
        f'- Rows in the village lists: {n_rows}; given a centre: {n_rows - n_held}; held back: {n_held}.',
        f'- Distinct units with a centre: {len(points)}.',
        '- Boundary source per unit: ' + ', '.join(f'{k} {v}' for k, v in sorted(by_source.items())) + '.',
        f'- Centroid used: {len(points) - len(fallback)}; point on surface (centroid fell outside the unit): {len(fallback)}.',
        f'- Whole units whose centre falls outside their region outline (beyond ~1 km): {len(outside_whole)}.',
        f'- Partial units whose centre falls outside their region outline: {len(outside_partial)} (expected: the unit is drawn whole, only part is in the region).',
        '',
        '## Whole units outside their region outline',
        '',
    ]
    report += [
        'The centre is inside the unit itself in every case; it is the',
        "region's drawn outline that leaves the unit out (the outline drops",
        'pieces and closes notches when simplified, see outlines/README.md).',
        'Kept, not moved; the three over 10 km away are worth a look at the',
        'outline, not at the centre.',
        '',
    ]
    report += [f'- {rc} {gid} ({points[gid][0]}, {points[gid][1]}), {km:.1f} km outside' for rc, gid, km in outside_whole] or ['None.']
    report += ['', '## Held back, no centre', '']
    report += [f'- {g}: {why}' for g, why in sorted(HELD.items())]
    report += ['', '## Point on surface instead of centroid', '']
    report += [f'- {gid}' for gid in fallback] or ['None.']
    report += ['', '## Partial units outside their region outline', '']
    report += [f'- {rc} {gid}, {km:.1f} km' for rc, gid, km in outside_partial] or ['None.']
    open(OUT_REPORT, 'w', encoding='utf-8').write('\n'.join(report) + '\n')
    print(f'{n_rows} rows, {len(points)} units; fallback {len(fallback)}; '
          f'outside whole {len(outside_whole)}, partial {len(outside_partial)}; sources {by_source}')


def sha256(path):
    import hashlib
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for block in iter(lambda: f.read(1 << 20), b''):
            h.update(block)
    return h.hexdigest()


if __name__ == '__main__':
    main(sys.argv[1])
