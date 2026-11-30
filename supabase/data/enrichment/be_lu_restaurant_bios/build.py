"""Assemble the BE and LU bio files from the per-batch research.

Usage: python3 -I build.py <scratch folder>

Reads todo.csv (the production read-only list of open BE/LU restaurants
without a starting value, 2026-11-30) and out_batch*.csv /
out_batch*_evidence.csv from the scratch folder, and writes, next to this
script:

  be_lu_restaurant_bios.csv           review file, one row per restaurant
  be_lu_restaurant_bios_evidence.csv  facts per bio, with URL and wording
  be_restaurant_bios_load.sql         load for the written BE bios
  lu_restaurant_bios_load.sql         load for the written LU bios

Restaurants with no website_url in the catalogue are blank by rule.
"""
import csv
import glob
import os
import re
import sys

here = os.path.dirname(os.path.abspath(__file__))
scratch = sys.argv[1]

todo = list(csv.DictReader(open(os.path.join(scratch, 'todo.csv'), encoding='utf-8')))
bios, ev = {}, {}
for p in sorted(glob.glob(os.path.join(scratch, 'out_batch[0-9].csv'))):
    for r in csv.DictReader(open(p, encoding='utf-8')):
        assert r['restaurant_code'] not in bios, r['restaurant_code']
        bios[r['restaurant_code']] = r
for p in sorted(glob.glob(os.path.join(scratch, 'out_batch[0-9]_evidence.csv'))):
    for r in csv.DictReader(open(p, encoding='utf-8')):
        ev[r['restaurant_code']] = r

DASH = re.compile(r'[–—―−]|(^|\s)[-‐‑](\s|$)')
AWARD = re.compile(r'michelin|bib gourmand|gault|millau|50 best|\bstarr?ed\b|\bstars?\b', re.I)

# Review pass (2026-11-30, every bio read): (old, new, why). Each edit is
# appended to that row's notes so the change stays visible.
REVIEW_EDITS = {
    'rest_0157': ('with more natural light', 'with abundant natural light',
                  '"more natural light" compared with before the reopening; dated'),
    'rest_0168': ('Two generations of the Meewis family now run it', 'Two generations of the Meewis family run it',
                  '"now" dates'),
    'rest_0848': ('close to where the restaurant now stands', 'close to where the restaurant stands',
                  '"now" dates'),
    'rest_0861': ('opened more than 25 years ago and led since 2023', 'led since 2023',
                  '"more than 25 years ago" dates'),
    'rest_0824': (' The restaurant has ample parking, including charging points for electric cars.', '',
                  'parking line dropped, not about the restaurant'),
    'rest_0872': ('an almost century-old establishment', 'a long-standing house',
                  '"presque centenaire" will go out of date'),
    'rest_0287': ('who trained the chefs Guillaume Rotario and Fabien Duvauchelle who lead the kitchen, and lobster',
                  'and the kitchen is led by Guillaume Rotario and Fabien Duvauchelle, chefs he trained himself. Lobster',
                  'sentence untangled'),
    'rest_0293': ('fields is René Mathieu\'s restaurant within', 'Fields is the restaurant of chef René Mathieu within',
                  'sentence no longer starts lower case'),
}

rows, evrows, problems = [], [], []
for t in todo:
    code = t['restaurant_code']
    if t['website_url'] == 'NULL':
        rows.append(dict(restaurant_code=code, country_code=t['country_code'], name=t['name'],
                         bio='', source_url='', read_on='2026-11-30',
                         notes='No website_url in the catalogue; not looked up elsewhere.'))
        evrows.append(dict(restaurant_code=code, name=t['name'], facts=''))
        continue
    b = bios.get(code)
    if b is None:
        problems.append(f'{code} missing from batch output')
        continue
    bio = (b['bio'] or '').strip()
    notes = (b.get('notes') or '').strip()
    if code in REVIEW_EDITS:
        old, new, why = REVIEW_EDITS[code]
        if old not in bio:
            problems.append(f'{code} review edit does not match')
        bio = bio.replace(old, new)
        notes = (notes + ' ' if notes else '') + f'Review edit: {why}.'
    if bio:
        if DASH.search(bio): problems.append(f'{code} dash')
        if AWARD.search(bio): problems.append(f'{code} award word')
        if len(bio) > 900: problems.append(f'{code} over 900')
        if not b['source_url'].startswith('http'): problems.append(f'{code} source_url')
        if not (ev.get(code) or {}).get('facts', '').strip(): problems.append(f'{code} no evidence')
    rows.append(dict(restaurant_code=code, country_code=t['country_code'], name=t['name'],
                     bio=bio, source_url=b['source_url'].strip(), read_on=b['read_on'] or '2026-11-30',
                     notes=notes))
    evrows.append(dict(restaurant_code=code, name=t['name'], facts=(ev.get(code) or {}).get('facts', '')))

if problems:
    sys.exit('\n'.join(problems))

with open(os.path.join(here, 'be_lu_restaurant_bios.csv'), 'w', newline='', encoding='utf-8') as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0].keys())); w.writeheader(); w.writerows(rows)
with open(os.path.join(here, 'be_lu_restaurant_bios_evidence.csv'), 'w', newline='', encoding='utf-8') as f:
    w = csv.DictWriter(f, fieldnames=list(evrows[0].keys())); w.writeheader(); w.writerows(evrows)


def q(s):
    assert '$b$' not in s
    return f'$b${s}$b$'


def load_sql(cc, label):
    written = [r for r in rows if r['country_code'] == cc and r['bio']]
    n = len(written)
    values = ',\n'.join(
        f"  ({q(r['restaurant_code'])}, {q(cc)}, {q(r['bio'])}, {q(r['source_url'].split()[0])}, date {q(r['read_on'])})"
        for r in written)
    return f"""-- Load the bios of {n} open restaurants in {label} ({cc}) that had no starting
-- value on 2026-11-30. Source and review file: be_lu_restaurant_bios.csv;
-- the facts behind each bio are in be_lu_restaurant_bios_evidence.csv.
-- Generated by build.py.
--
-- Applied to production 2026-11-30 on the product owner's go ("Yes, load them").
--
-- Same guards as the NL loads. Each row resolves on restaurant_code AND
-- country_code = '{cc}', never on name, and the transaction stops without
-- writing if any code fails to resolve to exactly one restaurant, if any of
-- them already has a starting value, if a bio has a sentence break dash (en
-- or em dash, or a spaced hyphen; hyphenated words are fine) or an award
-- word, or if the loaded count is not {n}.

begin;

create temp table _bios (restaurant_code text primary key, country_code text not null, about_text text not null, source_url text not null, read_on date not null) on commit drop;

insert into _bios (restaurant_code, country_code, about_text, source_url, read_on) values
{values};

do $chk$
declare n_unresolved int; n_existing int; n_bad int;
begin
  select count(*) into n_unresolved from _bios b
  where (select count(*) from public.restaurants r
         where r.restaurant_code = b.restaurant_code and r.country_code = b.country_code) <> 1;
  if n_unresolved > 0 then raise exception '% codes do not resolve to exactly one restaurant in their country', n_unresolved; end if;

  select count(*) into n_existing from _bios b
  join public.restaurants r on r.restaurant_code = b.restaurant_code and r.country_code = b.country_code
  join public.venue_about_starting_values s on s.venue_type = 'restaurant' and s.venue_id = r.id;
  if n_existing > 0 then raise exception '% restaurants already have a starting value', n_existing; end if;

  select count(*) into n_bad from _bios
  where about_text ~ '[\\u2013\\u2014\\u2015\\u2212]' or about_text ~ '(^|\\s)[-\\u2010\\u2011](\\s|$)'
     or about_text ~* '(michelin|bib gourmand|gault|millau|50 best|\\mstarr?ed\\M|\\mstars?\\M)';
  if n_bad > 0 then raise exception '% bios contain a dash or an award word', n_bad; end if;
end $chk$;

insert into public.venue_about_starting_values (venue_type, venue_id, about_text, source_url, read_on)
select 'restaurant', r.id, b.about_text, b.source_url, b.read_on
from _bios b
join public.restaurants r on r.restaurant_code = b.restaurant_code and r.country_code = b.country_code;

do $cnt$ begin
  if (select count(*) from _bios b
      join public.restaurants r on r.restaurant_code = b.restaurant_code and r.country_code = b.country_code
      join public.venue_about_starting_values s on s.venue_type = 'restaurant' and s.venue_id = r.id
      where s.about_text = b.about_text) <> {n}
  then raise exception 'expected {n} loaded starting values'; end if;
end $cnt$;

commit;
""", n


for cc, label, fn in (('BE', 'Belgium', 'be_restaurant_bios_load.sql'), ('LU', 'Luxembourg', 'lu_restaurant_bios_load.sql')):
    sql, n = load_sql(cc, label)
    open(os.path.join(here, fn), 'w', encoding='utf-8').write(sql)
    print(cc, 'written', n, 'blank', sum(1 for r in rows if r['country_code'] == cc and not r['bio']))
