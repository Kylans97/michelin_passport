"""Builds prepared_nl_restaurant_prices_bare_eur.sql: the Dutch prices the
first import left out because the venue's page printed no currency sign,
now read as euros (product owner, 2026-12-02: "Yes, count as euros";
PRICE_CATEGORIES_PLAN.md decision 7), plus the menus of Jus & Pepper and
Bar Bet, added to the Selection the same day with bare amounts too.

Classification is build_nl_prices_import.py's own (kind, per_person,
includes_drinks, courses), so both imports read the venues' words alike.

Run:  python3 -I build_nl_prices_bare_eur.py   (from this directory)
"""
import csv
import importlib.util
import os

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location('first', os.path.join(HERE, 'build_nl_prices_import.py'))
first = importlib.util.module_from_spec(spec)
spec.loader.exec_module(first)

recheck = {}
if os.path.exists(first.RECHECK):
    for r in csv.DictReader(open(first.RECHECK, encoding='utf-8')):
        recheck[r['restaurant_code']] = r

out = []
for r in csv.DictReader(open(first.SRC, encoding='utf-8')):
    if not r['price_amount'].strip() or r['currency'].strip():
        continue
    code, name, basis = r['restaurant_code'], r['menu_name'].strip(), r['price_basis'].strip()
    try:
        amount = float(r['price_amount'].replace(',', '.'))
    except ValueError:
        continue
    kind = first.classify(name, basis)
    per_person = True if (first.PER_PERSON.search(basis) and 'not stated' not in basis.lower()) else None
    if per_person is None and code in recheck and recheck[code]['per_person'] == 'true':
        per_person = True
    includes = True if first.INCL.search(f'{name} {basis}') else (False if first.EXCL.search(basis) else None)
    if (code, amount) in first.INCL_FROM_RECHECK:
        includes = True
    m = first.COURSES.search(f'{name} {basis}')
    courses = int(m.group(1)) if m and 1 <= int(m.group(1)) <= 30 else None
    out.append(dict(restaurant_code=code, kind=kind, menu_name=name[:120] or None, amount=amount,
                    currency='EUR', per_person=per_person, includes_drinks=includes, courses=courses,
                    source_url=r['source_url'], checked_on=r['checked_on'],
                    certainty=r['certainty'] or 'unclear', price_basis=basis,
                    note='no currency sign on the page; read as euros (decision 7)'))

# The two Utrecht Selection additions of 2026-12-02, from their own menus
# (candidates_20261202_utrecht_leersum.csv in editorial_selection/).
JP = 'https://www.jusenpepper.nl/s/Herfstmenu-2026-NL-Website.pdf'
BB = 'https://bar-bet.nl/menu'
for code, kind, name, amount, courses, src, basis in [
    ('rest_4408', 'lunch_menu', 'Verrassingsmenu 2 gangen', 38, 2, JP, 'lunch only; whole table'),
    ('rest_4408', 'dinner_menu', 'Verrassingsmenu 3 gangen', 55, 3, JP, 'lunch, and dinner Tuesday to Thursday; whole table'),
    ('rest_4408', 'dinner_menu', 'Verrassingsmenu 4 gangen', 65, 4, JP, 'whole table'),
    ('rest_4408', 'dinner_menu', 'Verrassingsmenu 5 gangen', 75, 5, JP, 'whole table'),
    ('rest_4408', 'dinner_menu', 'Verrassingsmenu 6 gangen', 82, 6, JP, 'whole table'),
    ('rest_4409', 'dinner_menu', 'Keuze van de chef 4 gangen', 52, 4, BB, 'per table'),
    ('rest_4409', 'dinner_menu', 'Keuze van de chef 5 gangen', 62, 5, BB, 'per table'),
]:
    out.append(dict(restaurant_code=code, kind=kind, menu_name=name, amount=float(amount), currency='EUR',
                    per_person=None, includes_drinks=None, courses=courses, source_url=src,
                    checked_on='2026-12-02', certainty='confirmed', price_basis=basis,
                    note='no currency sign on the page; read as euros (decision 7)'))

with open(os.path.join(HERE, 'nl_prices_bare_eur_import.csv'), 'w', newline='', encoding='utf-8') as f:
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
sql = f"""-- Dutch prices printed without a currency sign, read as euros (product
-- owner, 2026-12-02: "Yes, count as euros"; PRICE_CATEGORIES_PLAN.md
-- decision 7): {len(out)} prices for {len(codes)} restaurants. The rows the first
-- import (prepared_nl_restaurant_prices.sql) left out for that reason, plus
-- Jus & Pepper's and Bar Bet's menus (rest_4408, rest_4409, QA-609).
-- Built by build_nl_prices_bare_eur.py; every row and its basis in
-- nl_prices_bare_eur_import.csv.
--
-- Apply explicitly after review:
--   supabase db query --linked --file prepared_nl_restaurant_prices_bare_eur.sql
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
  if (select count(*) from _p) <> {len(out)} then raise exception 'expected {len(out)} rows'; end if;
  select count(distinct p.restaurant_code) into n from _p p
    left join public.restaurants r on r.restaurant_code = p.restaurant_code and r.country_code = 'NL'
   where r.id is null;
  if n <> 0 then raise exception '% codes do not resolve to a Dutch restaurant', n; end if;
  -- Never twice: no staged price may already be stored for its restaurant.
  if exists (select 1 from _p p join public.restaurants r on r.restaurant_code = p.restaurant_code
               join public.restaurant_prices rp on rp.restaurant_id = r.id
                and rp.amount = p.amount and coalesce(rp.menu_name, '') = coalesce(p.menu_name, ''))
  then raise exception 'some of these prices are already stored -- this file has run before'; end if;
  -- A restaurant that set its own prices is left as it set them.
  if exists (select 1 from _p p join public.restaurants r on r.restaurant_code = p.restaurant_code
               join public.restaurant_prices rp on rp.restaurant_id = r.id and rp.set_by is not null)
  then raise exception 'a venue has set its own prices since; take it out of this file'; end if;
end $$;

insert into public.restaurant_prices
  (restaurant_id, kind, menu_name, amount, currency, per_person, includes_drinks,
   courses, source_url, checked_on, certainty, set_by, set_at)
select r.id, p.kind, p.menu_name, p.amount, p.currency, p.per_person, p.includes_drinks,
       p.courses, p.source_url, p.checked_on, p.certainty, null, now()
  from _p p join public.restaurants r on r.restaurant_code = p.restaurant_code and r.country_code = 'NL';

commit;
"""
open(os.path.join(HERE, 'prepared_nl_restaurant_prices_bare_eur.sql'), 'w', encoding='utf-8').write(sql)
print(f'{len(out)} rows for {len(codes)} restaurants')
