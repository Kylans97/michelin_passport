"""Checks NL venue addresses against the BAG (PDOK Locatieserver).

For each venue: look up the stored address (free search, type adres) and
measure it against the pin; look up the address nearest the pin (reverse).
"""
import csv, json, math, re, sys, time, urllib.parse, urllib.request

S = sys.argv[1]
BASE = 'https://api.pdok.nl/bzk/locatieserver/search/v3_1'
UA = {'User-Agent': 'venue-address-check/1.0'}


def get(url):
    for attempt in range(3):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=20) as r:
                return json.load(r)
        except Exception as e:  # noqa
            time.sleep(1 + attempt)
    return None


def pt(s):
    m = re.match(r'POINT\(([-\d.]+) ([-\d.]+)\)', s or '')
    return (float(m.group(2)), float(m.group(1))) if m else None


def dist(a, b):
    R = 6371000
    la1, lo1, la2, lo2 = map(math.radians, (a[0], a[1], b[0], b[1]))
    h = math.sin((la2 - la1) / 2) ** 2 + math.cos(la1) * math.cos(la2) * math.sin((lo2 - lo1) / 2) ** 2
    return 2 * R * math.asin(math.sqrt(h))


def norm_pc(s):
    m = re.search(r'\b(\d{4})\s?([A-Z]{2})\b', s or '')
    return (m.group(1) + m.group(2)) if m else None


rows = [r for r in csv.DictReader(open(f'{S}/benelux_venues.csv')) if r['cc'] == 'NL']
out = []
for r in rows:
    pin = (float(r['lat']), float(r['lon']))
    fwd = get(f"{BASE}/free?" + urllib.parse.urlencode({'q': r['address'], 'fq': 'type:adres', 'rows': 1}))
    doc = (fwd or {}).get('response', {}).get('docs', [None])[0] if fwd else None
    rev = get(f"{BASE}/reverse?" + urllib.parse.urlencode({'lat': pin[0], 'lon': pin[1], 'type': 'adres', 'rows': 1}))
    rdoc = (rev or {}).get('response', {}).get('docs', [None])[0] if rev else None
    f_pt = pt(doc.get('centroide_ll')) if doc else None
    stored_pc = norm_pc(r['address'])
    out.append({
        'code': r['code'], 'kind': r['kind'], 'name': r['name'], 'city': r['city'],
        'stored_address': r['address'],
        'bag_match': doc.get('weergavenaam') if doc else '',
        'bag_score': round(doc.get('score', 0), 2) if doc else '',
        'stored_postcode': stored_pc or '',
        'bag_postcode': (doc.get('postcode') or '') if doc else '',
        'pin_to_address_m': round(dist(pin, f_pt)) if f_pt else '',
        'nearest_to_pin': rdoc.get('weergavenaam') if rdoc else '',
        'nearest_dist_m': round(rdoc.get('afstand', 0)) if rdoc else '',
        'lat': r['lat'], 'lon': r['lon'], 'website': r['website_url'],
    })
    time.sleep(0.15)

w = csv.DictWriter(open(f'{S}/nl_check.csv', 'w'), fieldnames=list(out[0].keys()))
w.writeheader(); w.writerows(out)
print(len(out))
