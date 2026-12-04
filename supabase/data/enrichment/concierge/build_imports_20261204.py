"""Build the prepared imports for the Selection facts (2026-12-04).

Reads the reviewed staging files and writes five SQL files beside this
script. Nothing here touches the database; each file is applied on its own
after the product owner's yes:

    supabase db query --linked --yes --file supabase/data/enrichment/concierge/<file>.sql

Rules (CONCIERGE_PLAN.md, MOOD_SEARCH_PLAN.md, PRICE_CATEGORIES_PLAN.md):
only rows marked confirmed; blanks stay blank; identity is code + country;
a price without a currency sign counts as euros only in NL and BE
(decision 7); hours only with clock times; booking links only from the
venue's own site.
"""

import csv
import os

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, '..', '..', '..', '..'))
MOODS = os.path.join(REPO, 'supabase/data/enrichment/moods/venue_features_selection_20261204.csv')
STAGING = os.path.join(HERE, 'staging')
DATE = '2026-12-04'

FEATURES = ['room_size', 'candlelit', 'fireplace', 'warm_interior', 'terrace', 'noise',
            'bar_seating', 'chefs_table', 'private_room', 'max_group', 'sommelier',
            'wine_list_size', 'natural_wine_focus', 'cocktail_bar', 'bar_after_dinner',
            'music_nights', 'dj', 'a_la_carte', 'short_menu', 'walk_ins',
            'celebrations_welcome', 'celebration_touch', 'worth_the_journey',
            'fully_vegetarian', 'fully_vegan', 'vegetarian_menu', 'vegan_menu']
EDITORIAL = {'candlelit', 'warm_interior', 'noise', 'worth_the_journey'}

# Held back for the product owner's decision (moods README, "For review").
HELD_BACK = {
    ('Candeal', 'a_la_carte'): 'rests on a menu link to a Google Drive file that was not opened',
    ('Tewatashi Sushi', 'sommelier'): 'a sake sommelier; open whether it counts for Wine first',
}


def q(v):
    if v is None or v == '':
        return 'NULL'
    return "'" + str(v).replace("'", "''") + "'"


def staged(kind):
    rows = []
    for n in (1, 2, 3):
        with open(os.path.join(STAGING, f'{kind}_{n}.csv')) as f:
            rows += list(csv.DictReader(f))
    return rows


selection = {r['restaurant_code']: r for r in csv.DictReader(open(MOODS))}
country = {c: r['country_code'] for c, r in selection.items()}


def header(title, lines, apply_name):
    out = [f'-- {title}', '--']
    out += [f'-- {l}' if l else '--' for l in lines]
    out += ['--', '-- Apply only after review, from the repo root:',
            f'--   supabase db query --linked --yes --file supabase/data/enrichment/concierge/{apply_name}',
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


# ── 1. venue features ────────────────────────────────────────────────

feat_rows, held = [], []
for code, r in selection.items():
    if r['certainty'] != 'confirmed':
        continue
    urls = ' | '.join(u.strip() for u in r['site_source_urls'].split('|') if u.strip())
    for f in FEATURES:
        v = (r.get(f) or '').strip()
        if not v or f in EDITORIAL:
            continue
        if (r['name'], f) in HELD_BACK:
            held.append((r['name'], f, v, HELD_BACK[(r['name'], f)]))
            continue
        feat_rows.append((code, r['country_code'], f, v, urls or None))

name = 'prepared_venue_features_selection_20261204.sql'
out = header('Venue features for the 65 Selection restaurants (2026-12-04)', [
    'From supabase/data/enrichment/moods/venue_features_selection_20261204.csv: the',
    "site columns and the vegetarian and vegan columns, read from each venue's own",
    'site, menus and PDFs (Firecrawl, research agents, merged and checked). Only rows',
    'marked confirmed; blank cells are unknown and are not written. The editorial',
    'columns (candlelit, warm interior, noise, worth the journey) are empty and wait',
    'for a named editor. source = site, set_by = claude-research.',
    '',
    'Held back for a decision: ' + '; '.join(f'{n} {f} ({why})' for n, f, _, why in held) + '.',
    'Also unclear and not written: Cávala (no site) and Sushi Oodo (contact page only).',
], name)
out += ['create temp table _f (restaurant_code text, country_code text, feature text, value text, source_url text) on commit drop;', '',
        'insert into _f values']
out += [f'  ({q(c)}, {q(cc)}, {q(f)}, {q(v)}, {q(u)})' + (',' if i < len(feat_rows) - 1 else ';')
        for i, (c, cc, f, v, u) in enumerate(feat_rows)]
out += [''] + resolve_guard('_f', len(feat_rows)) + [
    '  if exists (select 1 from _f t join public.restaurants r on r.restaurant_code = t.restaurant_code',
    "              join public.venue_features vf on vf.venue_type = 'restaurant' and vf.venue_id = r.id and vf.feature = t.feature)",
    "  then raise exception 'one of these features is already set: this file has run before'; end if;",
    'end $$;', '',
    'insert into public.venue_features (venue_type, venue_id, feature, value, source, source_url, checked_on, set_by)',
    f"select 'restaurant', r.id, t.feature, t.value, 'site', t.source_url, date '{DATE}', 'claude-research'",
    '  from _f t join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code;',
    '', 'commit;', '']
open(os.path.join(HERE, name), 'w').write('\n'.join(out))
n_features = len(feat_rows)

# ── 2. opening hours ─────────────────────────────────────────────────

hours = [r for r in staged('hours') if r['weekday'] and r['certainty'] == 'confirmed']
name = 'prepared_opening_hours_selection_20261204.sql'
venues = sorted({r['name'] for r in hours})
out = header('Opening hours for Selection restaurants (2026-12-04)', [
    "From staging/hours_*.csv, as each venue's own site prints them; ISO weekdays",
    '(1 = Monday), slot 1 and 2. Only confirmed rows with clock times; a venue that',
    'prints only a start time, reservation slots or days without times gets none',
    '(a closing time is never made up). A closing time of 00:00 or 01:00 is after',
    'midnight. Restaurants: ' + ', '.join(venues) + '.',
], name)
out += ['create temp table _h (restaurant_code text, country_code text, weekday smallint, slot smallint, opens_at time, closes_at time) on commit drop;', '',
        'insert into _h values']
out += [f"  ({q(r['restaurant_code'])}, {q(country[r['restaurant_code']])}, {r['weekday']}, {r['slot']}, {q(r['opens_at'])}, {q(r['closes_at'])})"
        + (',' if i < len(hours) - 1 else ';') for i, r in enumerate(hours)]
out += [''] + resolve_guard('_h', len(hours)) + [
    '  if exists (select 1 from _h t join public.restaurants r on r.restaurant_code = t.restaurant_code',
    '              join public.restaurant_opening_hours h on h.restaurant_id = r.id)',
    "  then raise exception 'one of these restaurants already has opening hours: this file has run before, or a venue set its own'; end if;",
    'end $$;', '',
    'insert into public.restaurant_opening_hours (restaurant_id, weekday, slot, opens_at, closes_at)',
    'select r.id, t.weekday, t.slot, t.opens_at, t.closes_at',
    '  from _h t join public.restaurants r on r.restaurant_code = t.restaurant_code and r.country_code = t.country_code;',
    '', 'commit;', '']
open(os.path.join(HERE, name), 'w').write('\n'.join(out))
n_hours, n_hours_venues = len(hours), len(venues)

# ── 3. menu prices ───────────────────────────────────────────────────

prices = []
for r in staged('prices'):
    if not r['amount'] or r['certainty'] != 'confirmed':
        continue
    cc = country[r['restaurant_code']]
    cur = {'€': 'EUR', 'EUR': 'EUR', 'kr': 'NOK', 'NOK': 'NOK'}.get(r['currency_on_page'])
    if r['currency_on_page'] == 'none':
        cur = 'EUR' if cc in ('NL', 'BE') else None
    if cur is None:
        continue
    yn = {'yes': 'true', 'no': 'false'}
    prices.append((r['restaurant_code'], cc, r['kind'], r['menu_name'], r['amount'], cur,
                   yn.get(r['per_person'], 'NULL'), yn.get(r['includes_drinks'], 'NULL'),
                   r['courses'] or 'NULL', r['source_url']))
name = 'prepared_menu_prices_selection_20261204.sql'
venues = sorted({selection[p[0]]['name'] for p in prices})
out = header('Menu prices for Selection restaurants (2026-12-04)', [
    "From staging/prices_*.csv: set menus and pairings from each venue's own site",
    'and menus. Only confirmed rows. A bare amount counts as euros only in NL and BE',
    "(PRICE_CATEGORIES_PLAN.md decision 7). per_person stays NULL where the venue",
    'is silent (read as per person by the view, decision 4). Held back: Cafe',
    'Binnenvisser ("5 courses | 49/56", no currency and no explanation) and Familjen',
    '(Lisbon, no currency sign). Restaurants: ' + ', '.join(venues) + '.',
], name)
out += ['create temp table _p (restaurant_code text, country_code text, kind text, menu_name text, amount numeric, currency text,',
        '  per_person boolean, includes_drinks boolean, courses smallint, source_url text) on commit drop;', '',
        'insert into _p values']
out += [f'  ({q(c)}, {q(cc)}, {q(k)}, {q(m)}, {a}, {q(cu)}, {pp}, {inc}, {co}, {q(u)})'
        + (',' if i < len(prices) - 1 else ';')
        for i, (c, cc, k, m, a, cu, pp, inc, co, u) in enumerate(prices)]
out += [''] + resolve_guard('_p', len(prices)) + [
    '  if exists (select 1 from _p t join public.restaurants r on r.restaurant_code = t.restaurant_code',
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
n_prices, n_price_venues = len(prices), len(venues)

# ── 4. booking links ─────────────────────────────────────────────────

book = [r for r in staged('booking') if r['booking_url'] and r['certainty'] == 'confirmed']
name = 'prepared_booking_links_selection_20261204.sql'
out = header('Booking links for Selection restaurants (2026-12-04)', [
    "From staging/booking_*.csv: the reservation link each venue's own site gives",
    '(its booking button), never a platform page found by searching a name. Where a',
    "site only embeds a widget, the link is the venue's own page with that widget.",
    'Fills restaurants.booking_url, which existed and was empty for every restaurant.',
    'Mantelier does not book for members; this is only where the button leads.',
], name)
out += ['create temp table _b (restaurant_code text, country_code text, booking_url text) on commit drop;', '',
        'insert into _b values']
out += [f"  ({q(r['restaurant_code'])}, {q(country[r['restaurant_code']])}, {q(r['booking_url'])})"
        + (',' if i < len(book) - 1 else ';') for i, r in enumerate(book)]
out += [''] + resolve_guard('_b', len(book)) + [
    "  if exists (select 1 from _b t where t.booking_url !~ '^https?://') then raise exception 'a link is not a web address'; end if;",
    '  if exists (select 1 from _b t join public.restaurants r on r.restaurant_code = t.restaurant_code',
    '              where r.booking_url is not null)',
    "  then raise exception 'one of these restaurants already has a booking link: this file has run before'; end if;",
    'end $$;', '',
    'update public.restaurants r set booking_url = t.booking_url, updated_at = now()',
    '  from _b t where r.restaurant_code = t.restaurant_code and r.country_code = t.country_code;',
    '', 'commit;', '']
open(os.path.join(HERE, name), 'w').write('\n'.join(out))
n_book = len(book)

# ── 5. opening dates ─────────────────────────────────────────────────

opened = [r for r in staged('opened') if r['opened_on'] and r['certainty'] == 'confirmed']
name = 'prepared_opening_dates_selection_20261204.sql'
out = header('Opening dates for Selection restaurants (2026-12-04)', [
    'From staging/opened_*.csv. None of these venues states its own opening date, so',
    'all come from press naming the opening. Held back as unclear: Album (a date',
    'announced before it opened), Karak (a move to new premises) and Tewatashi Sushi',
    '(a pre-opening press release).',
] + [f"{r['name']}: {r['opened_on']} ({r['precision']}), \"{r['quote']}\", {r['source_url']}" for r in opened], name)
out += ['create temp table _o (restaurant_code text, country_code text, opened_on date, opened_on_precision text, source_url text) on commit drop;', '',
        'insert into _o values']
out += [f"  ({q(r['restaurant_code'])}, {q(country[r['restaurant_code']])}, {q(r['opened_on'])}, {q(r['precision'])}, {q(r['source_url'])})"
        + (',' if i < len(opened) - 1 else ';') for i, r in enumerate(opened)]
out += [''] + resolve_guard('_o', len(opened)) + [
    '  if exists (select 1 from _o t join public.restaurants r on r.restaurant_code = t.restaurant_code',
    '              where r.opened_on is not null)',
    "  then raise exception 'one of these restaurants already has an opening date: this file has run before'; end if;",
    'end $$;', '',
    'update public.restaurants r set opened_on = t.opened_on, opened_on_precision = t.opened_on_precision,',
    f"       opened_on_source_url = t.source_url, opened_on_verified_on = date '{DATE}', updated_at = now()",
    '  from _o t where r.restaurant_code = t.restaurant_code and r.country_code = t.country_code;',
    '', 'commit;', '']
open(os.path.join(HERE, name), 'w').write('\n'.join(out))

print(f'features {n_features} rows (held back {len(held)}); hours {n_hours} rows for {n_hours_venues} restaurants; '
      f'prices {n_prices} rows for {n_price_venues}; booking links {n_book}; opening dates {len(opened)}')
