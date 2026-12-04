"""Build the prepared imports for the French restaurants (2026-12-04).

Copied from germany/build_imports_germany_20261204.py, with every hold the German
round added (last-order times, seasonal hours, inferred prices, guide quotes).

Adapted from benelux/build_imports_benelux_20261204.py. Differences: the deep
site read (staging/deep_*.csv, text facts only) joins the venue features; a
restaurant with arrival times in production gets no hours or arrivals; bios
come from staging/bios_fr_*.csv; and a price with no currency sign on the page
is held for review unless BARE_AMOUNT_IS_EURO is set (the product owner's call:
PRICE_CATEGORIES_PLAN.md decision 7 named NL and BE only).

Reads staging/*_<batch>.csv written by the research agents (RESEARCH_BRIEF.md)
and the read-only snapshot of production taken before the build
(state_20261204.csv: what each restaurant already has), and writes five SQL
files and REVIEW.md beside this script. Nothing here touches the database.

Merging: a "b" batch (nl_1b ...) is a rerun of its base batch with a fuller
read. Features merge cell by cell, the b value winning; a disagreement is
listed for review. For hours, prices, booking links and opening dates a
restaurant's rows come from the b batch when it has any there, else from
the base batch.

Rules: only rows marked confirmed; blanks stay blank; identity is code +
country; values checked against the same rules the database enforces;
hours only for a restaurant whose every row has clock times (a week with
some times missing would read as closed days); nothing written where
production already has a value (hours, prices, booking link, opening date,
or that feature); opening dates that describe a takeover, a reopening or the
founding of a wider business are held back.
"""

import csv
import glob
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
STAGING = os.path.join(HERE, 'staging')
DATE = '2026-12-04'
APPLY_DIR = 'supabase/data/enrichment/concierge/france'
# A bare amount on a French menu: held until the product owner decides (set to True then).
BARE_AMOUNT_IS_EURO = os.environ.get('BARE_AMOUNT_IS_EURO') == '1'

inputs = {r['restaurant_code']: r for r in csv.DictReader(open(os.path.join(HERE, 'inputs', 'france_all.csv')))}
state = {r['restaurant_code']: r for r in csv.DictReader(open(os.path.join(HERE, 'state_20261204.csv')))}
# Closed or not running normally (CATALOGUE_FINDINGS.md): nothing is written for them.
EXCLUDED = {'rest_1110': 'Auberge de la Mine: closed for good on 29 November 2026',
            'rest_1091': 'Ivan Vautier: the gastronomic restaurant is gone from its site; a pizzeria in its place',
            'rest_1023': 'Divellec: closed for works to become a new venue',
            'rest_0998': '114 Faubourg: temporarily closed until further notice',
            'rest_0961': 'Akrame: temporarily closed for renovation'}
for _c in EXCLUDED:
    inputs.pop(_c, None)
country = {c: r['country_code'] for c, r in inputs.items()}
name_of = {c: r['name'] for c, r in inputs.items()}
review = []  # (section, restaurant, what)


def is_true(v):
    return v in ('t', 'true')


def batches(kind):
    """{base: (base_rows, b_rows)} for one kind of staging file."""
    out = {}
    for path in sorted(glob.glob(os.path.join(STAGING, f'{kind}_*.csv'))):
        batch = os.path.basename(path)[len(kind) + 1:-4]
        base = batch[:-1] if batch.endswith('b') and not batch.endswith('_b') else batch
        rows = list(csv.DictReader(open(path)))
        for r in rows:
            r['_batch'] = batch
        slot = out.setdefault(base, ([], []))
        slot[1 if batch != base else 0].extend(rows)
    return out


def per_restaurant(kind):
    """Rows per restaurant, the b batch replacing the base where it has any."""
    result = {}
    for base, (a, b) in batches(kind).items():
        by_b = {}
        for r in b:
            by_b.setdefault(r['restaurant_code'], []).append(r)
        for r in a:
            if r['restaurant_code'] not in by_b:
                result.setdefault(r['restaurant_code'], []).append(r)
        for code, rows in by_b.items():
            result.setdefault(code, []).extend(rows)
    for code in list(result):
        if code not in inputs:
            review.append((kind, code, 'code not in the French input list; dropped'))
            del result[code]
    return result


def q(v):
    if v is None or v == '':
        return 'NULL'
    return "'" + str(v).replace("'", "''") + "'"


def header(title, lines, apply_name):
    out = [f'-- {title}', '--']
    out += [f'-- {l}' if l else '--' for l in lines]
    out += ['--', '-- Apply only after review, from the repo root:',
            f'--   supabase db query --linked --yes --file {APPLY_DIR}/{apply_name}',
            '-- One transaction; every guard raises, which rolls the whole file back.', '', 'begin;', '']
    return out


def resolve_guard(table, n):
    return [
        'do $$',
        'declare n int;',
        'begin',
        f"  if (select count(*) from {table}) <> {n} then raise exception 'expected {n} rows'; end if;",
        f'  select count(distinct t.restaurant_code) into n from {table} t',
        '    left join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code',
        '   where r.id is null;',
        "  if n <> 0 then raise exception '% codes do not resolve to a restaurant in their country', n; end if;",
    ]


def values_block(rows):
    return [r + (',' if i < len(rows) - 1 else ';') for i, r in enumerate(rows)]


# ── 1. venue features ────────────────────────────────────────────────

YES_NO = {'terrace', 'bar_seating', 'chefs_table', 'private_room', 'sommelier', 'natural_wine_focus',
          'cocktail_bar', 'bar_after_dinner', 'dj', 'a_la_carte', 'short_menu', 'walk_ins',
          'celebrations_welcome', 'fully_vegetarian', 'fully_vegan', 'vegetarian_menu', 'vegan_menu',
          'vegetarian_on_request'}
CHOICE = {'room_size': {'intimate', 'medium', 'large'}, 'wine_list_size': {'small', 'medium', 'large'}}
FEATURES = sorted(YES_NO | set(CHOICE) | {'max_group', 'music_nights', 'celebration_touch'})


def valid(feature, v):
    if feature in YES_NO:
        return v in ('yes', 'no')
    if feature in CHOICE:
        return v in CHOICE[feature]
    if feature == 'max_group':
        return re.fullmatch(r'[1-9][0-9]{0,3}', v) is not None
    if feature == 'music_nights':
        return re.fullmatch(r'(Mon|Tue|Wed|Thu|Fri|Sat|Sun)(,(Mon|Tue|Wed|Thu|Fri|Sat|Sun))*', v) is not None
    return len(v.strip()) > 0


merged = {}  # code -> {feature: (value, urls)}
for base, (a, b) in batches('features').items():
    for r in a + b:  # base first, so the b batch overwrites
        code = r['restaurant_code']
        if code not in inputs:
            review.append(('features', code, 'code not in the French input list; dropped'))
            continue
        if r['certainty'] != 'confirmed':
            review.append(('features', name_of[code], f"unclear in {r['_batch']}: {r['notes'][:160]}"))
            continue
        if re.search(r'privatis|full buyout|exclusive use|michelin|guide|gault|review|press|quote|infer|never uses|not labell|does not (use|say|call)|not called|my reading|judgement|judgment|hotel.s|refers? to the hotel|whole hotel|resort|casual kitchen|not the starred|for events|other outlet|second outlet', r['notes'] or '', re.I):
            review.append(('features', name_of[code], f"held, the note says some facts come from a quoted guide or review: {r['notes'][:160]}"))
            continue
        urls = ' | '.join(u.strip() for u in r['site_source_urls'].split('|') if u.strip())
        cells = merged.setdefault(code, {})
        for f in FEATURES:
            v = (r.get(f) or '').strip()
            if not v:
                continue
            if f in cells and cells[f][0] != v:
                review.append(('features', name_of[code],
                               f'{f}: {cells[f][0]} in the first read, {v} in {r["_batch"]}; {v} used'))
            cells[f] = (v, urls)

# The deep site read: one fact per row, text evidence only (atmosphere/DEEP_READ_BRIEF.md).
DEEP_KINDS = {
    'sharing_plates': {'yes'}, 'wine_by_glass': {'yes'}, 'dress_code': {'casual', 'smart', 'formal'},
    'children_welcome': {'yes', 'no'}, 'dogs_welcome': {'yes', 'no'}, 'wheelchair_access': {'yes', 'no'},
    'garden': {'yes'}, 'view': {'water', 'city', 'garden', 'countryside'}, 'rooftop': {'yes'},
    'open_kitchen': {'yes'}, 'live_music': {'yes'}, 'has_rooms': {'yes'}, 'own_produce': {'yes'},
    'dinner_minutes': 'number',
}
DOUBT = re.compile(r'\bonly\b|part of|sister|group|passing|weak|\bmay\b|might|unclear|not clear|reviewer|'
                   r'check|belongs|bar\b|private room|chef.s table|upper bound|nearby|separate|judg|minimum|at least|general terms|house-made|not a farm|based on a|second look|midpoint|mid-point|range|up to|bis zu|my reading|interpret|flagged', re.I)
QUOTED_ELSEWHERE = re.compile(r'review|guest|gast|michelin|gault|meta description|press|whole hotel|hotel-wide|the hotel|resort', re.I)
deep = {}  # code -> {feature: (value, url)}
for path in sorted(glob.glob(os.path.join(STAGING, 'deep_*.csv'))):
    for r in csv.DictReader(open(path)):
        code, f, v = r['restaurant_code'], (r['feature'] or '').strip(), (r['value'] or '').strip()
        if not f or code not in inputs:
            continue
        kind = DEEP_KINDS.get(f)
        ok = (kind == 'number' and re.fullmatch(r'[1-9][0-9]{0,3}', v)) or (isinstance(kind, set) and v in kind)
        if not ok:
            review.append(('features', name_of[code], f'{f} = {v!r} is not a value the database takes; not written'))
            continue
        if r.get('evidence_kind') not in ('text', 'both') or not r['evidence'].strip() \
                or not r['source_url'].startswith('https://'):
            review.append(('features', name_of[code], f'{f}: no text evidence or no https source; not written'))
            continue
        quoted = QUOTED_ELSEWHERE.search(r['notes'] or '')
        if quoted and f == 'has_rooms' and re.fullmatch(r'(?i)whole hotel|hotel-wide|the hotel|resort', quoted.group(0)):
            quoted = None  # rooms in the restaurant's own hotel are what has_rooms means
        if DOUBT.search(r['notes'] or '') or quoted:
            review.append(('features', name_of[code], f'{f} = {v} doubted in the note: {(r["notes"] or "")[:160]}'))
            continue
        cells = deep.setdefault(code, {})
        if f in cells and cells[f][0] != v:
            review.append(('features', name_of[code], f'{f}: {cells[f][0]} and {v} both found; neither written'))
            cells[f] = (None, None)
            continue
        cells.setdefault(f, (v, r['source_url']))
for code, cells in deep.items():
    target = merged.setdefault(code, {})
    for f, (v, u) in cells.items():
        if v is not None:
            target[f] = (v, u)

# Cells a research report flagged as wrongly mapped (held, not written).
HOLD_CELLS = {("L'Escarbille", 'wine_list_size'): '"plus de 500 références" was mapped to medium; over 500 is large'}
for (nm, f), why in HOLD_CELLS.items():
    for code, cells in merged.items():
        if name_of.get(code) == nm and f in cells:
            del cells[f]
            review.append(('features', nm, f'{f} held: {why}'))

feat_rows = []
for code, cells in sorted(merged.items()):
    if int(state[code]['n_features']) > 0:
        review.append(('features', name_of[code], 'already has features in production; not written'))
        continue
    for f, (v, urls) in sorted(cells.items()):
        if f not in DEEP_KINDS and not valid(f, v):
            review.append(('features', name_of[code], f'{f} = {v!r} is not a valid value; not written'))
            continue
        feat_rows.append((code, country[code], f, v, urls or None))

name = 'prepared_venue_features_france_20261204.sql'
out = header('Venue features for French restaurants (2026-12-04)', [
    f'From staging/features_*.csv and deep_*.csv: {len(merged)} restaurants read on their own sites,',
    'menus and PDFs. Only confirmed rows; blank cells are unknown and are not written.',
    'A rerun batch (b) wins cell by cell over its first read. source = site,',
    'set_by = claude-research. Disagreements and anything held back: REVIEW.md.',
], name)
out += ['create temp table _f (restaurant_code text, country_code text, feature text, value text, source_url text) on commit drop;', '',
        'insert into _f values']
out += values_block([f'  ({q(c)}, {q(cc)}, {q(f)}, {q(v)}, {q(u)})' for c, cc, f, v, u in feat_rows])
out += [''] + resolve_guard('_f', len(feat_rows)) + [
    '  if exists (select 1 from _f t join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code',
    "              join public.venue_features vf on vf.venue_type = 'restaurant' and vf.venue_id = r.id and vf.feature = t.feature)",
    "  then raise exception 'one of these features is already set: this file has run before, or a venue set its own'; end if;",
    'end $$;', '',
    'insert into public.venue_features (venue_type, venue_id, feature, value, source, source_url, checked_on, set_by)',
    f"select 'restaurant', r.id, t.feature, t.value, 'site', t.source_url, date '{DATE}', 'claude-research'",
    '  from _f t join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code;',
    '', 'commit;', '']
open(os.path.join(HERE, name), 'w').write('\n'.join(out))
n_feat_venues = len({r[0] for r in feat_rows})

# ── 2. opening hours ─────────────────────────────────────────────────

TIME = re.compile(r'([01][0-9]|2[0-3]):[0-5][0-9]')
WINDOW = re.compile(r'arrival|window|aankomst|kitchen|keuken|küche|last order|letzte bestell|conflict|contradict|disagree|differ|read it as|read as|interpret|scrambled|line up|garbled|layout|probably|seating|not closing|not a closing|service window|service hours|horaires de service|créneau|doors close|portes|service times|residents|résidents|members only|excludes|exclut', re.I)
SEASONAL = re.compile(r'winter|summer|sommer|season|saison|hiver|été|ete |april to|from november|ab november|until march|bis märz|hors saison|haute saison', re.I)
hours = []
held_hours = 0
for code, rows in sorted(per_restaurant('hours').items()):
    if is_true(state[code]['has_hours']) or is_true(state[code]['has_arrivals']):
        continue
    rows = [r for r in rows if r['certainty'] == 'confirmed']
    if not rows:
        continue
    for r in rows:  # "24:00" / "24.00 Uhr" is midnight; the table stores it as 00:00
        if r['closes_at'].strip() in ('24:00', '24.00'):
            r['closes_at'] = '00:00'
    if any(SEASONAL.search(r['notes'] or '') for r in rows):
        review.append(('hours', name_of[code], 'the hours change with the season; only one season was given: ' +
                       next(r['notes'] for r in rows if SEASONAL.search(r['notes'] or ''))[:160]))
        held_hours += 1
        continue
    timed = [r for r in rows if r['opens_at'] and r['closes_at']]
    problems = []
    if len(timed) < len(rows):
        problems.append('some slots have no clock times on the site')
    flagged = [r for r in timed if WINDOW.search(r['notes'])]
    if flagged:
        problems.append('the note says these times may be an arrival window, kitchen hours or in conflict')
    keys = set()
    for r in timed:
        if not (TIME.fullmatch(r['opens_at']) and TIME.fullmatch(r['closes_at'])) \
                or r['opens_at'] == r['closes_at'] or not re.fullmatch(r'[1-7]', r['weekday'] or '') \
                or r['slot'] not in ('1', '2') or (r['weekday'], r['slot']) in keys:
            problems.append(f"bad row {r['weekday']}/{r['slot']} {r['opens_at']}-{r['closes_at']}")
        keys.add((r['weekday'], r['slot']))
    if problems:
        held_hours += 1
        note = next((r['notes'] for r in rows if r['notes']), '')
        review.append(('hours', name_of[code], '; '.join(problems) + (f'. Site: {note[:160]}' if note else '')))
        continue
    hours += [(code, r) for r in timed]

name = 'prepared_opening_hours_france_20261204.sql'
venues = sorted({name_of[c] for c, _ in hours})
out = header('Opening hours for French restaurants (2026-12-04)', [
    "From staging/hours_*.csv, as each venue's own site prints them; ISO weekdays",
    '(1 = Monday), slot 1 and 2. Only restaurants without hours in production, and',
    'only where every row has clock times: a site that prints start times, arrival',
    'windows or days alone gets none (a closing time is never made up). A closing',
    'time of 00:00 or 01:00 is after midnight.',
    f'{len(venues)} restaurants: ' + ', '.join(venues) + '.',
], name)
out += ['create temp table _h (restaurant_code text, country_code text, weekday smallint, slot smallint, opens_at time, closes_at time) on commit drop;', '',
        'insert into _h values']
out += values_block([f"  ({q(c)}, {q(country[c])}, {r['weekday']}, {r['slot']}, {q(r['opens_at'])}, {q(r['closes_at'])})"
                     for c, r in hours])
out += [''] + resolve_guard('_h', len(hours)) + [
    '  if exists (select 1 from _h t join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code',
    '              join public.restaurant_opening_hours h on h.restaurant_id = r.id)',
    "  then raise exception 'one of these restaurants already has opening hours: this file has run before, or a venue set its own'; end if;",
    'end $$;', '',
    'insert into public.restaurant_opening_hours (restaurant_id, weekday, slot, opens_at, closes_at)',
    'select r.id, t.weekday, t.slot, t.opens_at, t.closes_at',
    '  from _h t join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code;',
    '', 'commit;', '']
open(os.path.join(HERE, name), 'w').write('\n'.join(out))
n_hours, n_hours_venues = len(hours), len({c for c, _ in hours})

# ── 3. menu prices ───────────────────────────────────────────────────

KIND_UNSURE = re.compile(r'not limit|does not limit|doesn.t limit|not say (whether|which)|lunch or dinner|not stated|service (is )?not stated|not tied to (lunch|dinner|either)', re.I)
PRICE_DOUBT = re.compile(r'counted|package|saint.sylvestre|réveillon|reveillon|nouvel an|new year|christmas|noël|noel|festive|one-off|not tied|unverified|infer|read as|did not render|garbled|scrambled|matched by|by order|order only|ascending|range|either|conflict|differ|two prices|pre-?opening|stale|example|beispiel|check', re.I)
prices = []
for code, rows in sorted(per_restaurant('prices').items()):
    if is_true(state[code]['has_prices']):
        continue
    cc = country[code]
    for r in rows:
        if not r['amount']:
            continue
        if r['kind'] == 'pairing' and re.search(r'(?i)total price|menu plus|includes the menu|menu and wine|menu with (its )?(wine|pairing)|menu_with_pairing_total|menu \+ ', (r['notes'] or '') + ' ' + (r.get('price_basis') or '')):
            r['kind'], r['includes_drinks'] = 'other', 'yes'  # a menu sold with its wines, not the pairing alone
        if KIND_UNSURE.search(r['notes'] or '') and r['kind'] in ('dinner_menu', 'lunch_menu'):
            r['kind'] = 'other'  # the amount is the venue's; only lunch or dinner is unstated
        if (r.get('price_basis') or '').strip().lower() in ('from', 'to', 'range', 'ab', 'per_glass', 'per glass') \
                or PRICE_DOUBT.search(r['notes'] or ''):
            review.append(('prices', name_of[code], f"{r['menu_name'] or r['kind']} {r['amount']} held, the note says it is inferred or a range: {r['notes'][:160]}"))
            continue
        if r['certainty'] != 'confirmed':
            review.append(('prices', name_of[code], f"{r['menu_name'] or r['kind']} {r['amount']} unclear: {r['notes'][:160]}"))
            continue
        cur = {'€': 'EUR', 'EUR': 'EUR', 'euro': 'EUR'}.get(r['currency_on_page'].strip())
        if r['currency_on_page'].strip() in ('none', ''):
            if not BARE_AMOUNT_IS_EURO:
                review.append(('prices', name_of[code], f"{r['menu_name'] or r['kind']} {r['amount']}: no currency sign on the page; held until bare amounts on French menus are decided to be euros"))
                continue
            cur = 'EUR'  # once the product owner decides a bare amount on a French menu is euros
        try:
            amount = float(r['amount'])
        except ValueError:
            amount = 0
        courses = r['courses'].strip()
        menu = r['menu_name'].strip()
        if cur is None or amount <= 0 or r['kind'] not in ('dinner_menu', 'lunch_menu', 'pairing', 'other') \
                or (courses and not (courses.isdigit() and 1 <= int(courses) <= 30)) or len(menu) > 120:
            review.append(('prices', name_of[code], f"not valid as written: {r['kind']} {menu!r} {r['amount']} {r['currency_on_page']} {courses}"))
            continue
        site = re.sub(r'^https?://(www\.)?', '', inputs[code]['website_url']).split('/')[0].lower()
        src = re.sub(r'^https?://(www\.)?', '', r['source_url']).split('/')[0].lower()
        if site and src and site != src and not src.endswith('.' + site) and 'website-files' not in src \
                and 'cdn' not in src and 'wixstatic' not in src and 'squarespace' not in src:
            review.append(('prices', name_of[code], f"{menu or r['kind']} {r['amount']} from {src}, not the venue's own site ({site})"))
            continue
        yn = {'yes': 'true', 'no': 'false'}
        prices.append((code, cc, r['kind'], menu, r['amount'], cur, yn.get(r['per_person'], 'NULL'),
                       yn.get(r['includes_drinks'], 'NULL'), courses or 'NULL', r['source_url']))

# One menu with two different amounts and no word on why: neither is written.
_seen = {}
for p_ in prices:
    _seen.setdefault((p_[0], p_[2], p_[3].strip().lower()), set()).add(p_[4])
_twice = {k for k, v in _seen.items() if len(v) > 1 and k[2]}
for k in sorted(_twice):
    review.append(('prices', name_of[k[0]], f"{k[2]!r} has more than one amount ({', '.join(sorted(_seen[k]))}) and no word on why; none written"))
prices = [p_ for p_ in prices if (p_[0], p_[2], p_[3].strip().lower()) not in _twice]

name = 'prepared_menu_prices_france_20261204.sql'
venues = sorted({name_of[p[0]] for p in prices})
out = header('Menu prices for French restaurants (2026-12-04)', [
    "From staging/prices_*.csv: set menus and pairings from each venue's own site",
    'and menus. Only confirmed rows, and only restaurants without prices in',
    'production. A bare amount counts as euros only once the product owner has decided',
    'so for France (BARE_AMOUNT_IS_EURO). per_person stays NULL',
    'where the venue is silent (read as per person by the view, decision 4).',
    f'{len(venues)} restaurants: ' + ', '.join(venues) + '.',
], name)
out += ['create temp table _p (restaurant_code text, country_code text, kind text, menu_name text, amount numeric, currency text,',
        '  per_person boolean, includes_drinks boolean, courses smallint, source_url text) on commit drop;', '',
        'insert into _p values']
out += values_block([f'  ({q(c)}, {q(cc)}, {q(k)}, {q(m)}, {a}, {q(cu)}, {pp}, {inc}, {co}, {q(u)})'
                     for c, cc, k, m, a, cu, pp, inc, co, u in prices])
out += [''] + resolve_guard('_p', len(prices)) + [
    '  if exists (select 1 from _p t join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code',
    '              join public.restaurant_prices rp on rp.restaurant_id = r.id)',
    "  then raise exception 'one of these restaurants already has prices: this file has run before, or a venue set its own'; end if;",
    'end $$;', '',
    'insert into public.restaurant_prices',
    '  (restaurant_id, kind, menu_name, amount, currency, per_person, includes_drinks,',
    '   courses, source_url, checked_on, certainty, set_by, set_at)',
    'select r.id, t.kind, t.menu_name, t.amount, t.currency, t.per_person, t.includes_drinks,',
    f"       t.courses, t.source_url, date '{DATE}', 'confirmed', null, now()",
    '  from _p t join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code;',
    '', 'commit;', '']
open(os.path.join(HERE, name), 'w').write('\n'.join(out))
n_prices, n_price_venues = len(prices), len({p[0] for p in prices})

# ── 4. booking links ─────────────────────────────────────────────────

book = []
for code, rows in sorted(per_restaurant('booking').items()):
    if is_true(state[code]['has_booking']):
        continue
    ok = [r for r in rows if r['booking_url'] and r['certainty'] == 'confirmed']
    if not ok:
        if any(r['certainty'] != 'confirmed' for r in rows):
            review.append(('booking', name_of[code], 'unclear: ' + next(r['notes'] for r in rows)[:160]))
        continue
    url = ok[-1]['booking_url'].strip()
    if not re.match(r'^https?://', url):
        review.append(('booking', name_of[code], f'not a web address: {url}'))
        continue
    book.append((code, url))

name = 'prepared_booking_links_france_20261204.sql'
out = header('Booking links for French restaurants (2026-12-04)', [
    "From staging/booking_*.csv: the reservation link each venue's own site gives",
    '(its booking button), never a platform page found by searching a name. Where a',
    "site only embeds a widget, the link is the venue's own page with that widget.",
    'Phone-only restaurants get no link. Mantelier does not book for members; this',
    'is only where the Book button leads.',
], name)
out += ['create temp table _b (restaurant_code text, country_code text, booking_url text) on commit drop;', '',
        'insert into _b values']
out += values_block([f'  ({q(c)}, {q(country[c])}, {q(u)})' for c, u in book])
out += [''] + resolve_guard('_b', len(book)) + [
    "  if exists (select 1 from _b t where t.booking_url !~ '^https?://') then raise exception 'a link is not a web address'; end if;",
    '  if exists (select 1 from _b t join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code',
    '              where r.booking_url is not null)',
    "  then raise exception 'one of these restaurants already has a booking link: this file has run before'; end if;",
    'end $$;', '',
    'update public.restaurants r set booking_url = t.booking_url, updated_at = now()',
    '  from _b t where r.restaurant_code = t.restaurant_code and r.country_code = t.country_code;',
    '', 'commit;', '']
open(os.path.join(HERE, name), 'w').write('\n'.join(out))

# ── 5. opening dates ─────────────────────────────────────────────────

NOT_AN_OPENING = re.compile(r'family|inn\b|auberge|original|flag|arrived|arrivée|took over|taken over|repris|reprise|became|devenu|take-?over|overname|overgenomen|owners?\b|reopen|renovat|founded|business|'
                            r'hotel|building|moved|relocat|verhuis|philosoph|since the|chef since', re.I)
opened = []
for code, rows in sorted(per_restaurant('opened').items()):
    if is_true(state[code]['has_opened']):
        continue
    for r in rows:
        if not r['opened_on']:
            continue
        if r['certainty'] != 'confirmed':
            review.append(('opened', name_of[code], f"{r['opened_on']} unclear: {r['notes'][:160]}"))
            continue
        if NOT_AN_OPENING.search(r['notes'] + ' ' + r['quote']):
            review.append(('opened', name_of[code], f"{r['opened_on']} held back, may not be this restaurant's opening: "
                           f"\"{r['quote'][:120]}\" {r['notes'][:120]}"))
            continue
        if r['precision'] not in ('day', 'month', 'year') or not re.fullmatch(r'\d{4}-\d{2}-\d{2}', r['opened_on']):
            review.append(('opened', name_of[code], f"not valid as written: {r['opened_on']} {r['precision']}"))
            continue
        opened.append((code, r))
        break

name = 'prepared_opening_dates_france_20261204.sql'
out = header('Opening dates for French restaurants (2026-12-04)', [
    "From staging/opened_*.csv, each from the venue's own site, with its words:",
] + [f"{name_of[c]}: {r['opened_on']} ({r['precision']}), \"{r['quote']}\", {r['source_url']}" for c, r in opened] + [
    'Held back (a takeover, a reopening, a wider business, or unclear): REVIEW.md.',
], name)
out += ['create temp table _o (restaurant_code text, country_code text, opened_on date, opened_on_precision text, source_url text) on commit drop;', '',
        'insert into _o values']
out += values_block([f"  ({q(c)}, {q(country[c])}, {q(r['opened_on'])}, {q(r['precision'])}, {q(r['source_url'])})"
                     for c, r in opened])
out += [''] + resolve_guard('_o', len(opened)) + [
    '  if exists (select 1 from _o t join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code',
    '              where r.opened_on is not null)',
    "  then raise exception 'one of these restaurants already has an opening date: this file has run before'; end if;",
    'end $$;', '',
    'update public.restaurants r set opened_on = t.opened_on, opened_on_precision = t.opened_on_precision,',
    f"       opened_on_source_url = t.source_url, opened_on_verified_on = date '{DATE}', updated_at = now()",
    '  from _o t where r.restaurant_code = t.restaurant_code and r.country_code = t.country_code;',
    '', 'commit;', '']
open(os.path.join(HERE, name), 'w').write('\n'.join(out))

# ── 6. arrival times ─────────────────────────────────────────────────

hours_codes = {c for c, _ in hours}
PARTIAL = re.compile(r'left out|no row|no time|not stored|without time|geen tijd|only a closing|prints a closing|'
                     r'has an end time|end time|closing time|not given|unknown|full range|closes at|no lunch row|no dinner row|not resolved', re.I)
LAST_ORDER = re.compile(r'last order|letzte bestell|bestellannahme|letzte order|küche|kitchen|kuche|dernière commande|derniere commande|service jusqu|cuisine ouverte|prise de commande', re.I)
arrivals = []
arr_rows = {}
for path in sorted(glob.glob(os.path.join(STAGING, 'arrivals_*.csv'))):
    for r in csv.DictReader(open(path)):
        if r['restaurant_code'] in inputs:
            arr_rows.setdefault(r['restaurant_code'], []).append(r)
for code, rows in sorted(arr_rows.items()):
    if is_true(state[code]['has_hours']) or is_true(state[code]['has_arrivals']) or code in hours_codes:
        continue
    problems = []
    if any(re.search(r'(?i)seatings|second seating|second service|deux services|21h30 seating', r['notes']) for r in rows):
        problems.append('two seatings a night; one start time would misstate it: ' +
                        ' / '.join(sorted({r['notes'] for r in rows if r['notes']}))[:200])
    elif any(LAST_ORDER.search(r['notes'] + ' ' + r['quote']) for r in rows):
        problems.append('a last-order or kitchen time, not an arrival time: ' +
                        ' / '.join(sorted({r['quote'] for r in rows if r['quote']}))[:200])
    elif any(r['certainty'] != 'confirmed' or not r['weekday'] for r in rows):
        problems.append('unclear: ' + ' / '.join(sorted({r['notes'] for r in rows if r['notes']}))[:200])
    elif any(PARTIAL.search(r['notes']) for r in rows):
        # A service the site gives no time for would read as closed.
        problems.append('part of the week has no time on the site: ' +
                        ' / '.join(sorted({r['notes'] for r in rows if PARTIAL.search(r['notes'])}))[:200])
    keys = set()
    for r in rows:
        if problems:
            break
        first, last = r['first_time'].strip(), r['last_time'].strip()
        if r['wording'] not in ('arrival', 'start') or not TIME.fullmatch(first) \
                or (last and not TIME.fullmatch(last)) or (r['wording'] == 'start' and last) \
                or not re.fullmatch(r'[1-7]', r['weekday'] or '') or r['slot'] not in ('1', '2') \
                or (r['weekday'], r['slot']) in keys or not re.match(r'^https?://', r['source_url']):
            problems.append(f"bad row {r['weekday']}/{r['slot']} {r['wording']} {first}-{last}")
        keys.add((r['weekday'], r['slot']))
    if problems:
        review.append(('arrivals', name_of[code], '; '.join(problems)))
        continue
    arrivals += [(code, r) for r in rows]

name = 'prepared_arrival_times_france_20261204.sql'
venues = sorted({name_of[c] for c, _ in arrivals})
out = header('Arrival times for French restaurants (2026-12-04)', [
    "From staging/arrivals_*.csv: when each venue receives its guests, in its own",
    "words (the quote is kept). wording 'arrival': the site calls it arrival, entry or",
    "welcome; 'start': it gives only a start (\"diner vanaf 18:00\"). Never a closing",
    'time. Only restaurants without opening hours in production or in the hours file,',
    'and only where every row is confirmed. Needs migration 20261102410000.',
    f'{len(venues)} restaurants: ' + ', '.join(venues) + '.',
], name)
out += ['create temp table _a (restaurant_code text, country_code text, weekday smallint, slot smallint, wording text,',
        '  first_time time, last_time time, quote text, source_url text) on commit drop;', '',
        'insert into _a values']
out += values_block([f"  ({q(c)}, {q(country[c])}, {r['weekday']}, {r['slot']}, {q(r['wording'])}, {q(r['first_time'])}, "
                     f"{q(r['last_time'])}, {q(r['quote'][:300])}, {q(r['source_url'])})" for c, r in arrivals])
out += [''] + resolve_guard('_a', len(arrivals)) + [
    '  if exists (select 1 from _a t join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code',
    '              join public.restaurant_arrival_times x on x.restaurant_id = r.id)',
    "  then raise exception 'one of these restaurants already has arrival times: this file has run before'; end if;",
    '  if exists (select 1 from _a t join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code',
    '              join public.restaurant_opening_hours h on h.restaurant_id = r.id)',
    "  then raise exception 'one of these restaurants has opening hours now: its own hours win'; end if;",
    'end $$;', '',
    'insert into public.restaurant_arrival_times',
    '  (restaurant_id, weekday, slot, wording, first_time, last_time, quote, source_url, checked_on)',
    "select r.id, t.weekday, t.slot, t.wording, t.first_time, t.last_time, t.quote, t.source_url, date '" + DATE + "'",
    '  from _a t join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code;',
    '', 'commit;', '']
if arrivals:
    open(os.path.join(HERE, name), 'w').write('\n'.join(out))

# ── 7. bios (starting values) ────────────────────────────────────────

AWARD = re.compile(r'michelin|\bstars?\b|starred|gault|\bbib\b|50 best|award|\bpoints\b', re.I)
bios = []
bio_rows = []
for path in sorted(glob.glob(os.path.join(STAGING, 'bios_fr_*.csv'))):
    bio_rows += list(csv.DictReader(open(path)))
for r in bio_rows:
    code, text = r['restaurant_code'], r['about_text'].strip()
    if code not in inputs:
        continue
    if text and re.search(r'review|flag|non-menu|not the menu|reopening|without dishes|instagram|caption|press quote', r['notes'] or '', re.I):
        review.append(('bios', name_of[code], 'held, the note asks for a look: ' + r['notes'][:200]))
        continue
    if r['certainty'] != 'confirmed' or not text:
        review.append(('bios', name_of[code], 'no bio: ' + r['notes'][:200]))
        continue
    if AWARD.search(text) or re.search(r' [-–—] ', text) or not (1 <= len(text) <= 900) \
            or not re.match(r'^https?://', r['source_url']):
        review.append(('bios', name_of[code], 'fails the bio checks; not written'))
        continue
    bios.append((code, text, r['source_url']))

name = 'prepared_bios_france_20261204.sql'
out = header('Bios for French restaurants without one (2026-12-04)', [
    "From staging/bios_fr_*.csv: 2 to 4 sentences in English, from each venue's",
    'own site, as starting values the venue may replace (venue_about_starting_values;',
    'CLAUDE.md, venue-supplied content). No award words, no sentence-break dashes.',
    'Only restaurants with no about text at all.',
    'Restaurants: ' + ', '.join(name_of[c] for c, _, _ in bios) + '.',
], name)
out += ['create temp table _s (restaurant_code text, country_code text, about_text text, source_url text) on commit drop;', '',
        'insert into _s values']
out += values_block([f'  ({q(c)}, {q(country[c])}, {q(t)}, {q(u)})' for c, t, u in bios])
out += [''] + resolve_guard('_s', len(bios)) + [
    '  if exists (select 1 from _s t join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code',
    "              join public.venue_about_current a on a.venue_type = 'restaurant' and a.venue_id = r.id)",
    "  then raise exception 'one of these restaurants already has an about text: this file has run before, or the venue wrote its own'; end if;",
    "  if exists (select 1 from _s where about_text ~* '(michelin|\\mstars?\\M|starred|gault|50 best|award)' or about_text ~ ' [-–—] ')",
    "  then raise exception 'a bio holds an award word or a dash'; end if;",
    'end $$;', '',
    'insert into public.venue_about_starting_values (venue_type, venue_id, about_text, source_url, read_on)',
    f"select 'restaurant', r.id, t.about_text, t.source_url, date '{DATE}'",
    '  from _s t join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code;',
    '', 'commit;', '']
open(os.path.join(HERE, name), 'w').write('\n'.join(out))

# ── REVIEW.md ────────────────────────────────────────────────────────

missing = sorted(c for c in inputs if c not in merged)
lines = ['# French imports: held back and for review (2026-12-04)', '',
         'Written by build_imports_france_20261204.py. Nothing listed here is in the',
         'prepared SQL files; each item waits for a decision or a second read.', '']
if missing:
    lines += ['## Not researched or no confirmed row', '',
              ', '.join(f'{name_of[c]} ({c})' for c in missing), '']
for section in ('features', 'hours', 'arrivals', 'prices', 'booking', 'opened', 'bios'):
    items = [(n, w) for s, n, w in review if s == section]
    if not items:
        continue
    lines += [f'## {section.capitalize()} ({len(items)})', '']
    lines += [f'- **{n}**: {w}' for n, w in items] + ['']
open(os.path.join(HERE, 'REVIEW.md'), 'w').write('\n'.join(lines))

print(f'features {len(feat_rows)} rows for {n_feat_venues} restaurants; '
      f'hours {n_hours} rows for {n_hours_venues} (held {held_hours}); '
      f'prices {n_prices} rows for {n_price_venues}; booking links {len(book)}; '
      f'opening dates {len(opened)}; arrival rows {len(arrivals)} for {len({c for c, _ in arrivals})}; bios {len(bios)}; review items {len(review)}; not researched {len(missing)}')
