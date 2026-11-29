"""Checks BE and LU venue addresses against OpenStreetMap (Nominatim).

Looks up the stored address and measures it against the pin. Nominatim's
usage policy: at most one request per second, an identifying user agent.
"""
import csv, json, math, sys, time, urllib.parse, urllib.request

S = sys.argv[1]
UA = {'User-Agent': 'venue-address-check/1.0 (catalogue data review)'}


def get(url):
    for attempt in range(3):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=20) as r:
                return json.load(r)
        except Exception:
            time.sleep(2 + attempt)
    return None


def dist(a, b):
    R = 6371000
    la1, lo1, la2, lo2 = map(math.radians, (a[0], a[1], b[0], b[1]))
    h = math.sin((la2 - la1) / 2) ** 2 + math.cos(la1) * math.cos(la2) * math.sin((lo2 - lo1) / 2) ** 2
    return 2 * R * math.asin(math.sqrt(h))


rows = [r for r in csv.DictReader(open(f'{S}/benelux_venues.csv')) if r['cc'] in ('BE', 'LU')]
out = []
for r in rows:
    pin = (float(r['lat']), float(r['lon']))
    res = get('https://nominatim.openstreetmap.org/search?' + urllib.parse.urlencode(
        {'q': r['address'], 'countrycodes': r['cc'].lower(), 'format': 'jsonv2', 'limit': 1, 'addressdetails': 1}))
    time.sleep(1.1)
    rev = get('https://nominatim.openstreetmap.org/reverse?' + urllib.parse.urlencode(
        {'lat': pin[0], 'lon': pin[1], 'format': 'jsonv2', 'zoom': 18, 'addressdetails': 1}))
    time.sleep(1.1)
    hit = res[0] if res else None
    ra = (rev or {}).get('address', {})
    out.append({
        'code': r['code'], 'kind': r['kind'], 'cc': r['cc'], 'name': r['name'], 'city': r['city'],
        'stored_address': r['address'],
        'osm_match': hit['display_name'] if hit else '',
        'osm_match_type': f"{hit.get('category')}/{hit.get('type')}" if hit else '',
        'pin_to_address_m': round(dist(pin, (float(hit['lat']), float(hit['lon'])))) if hit else '',
        'pin_street': ' '.join(x for x in [ra.get('road', ''), ra.get('house_number', '')] if x),
        'pin_place': ra.get('village') or ra.get('town') or ra.get('city') or ra.get('municipality') or '',
        'pin_postcode': ra.get('postcode', ''),
        'lat': r['lat'], 'lon': r['lon'], 'website': r['website_url'],
    })

w = csv.DictWriter(open(f'{S}/be_lu_check.csv', 'w'), fieldnames=list(out[0].keys()))
w.writeheader(); w.writerows(out)
print(len(out))
