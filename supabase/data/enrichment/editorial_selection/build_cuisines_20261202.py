"""Builds prepared_cuisines_20261202.sql from cuisines_20261202.csv.

The cuisines of Mantelier Selection restaurants that had none (product owner,
2026-12-02: "er missen nog best wel een aantal keukens bij mantelier
selection restaurants, kan je die toevoegen?"). Source order as for every
Selection restaurant: MICHELIN's own label where the restaurant has a
MICHELIN page; otherwise 'editorial', the restaurant's own words with an
independent source that agrees (20261101720000). Rows marked unclear or
blank are not imported.

Run:  python3 -I build_cuisines_20261202.py   (from this directory)
"""
import csv
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
rows = list(csv.DictReader(open(os.path.join(HERE, 'cuisines_20261202.csv'), encoding='utf-8')))
catalogue = {r['cuisine_name']: int(r['cuisine_id'])
             for r in csv.DictReader(open(os.path.join(HERE, 'cuisine_list_20261202.csv'), encoding='utf-8'))}

# New cuisines this import creates, with their family (product owner,
# 2026-12-02: Sushi Oodo, Sushi Misaki and Tewatashi Sushi are omakase).
NEW = {'Omakase': 'Japanese'}

items, skipped = [], []
for r in rows:
    names = [n for n in (r['cuisine_1'].strip(), r['cuisine_2'].strip()) if n]
    if r['certainty'] != 'confirmed' or not names or r['source'] not in ('michelin', 'editorial'):
        skipped.append((r['restaurant_code'], r['name'], r['certainty'] or 'blank', r['notes'][:120]))
        continue
    for n in names:
        if n not in catalogue and n not in NEW:
            sys.exit(f"{r['name']}: '{n}' is not in the cuisine list")
    for pos, n in enumerate(names, start=1):
        items.append((r['restaurant_code'], n, pos, r['source'], r['source_url'], r['source_label'], n))

q = lambda s: "'" + str(s).replace("'", "''") + "'" if s not in (None, '') else 'NULL'
values = ',\n'.join(f"  ({q(c)}, {q(name)}, {pos}, {q(src)}, {q(url)}, {q(label)})"
                    for c, name, pos, src, url, label, _ in items)
new_sql = '\n'.join(
    f"insert into public.cuisines (name, family_id)\n"
    f"select {q(n)}, f.id from public.cuisine_families f where f.name = {q(fam)}\n"
    f"   and not exists (select 1 from public.cuisines c where c.name = {q(n)});"
    for n, fam in NEW.items())
codes = sorted({i[0] for i in items})
sql = f"""-- Cuisines for {len(codes)} Mantelier Selection restaurants that had none
-- (product owner, 2026-12-02). Built by build_cuisines_20261202.py from
-- cuisines_20261202.csv (each row's source, the restaurant's own phrase and the
-- independent source that agrees). MICHELIN's label where the restaurant has a
-- MICHELIN page; otherwise 'editorial'. Unclear and blank rows are left out.
-- Also sets restaurants.cuisine_id to the first cuisine where it is empty, as
-- every earlier Selection addition did.
--
--   supabase db query --linked --file prepared_cuisines_20261202.sql

begin;

{new_sql}

create temp table _c0 (code text, cuisine_name text, position smallint, source text, source_url text, source_label text) on commit drop;
insert into _c0 values
{values};

create temp table _c on commit drop as
select c0.code, cu.id as cuisine_id, c0.position, c0.source, c0.source_url, c0.source_label, c0.cuisine_name
  from _c0 c0 left join public.cuisines cu on cu.name = c0.cuisine_name;

do $$ begin
  if (select count(distinct c.code) from _c c join public.restaurants r on r.restaurant_code = c.code
        join public.editorial_selections e on e.restaurant_id = r.id and e.removed_on is null) <> {len(codes)} then
    raise exception 'a code is not a current Selection restaurant'; end if;
  if exists (select 1 from _c c join public.restaurants r on r.restaurant_code = c.code
               join public.restaurant_cuisines rc on rc.restaurant_id = r.id) then
    raise exception 'a restaurant already has a cuisine -- this file has run before'; end if;
  if exists (select 1 from _c where cuisine_id is null) then
    raise exception 'a cuisine name does not resolve'; end if;
  if (select count(*) from public.cuisines c join public.cuisine_families f on f.id = c.family_id
       where c.name = 'Omakase' and f.name = 'Japanese') <> 1 then raise exception 'Omakase is not in the Japanese family'; end if;
end $$;

insert into public.restaurant_cuisines (restaurant_id, cuisine_id, position, source, source_url, source_label, verified_on)
select r.id, c.cuisine_id, c.position, c.source, c.source_url, c.source_label, date '2026-12-02'
  from _c c join public.restaurants r on r.restaurant_code = c.code;

update public.restaurants r set cuisine_id = c.cuisine_id
  from _c c where c.code = r.restaurant_code and c.position = 1 and r.cuisine_id is null;

do $$ begin
  if (select count(distinct r.restaurant_code) from public.restaurants r
        join public.restaurant_cuisines_effective x on x.restaurant_id = r.id
       where r.restaurant_code in ({', '.join(q(c) for c in codes)})) <> {len(codes)} then
    raise exception 'post-check failed'; end if;
end $$;

commit;
"""
open(os.path.join(HERE, 'prepared_cuisines_20261202.sql'), 'w', encoding='utf-8').write(sql)
print(f'{len(codes)} restaurants, {len(items)} cuisine rows; left out {len(skipped)}:')
for s in skipped:
    print('  ', *s)
