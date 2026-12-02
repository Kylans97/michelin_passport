"""Builds prepared_nl_restaurant_prices.sql from the Dutch menu prices.

Input:  nl_menu_prices_20261202.csv (collected 2026-12-02 from each venue's
        own site or own booking page; see PRICES_BRIEF.md on the
        opening-hours branch) and, when present, pp_recheck_20261202.csv
        (a second read of the same pages for the per-person wording only).
Output: prepared_nl_restaurant_prices.sql and nl_prices_import.csv (every
        row as it will be stored, with why it was classified that way).

Run:  python3 -I build_nl_prices_import.py   (from this directory)

Note: the output SQL now carries an APPLIED header added by hand after
2026-12-02; rerunning the builder would drop it.

Never guesses, never converts. Classification reads only the venue's own
words as collected (menu name and price basis):
  * kind: pairing (wine, drinks, "arrangement"), lunch_menu (the menu or
    its basis says lunch and not dinner), dinner_menu (a menu, courses or
    dishes, not only for lunch), other (supplements, cheese, children).
  * per_person: true only where the venue says so (the basis, or the
    recheck's quoted page wording); otherwise null, never false-by-default.
  * includes_drinks: true where the basis says incl. wine/drinks, false
    where it says excl., otherwise null.
  * courses: the number the name or basis gives for courses or dishes.
Rows without an amount, or without a currency on the venue's page, are
left out and listed in the summary.
"""
import csv
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, 'nl_menu_prices_20261202.csv')
RECHECK = os.path.join(HERE, 'pp_recheck_20261202.csv')

PAIRING = re.compile(r'pairing|arrangement|wijn|wine|alcoholvrij|non[- ]?alcoholic|drinks|dranken|drank\b|cocktail|sake|thee|tea\b', re.I)
OTHER = re.compile(r'supplement|toeslag|kaas|cheese|kind|kids|children|amuse|extra|caviar supplement', re.I)
LUNCH = re.compile(r'lunch', re.I)
DINNER = re.compile(r'dinner|diner|avond|evening', re.I)
MENU = re.compile(r'menu|gangen|gang\b|courses?|gerechten|dishes|tasting|proeverij|omakase|chef', re.I)
PER_PERSON = re.compile(r'per person|p\.\s?p\.?|\bpp\b|per persoon|per guest|per gast', re.I)
INCL = re.compile(
    r'all[- ]?in(clusive)?|compleet|bijpassende wijnen|matching (wines|drinks)'
    r'|incl\.?(usief)?\s+(\w+\s+){0,3}(wine|wijn|wijnen|drinks|dranken|champagne|aperitif|aperitief|sparkling|pairing)',
    re.I)
# Drinks-inclusive menus the recheck of 2026-12-02 found and whose own
# wording the collection did not carry (code, amount).
INCL_FROM_RECHECK = {('rest_0153', 239.0)}
EXCL = re.compile(r'excl\.?(usief)?\s+(wine|wijn|drinks|dranken)', re.I)
COURSES = re.compile(r'(\d{1,2})\s*-?\s*(?:gangen|gangs|courses?|gerechten|dishes|course)', re.I)


def classify(name, basis):
    text = f'{name} {basis}'
    if PAIRING.search(name) or (PAIRING.search(basis) and re.search(r'pairing|arrangement', basis, re.I) and not MENU.search(name)):
        return 'pairing'
    if OTHER.search(name) and not MENU.search(name):
        return 'other'
    if LUNCH.search(name) or (LUNCH.search(basis) and not DINNER.search(basis)):
        return 'lunch_menu'
    if MENU.search(text) or DINNER.search(text):
        return 'dinner_menu'
    return 'other'


def main():
    recheck = {}
    if os.path.exists(RECHECK):
        for r in csv.DictReader(open(RECHECK, encoding='utf-8')):
            recheck[r['restaurant_code']] = r

    out, skipped = [], []
    for r in csv.DictReader(open(SRC, encoding='utf-8')):
        code, name, basis = r['restaurant_code'], r['menu_name'].strip(), r['price_basis'].strip()
        if not r['price_amount'].strip():
            continue
        try:
            amount = float(r['price_amount'].replace(',', '.'))
        except ValueError:
            skipped.append((code, name, 'amount not a single number'))
            continue
        if not r['currency'].strip():
            skipped.append((code, name, 'no currency on the page'))
            continue
        kind = classify(name, basis)
        per_person, pp_why = None, ''
        if PER_PERSON.search(basis) and 'not stated' not in basis.lower():
            per_person, pp_why = True, 'basis states per person'
        elif code in recheck and recheck[code]['per_person'] == 'true':
            per_person, pp_why = True, 'recheck: ' + recheck[code]['evidence']
        includes = True if INCL.search(f'{name} {basis}') else (False if EXCL.search(basis) else None)
        if (code, amount) in INCL_FROM_RECHECK:
            includes = True
        if code in recheck and recheck[code].get('includes_drinks') == 'true' and kind != 'pairing':
            includes = True
        m = COURSES.search(f'{name} {basis}')
        courses = int(m.group(1)) if m and 1 <= int(m.group(1)) <= 30 else None
        out.append(dict(
            restaurant_code=code, kind=kind, menu_name=name[:120] or None, amount=amount,
            currency=r['currency'].strip().upper(), per_person=per_person,
            includes_drinks=includes, courses=courses, source_url=r['source_url'],
            checked_on=r['checked_on'], certainty=r['certainty'] or 'unclear',
            per_person_basis=pp_why, price_basis=basis))

    with open(os.path.join(HERE, 'nl_prices_import.csv'), 'w', newline='', encoding='utf-8') as f:
        w = csv.DictWriter(f, fieldnames=list(out[0].keys()))
        w.writeheader()
        w.writerows(out)

    def lit(v):
        if v is None:
            return 'NULL'
        if isinstance(v, bool):
            return 'true' if v else 'false'
        if isinstance(v, (int, float)):
            return repr(v)
        return "'" + str(v).replace("'", "''") + "'"

    values = ',\n'.join(
        '  (' + ', '.join(lit(o[k]) for k in (
            'restaurant_code', 'kind', 'menu_name', 'amount', 'currency', 'per_person',
            'includes_drinks', 'courses', 'source_url', 'checked_on', 'certainty')) + ')'
        for o in out)
    codes = sorted({o['restaurant_code'] for o in out})
    sql = f"""-- Dutch menu prices, collected 2026-12-02 from each venue's own site or
-- own booking page (nl_menu_prices_20261202.csv), classified by
-- build_nl_prices_import.py from the venue's own words (nl_prices_import.csv
-- shows every row and why). {len(out)} prices for {len(codes)} restaurants.
-- Rows without a currency on the venue's page or without a single amount
-- are left out (see the builder's summary). Never converted, never guessed:
-- per_person is true only where the venue states it.
--
-- Requires migration 20261102340000. Apply explicitly after review:
--   supabase db query --linked --file prepared_nl_restaurant_prices.sql
-- One transaction; every guard raises, which rolls the whole file back.

begin;

create temp table _p (
  restaurant_code text, kind text, menu_name text, amount numeric, currency text,
  per_person boolean, includes_drinks boolean, courses smallint, source_url text,
  checked_on date, certainty text) on commit drop;

insert into _p values
{values};

do $$
declare n int;
begin
  if to_regclass('public.restaurant_prices') is null then
    raise exception 'migration 20261102340000 is not applied';
  end if;
  if (select count(*) from _p) <> {len(out)} then raise exception 'expected {len(out)} rows'; end if;
  select count(distinct p.restaurant_code) into n from _p p
    left join public.restaurants r on r.restaurant_code = p.restaurant_code and r.country_code = 'NL'
   where r.id is null;
  if n <> 0 then raise exception '% codes do not resolve to a Dutch restaurant', n; end if;
  if exists (select 1 from public.restaurant_prices rp join public.restaurants r on r.id = rp.restaurant_id
              where r.restaurant_code in (select restaurant_code from _p)) then
    raise exception 'prices already present for these restaurants -- this file has run before, or a venue set its own';
  end if;
end $$;

insert into public.restaurant_prices
  (restaurant_id, kind, menu_name, amount, currency, per_person, includes_drinks,
   courses, source_url, checked_on, certainty, set_by, set_at)
select r.id, p.kind, p.menu_name, p.amount, p.currency, p.per_person, p.includes_drinks,
       p.courses, p.source_url, p.checked_on, p.certainty, null, now()
  from _p p join public.restaurants r on r.restaurant_code = p.restaurant_code and r.country_code = 'NL';

do $$
begin
  if (select count(*) from public.restaurant_prices) < {len(out)} then
    raise exception 'post-check failed: fewer rows than staged';
  end if;
end $$;

commit;
"""
    open(os.path.join(HERE, 'prepared_nl_restaurant_prices.sql'), 'w', encoding='utf-8').write(sql)

    kinds = {}
    for o in out:
        kinds[o['kind']] = kinds.get(o['kind'], 0) + 1
    print(f'{len(out)} rows for {len(codes)} restaurants; kinds {kinds}')
    print(f'per person stated: {sum(1 for o in out if o["per_person"])} rows')
    print(f'skipped {len(skipped)} rows:', sorted({s[2] for s in skipped}))


if __name__ == '__main__':
    main()
