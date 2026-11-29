#!/usr/bin/env python3
"""Round 8 of more wine regions: South Africa (product owner, 2026-11-29:
"we are also missing quite a few south african wine regions, can you add
those?"). Research in <scratch>/round8/za8, made by za8/prep_units.py
(boundaries), za8/make_style.py (style.json, new_grapes.json) and
za8/make_notes.py (each region's notes) from the sourced quotes in
za8/research/.

    <venv with shapely>/bin/python -I build_round8_batch.py <scratch> import
        then run scripts/build_wine_region_outlines.py
    <venv with shapely>/bin/python -I build_round8_batch.py <scratch> sql

Reuses build_world_batch.py; see its docstring for the method.
Boundaries: the SAWIS/VinPro Wine of Origin layer (no licence stated),
re-fetched 2026-11-29 and checked unchanged for the 15 ZA units already
drawn. Every region is drawn; none is a point.
Names, levels and hierarchy: SAWIS, Production areas defined in terms of
the Wine of Origin Scheme, February 2026.
Held back (reasons in wine_regions_round8_report.md): Philadelphia,
Lutzville Valley, Overberg, Swellendam (too few sources for a summary),
Tygerberg and Cape Point (not production areas in the February 2026
list), and the rest of the list.
"""

import importlib.util
import pathlib
import sys

HERE = pathlib.Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location('bw', HERE / 'build_world_batch.py')
bw = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bw)


def codes(start, slugs):
    return [(slug, f'wr_{start + i:04d}') for i, slug in enumerate(slugs)]


# After wr_0275, production's highest on 2026-11-29.
GROUPS = {
    'za8': codes(276, [
        'wellington', 'darling', 'bot-river', 'bamboes-bay', 'cape-agulhas',
        'plettenberg-bay', 'worcester', 'klein-karoo', 'calitzdorp',
        'olifants-river', 'piekenierskloof', 'central-orange-river']),
}
# The research folder is za8, not za: build_world_batch.py copies each
# group's style.json to world_batch/<folder name>/, and world_batch/za/
# holds the first South African batch.
bw.BATCH = [('ZA', 'round8/za8', 'za8_units.geojson', GROUPS['za8'])]
bw.AT = ('AT', 'round8/za8', None, [])
bw.FIRST_APPELLATION = 801  # after wa_0800, production's highest
bw.FIRST_GRAPE = 187  # after gr_0186, production's highest
bw.CATALOGUE = 'grapes_production_20261129_r8.json'
bw.OUTPUT = 'wine_regions_seed_round8_v1.sql'
bw.POINTS = {}


if __name__ == '__main__':
    scratch = pathlib.Path(sys.argv[1])
    if sys.argv[2] == 'import':
        bw.do_import(scratch)
    else:
        bw.do_sql()
