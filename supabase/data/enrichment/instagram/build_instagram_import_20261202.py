"""Builds prepared_instagram_starting_values_20261202.sql from
venue_instagram_20261202.csv.

Product owner, 2026-12-02: "Kan je die instagram handle optie bouwen voor
hotels, restaurants en events?". Every handle was read from the venue's own
website: 53 during the Selection additions (the candidates_*.csv files in
editorial_selection/, matched to production by code, Place ID, phone or
website and never by name), 4 Belgian ones with Firecrawl on 2026-12-02.
source_url is the venue's own site from the catalogue row; read_on is the
date of the file the handle came from.

Needs migration 20261102380000_add_instagram_starting_values.sql.

Run:  python3 -I build_instagram_import_20261202.py   (from this directory)
"""
import csv
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(HERE))))
rows = list(csv.DictReader(open(os.path.join(HERE, 'venue_instagram_20261202.csv'), encoding='utf-8')))
sites = {}
for f in os.listdir(os.path.join(ROOT, 'supabase/data/enrichment/editorial_selection')):
    if f.startswith('candidates_') and f.endswith('.csv') and 'evidence' not in f:
        for r in csv.DictReader(open(os.path.join(ROOT, 'supabase/data/enrichment/editorial_selection', f), encoding='utf-8')):
            if r.get('website_url'):
                sites.setdefault((f, (r.get('instagram_handle') or r.get('instagram') or '').strip().lower().strip('/@').split('/')[-1]), r['website_url'])

out = []
for r in rows:
    h = r['instagram_handle']
    assert re.fullmatch(r'[A-Za-z0-9._]{1,30}', h), h
    if r['source_url']:
        url, read_on = r['source_url'], r['checked_on']
    else:
        url = sites.get((r['source'], h.lower()))
        m = re.search(r'(\d{8})', r['source'])
        read_on = f'{m.group(1)[:4]}-{m.group(1)[4:6]}-{m.group(1)[6:]}'
    assert url and url.startswith('http'), (r['restaurant_code'], r['source'])
    out.append((r['restaurant_code'], h, url, read_on))

q = lambda s: "'" + s.replace("'", "''") + "'"
values = ',\n'.join(f'  ({q(c)}, {q(h)}, {q(u)}, {q(d)})' for c, h, u, d in out)
sql = f"""-- Instagram starting values for {len(out)} restaurants (product owner,
-- 2026-12-02). Built by build_instagram_import_20261202.py from
-- venue_instagram_20261202.csv; every handle was read from the venue's own
-- website. Needs migration 20261102380000_add_instagram_starting_values.sql.
--
--   supabase db query --linked --file supabase/data/enrichment/instagram/prepared_instagram_starting_values_20261202.sql
-- One transaction; every guard raises, which rolls the whole file back.

begin;

create temp table _i (code text, handle text, source_url text, read_on date) on commit drop;
insert into _i values
{values};

do $$ begin
  if (select count(*) from _i) <> {len(out)} then raise exception 'expected {len(out)} rows'; end if;
  if (select count(distinct code) from _i) <> {len(out)} then raise exception 'a code appears twice'; end if;
  if exists (select 1 from _i i left join public.restaurants r on r.restaurant_code = i.code where r.id is null)
  then raise exception 'a code does not resolve'; end if;
  if exists (select 1 from _i i join public.restaurants r on r.restaurant_code = i.code
               join public.venue_instagram_starting_values s on s.venue_type = 'restaurant' and s.venue_id = r.id)
  then raise exception 'a restaurant already has a starting value -- this file has run before'; end if;
end $$;

insert into public.venue_instagram_starting_values (venue_type, venue_id, handle, source_url, read_on)
select 'restaurant', r.id, i.handle, i.source_url, i.read_on
  from _i i join public.restaurants r on r.restaurant_code = i.code;

commit;
"""
open(os.path.join(HERE, 'prepared_instagram_starting_values_20261202.sql'), 'w', encoding='utf-8').write(sql)
print(len(out), 'rows')
