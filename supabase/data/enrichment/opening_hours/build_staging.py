"""Merge research chunks into staging CSVs, validate against the DB rules of
set_restaurant_opening_hours, and emit a prepared (NOT applied) SQL file."""
import csv, re, sys, json, collections
S = sys.argv[1]
OUT = sys.argv[2]
DAYS = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun']
RNG = re.compile(r'^([01]\d|2[0-3]):([0-5]\d)-([01]\d|2[0-3]|24):([0-5]\d)$')

targets = {r['restaurant_code']: r for r in csv.DictReader(open(f'{S}/targets.csv'))}
rows = []
for i in range(1, 9):
    for r in csv.DictReader(open(f'{S}/out/chunk{i}.csv')):
        rows.append(r)

def mins(h, m): return int(h) * 60 + int(m)

def parse_day(v):
    """-> (ranges list or 'closed' or None, error)"""
    v = (v or '').strip()
    if not v: return None, None
    if v.lower() == 'closed': return 'closed', None
    out = []
    for part in v.split('|'):
        m = RNG.match(part.strip())
        if not m: return None, f'bad range {part!r}'
        oh, om, ch, cm = m.groups()
        if ch == '24': ch, cm = '00', cm
        o, c = f'{oh}:{om}', f'{ch}:{cm}'
        if o == c: return None, f'open==close {part}'
        out.append((o, c))
    out.sort()
    if len(out) > 2: return None, 'more than two ranges'
    if len(out) == 2:
        (o1, c1), (o2, c2) = out
        if c1 < o1: return None, 'overnight range not last'
        if o2 < c1: return None, 'ranges overlap'
    return out, None

problems = []
seen = set()
for r in rows:
    code = r['restaurant_code']
    t = targets.get(code)
    if not t: problems.append(f'{code}: not in target list'); continue
    if t['country_code'] != r['country_code']: problems.append(f'{code}: country mismatch')
    seen.add(code)
    r['city'] = t['city']; r['in_selection'] = t['in_selection']
    parsed, errs = {}, []
    for d in DAYS:
        p, e = parse_day(r.get(d))
        if e: errs.append(f'{d}: {e}')
        parsed[d] = p
    hours = None
    if r['finding'] == 'found':
        if errs or any(parsed[d] is None for d in DAYS):
            problems.append(f'{code}: found but invalid/partial ({errs or "blank day"}) -> demoted to unclear')
            r['finding'] = 'unclear'
        elif all(parsed[d] == 'closed' for d in DAYS):
            problems.append(f'{code}: found but closed every day -> unclear'); r['finding'] = 'unclear'
        else:
            hours = [{'weekday': i + 1, 'opens': o, 'closes': c}
                     for i, d in enumerate(DAYS) if parsed[d] != 'closed' for o, c in parsed[d]]
    r['hours_json'] = json.dumps(hours, separators=(',', ':')) if hours else ''
    r['apply'] = 'yes' if hours and r['certainty'] == 'high' and r['source_type'] == 'venue_site' else ('review' if hours else 'no')
DEMOTE = {'rest_0079': 'researcher flagged 21:00 as probably last seating, not closing'}
for r in rows:
    if r['restaurant_code'] in DEMOTE and r['apply'] == 'yes':
        r['apply'] = 'review'; r['notes'] = (r['notes'] + ' | merge: ' + DEMOTE[r['restaurant_code']]).strip(' |')
missing = set(targets) - seen
for m in missing: problems.append(f'{m}: missing from research output')

cols = ['restaurant_code', 'country_code', 'name', 'city', 'in_selection', 'finding', 'apply'] + DAYS + \
       ['source_url', 'source_type', 'certainty', 'google_cross_check', 'closures_noted', 'notes', 'hours_json']
def write(path, sub):
    with open(path, 'w', newline='') as f:
        w = csv.DictWriter(f, fieldnames=cols, extrasaction='ignore'); w.writeheader(); w.writerows(sub)
nl = [r for r in rows if r['country_code'] == 'NL']
sel = [r for r in rows if r['in_selection'] == 'true']
write(f'{OUT}/nl_opening_hours_candidates.csv', nl)
write(f'{OUT}/selection_opening_hours_candidates.csv', sel)

def esc(s): return s.replace("'", "''")
apply_rows = [r for r in rows if r['apply'] == 'yes']
with open(f'{OUT}/prepared_opening_hours.sql', 'w') as f:
    f.write("""-- PREPARED, NOT APPLIED. Apply only after the product owner has approved
-- nl_opening_hours_candidates.csv and selection_opening_hours_candidates.csv.
-- Rows with apply = yes only: finding = found, source = the venue's own site,
-- certainty high. Rows marked 'review' (medium certainty, MICHELIN-only,
-- or closed days inferred) are left out until the product owner approves them. Matched on restaurant_code + country_code.
-- A restaurant that already has any opening-hours row is left alone: a
-- claimed venue's own hours (set through set_restaurant_opening_hours) win.
-- updated_by stays NULL: these are our starting values, not the venue's.
begin;
create temp table _staged (restaurant_code text, country_code text, hours jsonb) on commit drop;
insert into _staged values
""")
    f.write(',\n'.join(f"  ('{r['restaurant_code']}', '{r['country_code']}', '{esc(r['hours_json'])}')" for r in apply_rows))
    f.write(""";

-- Every staged code must resolve to exactly one restaurant.
do $$ begin
  if (select count(*) from _staged s join public.restaurants r
        on r.restaurant_code = s.restaurant_code and r.country_code = s.country_code)
     <> (select count(*) from _staged) then
    raise exception 'A staged code does not match restaurant_code + country_code';
  end if;
end $$;

insert into public.restaurant_opening_hours (restaurant_id, weekday, slot, opens_at, closes_at)
select r.id, h.weekday,
       row_number() over (partition by r.id, h.weekday order by h.opens::time),
       h.opens::time, h.closes::time
  from _staged s
  join public.restaurants r
    on r.restaurant_code = s.restaurant_code and r.country_code = s.country_code
  cross join lateral jsonb_to_recordset(s.hours) as h(weekday smallint, opens text, closes text)
 where not exists (select 1 from public.restaurant_opening_hours x where x.restaurant_id = r.id);

commit;
""")

def counts(sub):
    return dict(collections.Counter(r['finding'] for r in sub)), sum(r['apply'] == 'yes' for r in sub)
print('NL', len(nl), counts(nl))
print('SEL', len(sel), counts(sel))
print('apply rows total', len(apply_rows))
print('\n'.join(problems))
