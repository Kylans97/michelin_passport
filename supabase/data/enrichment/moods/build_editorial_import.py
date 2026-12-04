"""Turn the filled-in editorial pass into a prepared import.

The sheet "Concierge: editorial pass, Mantelier Selection" (Google Drive,
Mantelier Marketing) starts as editorial_pass_selection_20261204.csv. Once
it is filled in, export it as CSV (or read it with the Drive connector) and
run:

    python3 supabase/data/enrichment/moods/build_editorial_import.py <filled.csv>

It writes prepared_editorial_features_<date>.sql beside this script and
prints what it took and what it skipped. Nothing touches the database; the
file is applied only on the product owner's yes:

    supabase db query --linked --yes --file supabase/data/enrichment/moods/prepared_editorial_features_<date>.sql

Rules (MOOD_SEARCH_PLAN.md, the guide in Drive):
- only filled cells; a blank is unknown and is never written;
- every row needs filled_by and filled_on, and how_known 'bezoek' (a visit,
  stored as source 'editorial') or 'venue' (the venue said so, stored as
  source 'venue');
- values must be the allowed ones; anything else stops the build;
- a feature the venue's own site already gave (already_known) is not
  overwritten: such a cell is reported and skipped.
"""

import csv
import datetime
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ALLOWED = {
    'room_size': {'intimate', 'medium', 'large'},
    'candlelit': {'yes', 'no'},
    'warm_interior': {'yes', 'no'},
    'fireplace': {'yes', 'no'},
    'noise': {'quiet', 'lively'},
    'worth_the_journey': {'yes'},
}
SOURCE = {'bezoek': 'editorial', 'visit': 'editorial', 'venue': 'venue'}


def q(v):
    return 'NULL' if v in (None, '') else "'" + str(v).replace("'", "''") + "'"


def main(path):
    rows = list(csv.DictReader(open(path, encoding='utf-8-sig')))
    out, skipped, problems = [], [], []
    for r in rows:
        values = {f: (r.get(f) or '').strip().lower() for f in ALLOWED}
        if not any(values.values()):
            continue
        name = r['name']
        who = (r.get('filled_by') or '').strip()
        when = (r.get('filled_on') or '').strip()
        how = (r.get('how_known') or '').strip().lower()
        if not who or not when or how not in SOURCE:
            problems.append(f'{name}: needs filled_by, filled_on and how_known (bezoek or venue)')
            continue
        try:
            when = datetime.date.fromisoformat(when).isoformat()
        except ValueError:
            try:
                when = datetime.datetime.strptime(when, '%d-%m-%Y').date().isoformat()
            except ValueError:
                problems.append(f'{name}: filled_on {when!r} is not a date (use 2026-12-04 or 04-12-2026)')
                continue
        known = {kv.split('=')[0].strip() for kv in (r.get('already_known') or '').split(';') if '=' in kv}
        for f, v in values.items():
            if not v:
                continue
            if v not in ALLOWED[f]:
                problems.append(f'{name}: {f} = {v!r} is not one of {sorted(ALLOWED[f])}')
                continue
            if f in known:
                skipped.append(f'{name}: {f} already comes from the venue site; left as it is')
                continue
            out.append((r['restaurant_code'], r['country'], f, v, SOURCE[how], when, who))

    if problems:
        print('Not built, fix these first:')
        for p in problems:
            print('  -', p)
        sys.exit(1)
    if not out:
        print('Nothing filled in yet.')
        return

    stamp = datetime.date.today().strftime('%Y%m%d')
    name = f'prepared_editorial_features_{stamp}.sql'
    lines = [
        f'-- Editorial features for the Mantelier Selection ({stamp})',
        '--',
        '-- From the filled-in editorial pass (Drive: "Concierge: editorial pass,',
        f'-- Mantelier Selection"), built by build_editorial_import.py from {os.path.basename(path)}.',
        "-- source 'editorial' = the person in set_by was there; 'venue' = the venue said so.",
        '-- Features the venue site already gave are not overwritten.',
        '--',
        '-- Apply only after review, from the repo root:',
        f'--   supabase db query --linked --yes --file supabase/data/enrichment/moods/{name}',
        '-- One transaction; every guard raises, which rolls the whole file back.',
        '',
        'begin;',
        '',
        'create temp table _e (restaurant_code text, country_code text, feature text, value text,',
        '  source text, checked_on date, set_by text) on commit drop;',
        '',
        'insert into _e values',
    ]
    lines += [f'  ({q(c)}, {q(cc)}, {q(f)}, {q(v)}, {q(s)}, {q(d)}, {q(w)})' + (',' if i < len(out) - 1 else ';')
              for i, (c, cc, f, v, s, d, w) in enumerate(out)]
    lines += [
        '',
        'do $$',
        'declare n int;',
        'begin',
        f"  if (select count(*) from _e) <> {len(out)} then raise exception 'expected {len(out)} rows'; end if;",
        '  select count(distinct e.restaurant_code) into n from _e e',
        '    left join public.restaurants r on r.restaurant_code = e.restaurant_code and r.country_code = e.country_code',
        '   where r.id is null;',
        "  if n <> 0 then raise exception '% codes do not resolve to a restaurant in their country', n; end if;",
        '  if exists (select 1 from _e e join public.restaurants r on r.restaurant_code = e.restaurant_code',
        "              join public.venue_features vf on vf.venue_type = 'restaurant' and vf.venue_id = r.id and vf.feature = e.feature)",
        "  then raise exception 'one of these features is already set: this file has run before, or the venue set it'; end if;",
        'end $$;',
        '',
        'insert into public.venue_features (venue_type, venue_id, feature, value, source, source_url, checked_on, set_by)',
        "select 'restaurant', r.id, e.feature, e.value, e.source, null, e.checked_on, e.set_by",
        '  from _e e join public.restaurants r on r.restaurant_code = e.restaurant_code and r.country_code = e.country_code;',
        '',
        'commit;',
        '',
    ]
    open(os.path.join(HERE, name), 'w').write('\n'.join(lines))
    print(f'Wrote {name}: {len(out)} features from {len({o[0] for o in out})} restaurants.')
    for s in skipped:
        print('  skipped:', s)


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit('usage: build_editorial_import.py <filled.csv>')
    main(sys.argv[1])
