"""Places each researched NL address in the BAG and builds the review rows."""
import csv, json, math, re, sys, time, urllib.parse, urllib.request

S = sys.argv[1]
BASE = 'https://api.pdok.nl/bzk/locatieserver/search/v3_1/free?'
UA = {'User-Agent': 'venue-address-check/1.0'}


def get(q):
    url = BASE + urllib.parse.urlencode({'q': q, 'fq': 'type:adres', 'rows': 8, 'fl': '*'})
    for a in range(3):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=20) as r:
                return json.load(r)['response']['docs']
        except Exception:
            time.sleep(1 + a)
    return []


def parts(addr):
    """(street, number, letter, postcode) from 'Boompjes 41, 3011 XB Rotterdam'."""
    if not addr:
        return None
    pc = re.search(r'\b(\d{4})\s?([A-Z]{2})\b', addr)
    m = re.match(r'\s*(.+?)[,\s]+(\d+)\s*([A-Za-z])?\b', addr)
    if not m:
        return None
    return (m.group(1).strip(' ,').lower(), m.group(2), (m.group(3) or '').upper(),
            (pc.group(1) + pc.group(2)) if pc else None)


def bag_lookup(addr):
    """The BAG address a source string names: same street, number and
    postcode; the suffix (letter or addition) must match when the source
    gives one, and an address without a suffix wins when it gives none."""
    pc = re.search(r'\b(\d{4})\s?([A-Z]{2})\b', addr or '')
    pc = (pc.group(1) + pc.group(2)) if pc else None
    best = None
    for d in get(addr):
        street = (d.get('straatnaam') or '').lower()
        if not street or street.replace('-', ' ') not in addr.lower().replace('-', ' ').replace('st-', 'sint '):
            continue
        rest = addr.lower().replace('-', ' ').split(street.replace('-', ' '), 1)[1]
        m = re.match(r'[\s,]*(?:nr\.?\s*)?(\d+)\s*([a-z]?)\b', rest)
        if not m or str(d.get('huisnummer')) != m.group(1):
            continue
        if pc and d.get('postcode') != pc:
            continue
        src_suffix = m.group(2).upper()
        doc_suffix = ((d.get('huisletter') or '') + (d.get('huisnummertoevoeging') or '')).upper()
        if src_suffix:
            if doc_suffix == src_suffix:
                return d
            continue
        if not doc_suffix:
            return d
        best = best or d
    return best


def pt(d):
    m = re.match(r'POINT\(([-\d.]+) ([-\d.]+)\)', d.get('centroide_ll', ''))
    return float(m.group(2)), float(m.group(1))


def dist(a, b):
    la1, lo1, la2, lo2 = map(math.radians, (a[0], a[1], b[0], b[1]))
    h = math.sin((la2 - la1) / 2) ** 2 + math.cos(la1) * math.cos(la2) * math.sin((lo2 - lo1) / 2) ** 2
    return 2 * 6371000 * math.asin(math.sqrt(h))


venues = {r['code']: r for r in csv.DictReader(open(f'{S}/benelux_venues.csv'))}
res = json.load(open(f'{S}/research_all.json'))
out = []
for r in res:
    v = venues[r['code']]
    pin = (float(v['lat']), float(v['lon']))
    row = {'code': r['code'], 'kind': v['kind'], 'name': v['name'], 'city': v['city'], 'country': v['cc'],
           'stored_address': v['address'], 'michelin_address': r.get('michelin_address') or '',
           'venue_address': r.get('venue_address') or '', 'agree': r.get('agree'), 'status': r.get('status'),
           'proposed_address': '', 'bag_address': '', 'bag_lat': '', 'bag_lon': '', 'pin_moves_m': '', 'proposal': '', 'notes': r.get('notes') or '',
           'michelin_url_used': r.get('michelin_url_used') or '', 'venue_url_used': r.get('venue_url_used') or ''}
    if v['cc'] != 'NL':
        row['proposal'] = 'keep' if r.get('agree') else 'review'
        out.append(row); continue
    found = {}
    for label, a in (('venue', r.get('venue_address')), ('michelin', r.get('michelin_address')), ('fallback', {'rest_0050': 'Burg van Barneveldweg 3, 9831 RD Aduard'}.get(r['code']))):
        d = bag_lookup(a) if a else None
        if d:
            found[label] = d
        time.sleep(0.15)
    d = found.get('venue') or found.get('michelin')
    if d:
        p = pt(d)
        pcode = d.get('postcode') or ''
        row.update(bag_address=d['weergavenaam'], bag_lat=round(p[0], 6), bag_lon=round(p[1], 6),
                   pin_moves_m=round(dist(pin, p)),
                   proposed_address=f"{d['straatnaam']} {d['huisnummer']}{d.get('huisletter') or ''}, "
                                    f"{pcode[:4]} {pcode[4:]} {d['woonplaatsnaam']}".replace('  ', ' '))
        row['bag_settles'] = ','.join(sorted(found))
    else:
        row['bag_settles'] = ''
    st = r.get('status')
    if st in ('closed', 'unknown'):
        row['proposal'] = 'hold: ' + st
    elif not d:
        row['proposal'] = 'hold: not in BAG'
    elif r.get('agree') is True or (r.get('agree') is False and len(found) >= 1):
        row['proposal'] = 'fix address and pin'
    else:
        row['proposal'] = 'fix address and pin (one source plus BAG)'
    out.append(row)

fields = list(out[0].keys())
if 'bag_settles' not in fields:
    fields.append('bag_settles')
w = csv.DictWriter(open(f'{S}/review.csv', 'w'), fieldnames=fields, extrasaction='ignore')
w.writeheader(); w.writerows(out)
print(len(out))
