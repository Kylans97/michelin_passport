"""Deep site read and monument registers: build the prepared import (2026-12-04).

    python3 build_deep_import.py existing_features.csv

existing_features.csv is a read-only export from production of the features
these restaurants already have (restaurant_code, feature). Writes
prepared_deep_features_20261204.sql and DEEP_REVIEW.md beside this script.
Nothing touches the database.

- staging/deep_*.csv: rows whose evidence is text (or text and photo) go in as
  venue_features with source 'site' and set_by 'claude-research'. Rows that
  rest on a photo alone are not here: they go to the review page
  (build_atmosphere.py seed).
- staging/registers_*.csv: a protected monument matched on address (and
  location) becomes historic_building = yes with source 'register' and the
  register's own page as source_url. Inventory entries and unclear rows are
  listed, not written.
- Never written: a value the database would refuse, a feature the restaurant
  already has, two different values for one feature (listed for review).
"""

import csv
import glob
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
DATE = '2026-12-04'
KINDS = {
    'sharing_plates': {'yes', 'no'}, 'wine_by_glass': {'yes', 'no'},
    'dress_code': {'casual', 'smart', 'formal'}, 'children_welcome': {'yes', 'no'},
    'dogs_welcome': {'yes', 'no'}, 'wheelchair_access': {'yes', 'no'}, 'garden': {'yes', 'no'},
    'view': {'water', 'city', 'garden', 'countryside'}, 'rooftop': {'yes', 'no'},
    'open_kitchen': {'yes', 'no'}, 'live_music': {'yes', 'no'}, 'has_rooms': {'yes', 'no'},
    'own_produce': {'yes', 'no'}, 'dinner_minutes': 'number',
}
QUOTED_ELSEWHERE = re.compile(r'review|guest|gast|michelin|gault|meta description|press', re.I)
# A researcher's doubt in the note sends a text fact to the review page
# instead (build_atmosphere.py seed uses the same pattern).
DOUBT = re.compile(r'\bonly\b|part of|sister|group|passing|weak|\bmay\b|might|unclear|not clear|reviewer|'
                   r'check|belongs|bar\b|private room|chef.s table|upper bound|nearby|separate', re.I)


def q(v):
    return 'NULL' if v is None or v == '' else "'" + str(v).replace("'", "''") + "'"


def main(existing_path):
    meta = {}
    for p in glob.glob(os.path.join(HERE, 'inputs', 'atmosphere_*.csv')):
        for r in csv.DictReader(open(p)):
            meta[r['restaurant_code']] = r
    existing = {(r['restaurant_code'], r['feature']) for r in csv.DictReader(open(existing_path))}
    review, chosen = [], {}

    for p in sorted(glob.glob(os.path.join(HERE, 'staging', 'deep_*.csv'))):
        for r in csv.DictReader(open(p)):
            code, f, v = r['restaurant_code'], (r['feature'] or '').strip(), (r['value'] or '').strip()
            if not f or code not in meta:
                continue
            name = meta[code]['name']
            if r['evidence_kind'] not in ('text', 'both'):
                continue  # photo alone: the review page
            kind = KINDS.get(f)
            ok = (kind == 'number' and re.fullmatch(r'[1-9][0-9]{0,3}', v)) or (isinstance(kind, set) and v in kind)
            if not ok:
                review.append(('deep', name, f'{f} = {v!r} is not a value the database takes'))
                continue
            if not r['source_url'].startswith('https://') or not r['evidence'].strip():
                review.append(('deep', name, f'{f}: no evidence or no https source'))
                continue
            if DOUBT.search(r['notes'] or ''):
                continue  # to the review page
            if QUOTED_ELSEWHERE.search(r['notes'] or ''):
                review.append(('deep', name, f'{f} = {v}: the note says the words may not be the venue\'s own: {r["notes"][:160]}'))
                continue
            key = (code, f)
            if key in chosen and chosen[key][0] != v:
                review.append(('deep', name, f'{f}: {chosen[key][0]} and {v} both found; neither written'))
                chosen[key] = (None, None)
                continue
            if key not in chosen:
                chosen[key] = (v, r['source_url'])

    for p in sorted(glob.glob(os.path.join(HERE, 'staging', 'registers_*.csv'))):
        for r in csv.DictReader(open(p)):
            code = r['restaurant_code']
            if code not in meta:
                continue
            name = meta[code]['name']
            status, cert = r['register_status'], r['certainty']
            if status == 'protected' and cert == 'confirmed' and r['match'].startswith('address') \
                    and r['register_url'].startswith('https://'):
                chosen[(code, 'historic_building')] = ('yes', r['register_url'], 'register')
            elif status == 'inventory':
                review.append(('register', name, f"in the heritage inventory, not protected: {r['monument_name']} {r['register_url']}"))
            elif cert != 'confirmed' or status == 'protected':
                review.append(('register', name, f"{status or 'unclear'}: {r['notes'][:200]}"))

    rows = []
    for (code, f), val in sorted(chosen.items()):
        v, url = val[0], val[1]
        if v is None:
            continue
        if (code, f) in existing:
            review.append(('existing', meta[code]['name'], f'{f} already set in production; not written'))
            continue
        src = val[2] if len(val) > 2 else 'site'
        rows.append((code, meta[code]['country_code'], f, v, url, src))

    name = f'prepared_deep_features_{DATE.replace("-", "")}.sql'
    counts = {}
    for r in rows:
        counts[r[2]] = counts.get(r[2], 0) + 1
    out = [f'-- Deep site read and monument registers: venue features ({DATE})', '--',
           "-- From staging/deep_*.csv (what each venue's own site states in words: menus,",
           '-- wine lists, practical pages; source site, set_by claude-research) and',
           '-- staging/registers_*.csv (a protected monument at the same address in the',
           '-- official register; source register, the register page as source_url).',
           '-- Photo-only facts are not here: they wait on the review page. Needs',
           '-- migration 20261102420000 (the new feature kinds and the register source).',
           f'-- {len(rows)} rows: ' + ', '.join(f'{k} {n}' for k, n in sorted(counts.items())) + '.',
           '--', '-- Apply only after review, from the repo root:',
           '--   supabase db query --linked --yes --file supabase/data/enrichment/atmosphere/' + name,
           '-- One transaction; every guard raises, which rolls the whole file back.', '', 'begin;', '',
           'create temp table _f (restaurant_code text, country_code text, feature text, value text, source_url text, source text) on commit drop;', '',
           'insert into _f values']
    out += [f'  ({q(c)}, {q(cc)}, {q(f)}, {q(v)}, {q(u)}, {q(s)})' + (',' if i < len(rows) - 1 else ';')
            for i, (c, cc, f, v, u, s) in enumerate(rows)]
    out += ['', 'do $$', 'declare n int;', 'begin',
            f"  if (select count(*) from _f) <> {len(rows)} then raise exception 'expected {len(rows)} rows'; end if;",
            '  select count(distinct t.restaurant_code) into n from _f t',
            '    left join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code',
            '   where r.id is null;',
            "  if n <> 0 then raise exception '% codes do not resolve to a restaurant in their country', n; end if;",
            '  if exists (select 1 from _f t join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code',
            "              join public.venue_features vf on vf.venue_type = 'restaurant' and vf.venue_id = r.id and vf.feature = t.feature)",
            "  then raise exception 'one of these features is already set: this file has run before, or a venue set its own'; end if;",
            'end $$;', '',
            'insert into public.venue_features (venue_type, venue_id, feature, value, source, source_url, checked_on, set_by)',
            f"select 'restaurant', r.id, t.feature, t.value, t.source, t.source_url, date '{DATE}', 'claude-research'",
            '  from _f t join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code;',
            '', 'commit;', '']
    open(os.path.join(HERE, name), 'w').write('\n'.join(out))

    lines = ['# Deep read and registers: held back and for review (2026-12-04)', '',
             'Written by build_deep_import.py. Nothing here is in the prepared SQL file.', '']
    for section in ('deep', 'register', 'existing'):
        items = [(n, w) for s, n, w in review if s == section]
        if items:
            lines += [f'## {section.capitalize()} ({len(items)})', ''] + [f'- **{n}**: {w}' for n, w in items] + ['']
    open(os.path.join(HERE, 'DEEP_REVIEW.md'), 'w').write('\n'.join(lines))
    print(f'{name}: {len(rows)} rows {counts}; review items {len(review)}')


if __name__ == '__main__':
    main(sys.argv[1])
