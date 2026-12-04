"""Atmosphere suggestions: from research to review, from review to import.

    python3 build_atmosphere.py seed
        Reads staging/atmosphere_*.csv and writes review_seed.json: one
        document per restaurant with its suggestions, for the review page
        (https://claude.ai/artifact/BFhVkTjXd1LXCcTdyf8Vta, collection
        `restaurants`). Checks every row: a known feature, an allowed value,
        evidence and an https source.

    python3 build_atmosphere.py import decisions.json
        Reads the review page's `decisions` collection (saved as JSON by
        Claude with ArtifactData) and writes
        prepared_atmosphere_features_<date>.sql: only accepted suggestions,
        as venue_features with source 'editorial' (a person decided, on the
        evidence), set_by 'product-owner-review', the evidence page as
        source_url. Nothing touches the database.

Why a human decides: candles, a fireplace or a warm room are judgements from
photos and words, not facts a site states outright. CLAUDE.md, never guess.
"""

import csv
import glob
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
FEATURES = {'candlelit': {'yes'}, 'fireplace': {'yes'}, 'warm_interior': {'yes'}, 'noise': {'quiet', 'lively'},
            # From the deep read: only the rows that rest on a photo alone come
            # here; what the site says in words goes straight into the import.
            'garden': {'yes'}, 'view': {'water', 'city', 'garden', 'countryside'},
            'rooftop': {'yes'}, 'open_kitchen': {'yes'}}
PHOTO_FEATURES = {'garden', 'view', 'rooftop', 'open_kitchen'}
# Text facts from the deep read that a researcher doubted come here too.
DEEP_KINDS = {'sharing_plates': {'yes', 'no'}, 'wine_by_glass': {'yes', 'no'},
              'dress_code': {'casual', 'smart', 'formal'}, 'children_welcome': {'yes', 'no'},
              'dogs_welcome': {'yes', 'no'}, 'wheelchair_access': {'yes', 'no'}, 'live_music': {'yes', 'no'},
              'has_rooms': {'yes', 'no'}, 'own_produce': {'yes', 'no'}}
DOUBT = re.compile(r'\bonly\b|part of|sister|group|passing|weak|\bmay\b|might|unclear|not clear|reviewer|'
                   r'check|belongs|bar\b|private room|chef.s table|upper bound|nearby|separate', re.I)
DATE = '2026-12-04'


def inputs():
    out = {}
    for p in glob.glob(os.path.join(HERE, 'inputs', 'atmosphere_*.csv')):
        for r in csv.DictReader(open(p)):
            out[r['restaurant_code']] = r
    return out


def staged():
    rows = []
    for p in sorted(glob.glob(os.path.join(HERE, 'staging', 'atmosphere_*.csv'))):
        rows += list(csv.DictReader(open(p)))
    for p in sorted(glob.glob(os.path.join(HERE, 'staging', 'deep_*.csv'))):
        for r in csv.DictReader(open(p)):
            photo_only = r['feature'] in PHOTO_FEATURES and r['evidence_kind'] == 'photo'
            doubted = r['evidence_kind'] in ('text', 'both') and DOUBT.search(r['notes'] or '')
            if photo_only or doubted:
                r.setdefault('photo_count', '')
                rows.append(r)
    return rows


def seed():
    meta = inputs()
    docs, problems, none = {}, [], 0
    for r in staged():
        code, f = r['restaurant_code'], (r['feature'] or '').strip()
        if code not in meta:
            problems.append(f'{code}: not in the inputs')
            continue
        if not f:
            none += 1
            continue
        allowed = {**FEATURES, **DEEP_KINDS}
        if f not in allowed:
            continue
        v = (r['value'] or '').strip()
        if v not in allowed[f]:
            problems.append(f"{meta[code]['name']}: {f} = {v!r} is not allowed")
            continue
        if f == 'noise' and r['evidence_kind'] != 'text':
            problems.append(f"{meta[code]['name']}: noise from a photo, dropped")
            continue
        if not r['evidence'].strip() or not r['source_url'].startswith('https://'):
            problems.append(f"{meta[code]['name']}: {f} without evidence or an https source, dropped")
            continue
        m = meta[code]
        d = docs.setdefault(code, {'name': m['name'], 'city': m['city'], 'country': m['country_code'],
                                   'group': m['group'], 'suggestions': []})
        if any(s['feature'] == f for s in d['suggestions']):
            problems.append(f"{m['name']}: {f} suggested twice, first kept")
            continue
        d['suggestions'].append({'feature': f, 'value': v, 'evidence_kind': r['evidence_kind'],
                                 'evidence': r['evidence'][:300], 'photo_count': int(r['photo_count'] or 0),
                                 'source_url': r['source_url'], 'note': (r['notes'] or '').strip()[:300]})
    json.dump(docs, open(os.path.join(HERE, 'review_seed.json'), 'w'), ensure_ascii=False, indent=1)
    counts = {}
    for d in docs.values():
        for s in d['suggestions']:
            counts[s['feature']] = counts.get(s['feature'], 0) + 1
    print(f'{len(docs)} restaurants with suggestions, {sum(counts.values())} suggestions {counts}; '
          f'{none} restaurants with none; {len(problems)} dropped')
    for p in problems:
        print('  -', p)


def q(v):
    return 'NULL' if v is None or v == '' else "'" + str(v).replace("'", "''") + "'"


def build_import(decisions_path):
    seedd = json.load(open(os.path.join(HERE, 'review_seed.json')))
    meta = inputs()
    decisions = json.load(open(decisions_path))
    rows, rejected, pending = [], 0, 0
    for code, doc in sorted(seedd.items()):
        dec = (decisions.get(code) or {}).get('features', {})
        for s in doc['suggestions']:
            d = dec.get(s['feature'])
            if d == 'accept':
                rows.append((code, meta[code]['country_code'], s['feature'], s['value'], s['source_url']))
            elif d == 'reject':
                rejected += 1
            else:
                pending += 1
    name = f'prepared_atmosphere_features_{DATE.replace("-", "")}.sql'
    out = [f'-- Atmosphere features accepted on the review page ({DATE})', '--',
           '-- Suggested by research agents from each venue\'s own website (its photos',
           '-- and words; no image stored), then accepted one by one by the product',
           '-- owner on https://claude.ai/artifact/BFhVkTjXd1LXCcTdyf8Vta. source =',
           "-- 'editorial', set_by = 'product-owner-review'; the evidence page is the",
           f'-- source_url. {len(rows)} accepted, {rejected} rejected, {pending} not decided (not written).',
           '--', '-- Apply only after review, from the repo root:',
           '--   supabase db query --linked --yes --file supabase/data/enrichment/atmosphere/' + name,
           '-- One transaction; every guard raises, which rolls the whole file back.', '', 'begin;', '',
           'create temp table _f (restaurant_code text, country_code text, feature text, value text, source_url text) on commit drop;', '',
           'insert into _f values']
    out += [f'  ({q(c)}, {q(cc)}, {q(f)}, {q(v)}, {q(u)})' + (',' if i < len(rows) - 1 else ';')
            for i, (c, cc, f, v, u) in enumerate(rows)]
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
            f"select 'restaurant', r.id, t.feature, t.value, 'editorial', t.source_url, date '{DATE}', 'product-owner-review'",
            '  from _f t join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code;',
            '', 'commit;', '']
    open(os.path.join(HERE, name), 'w').write('\n'.join(out))
    print(f'{name}: {len(rows)} accepted, {rejected} rejected, {pending} not decided')


if __name__ == '__main__':
    if sys.argv[1:2] == ['seed']:
        seed()
    elif sys.argv[1:2] == ['import'] and len(sys.argv) == 3:
        build_import(sys.argv[2])
    else:
        print(__doc__)
