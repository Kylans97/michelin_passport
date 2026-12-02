# Regional 50 Best lists — shared guide tables and first import (2026-11-16)

Status: **APPLIED to production 2026-11-16** with the product owner's
approval; verified there (see the Michelin_Database CHANGELOG). Ledger
154/154.

Decided by the product owner on 2026-11-16: "Begin met de drie regionale
50 Best-lijsten (Azië, Noord-Amerika, Latijns-Amerika) en de gedeelde
tabellen". Design: `docs/Architecture/GUIDE_INVENTORY.md`.

## What is here

| File | What it does |
|---|---|
| `supabase/migrations/20261101410000_add_shared_guide_tables.sql` | `guides`, `guide_awards`, `guide_venue_links`, `guide_coverage`, the view `guide_awards_current`; RLS public read, no client write. No function, so no revoke is needed. |
| `prepared_regional_50_best_import.sql` | 3 guide rows, 111 `guide_awards` rows, 111 `guide_venue_links` rows, 3 `guide_coverage` rows. One transaction with guards. |
| `regional_50_best_matches.csv` | All 250 list entries: rank, the publisher's page, match status, catalogue code + country, match basis and note. |
| `_source/official_regional_lists.csv` | The three lists as read from the50.com on 2026-11-16. |
| `_source/venue_page_contacts.csv` | Address, phone and website from each 1–50 venue page (150). |
| `_source/discovery_page_contacts.csv` | Address and website from the50.com discovery pages for the 51–100 entries that had a catalogue candidate. |

## Source

Only the publisher's own site, the50.com, on 2026-11-16. Edition years are
the ones each page declares (`<meta name="list-year">`):

| List | Edition | Announced | Pages |
|---|---|---|---|
| Asia's 50 Best Restaurants | 2026 | 2026-03-25 (Hong Kong) | https://www.the50.com/restaurants/best-in-asia/list/1-50 and /51-100 |
| North America's 50 Best Restaurants | 2026 (2nd edition) | 2026-05-28 (New Orleans) | https://www.the50.com/restaurants/best-in-north-america/list/1-50 |
| Latin America's 50 Best Restaurants | **2025** | not verified, so `announced_on` is NULL | https://www.the50.com/restaurants/best-in-latin-america/list/1-50 and /51-100 |

Latin America 2025 is the current edition until the 2026 list on
**1 December 2026** (Guadalajara). That list is a second, small data file
on these tables, nothing more; the site's coverage note already says it is
coming.

Each list page carries all its entries; 100 / 50 / 100 distinct ranks. No.
1: The Chairman (Hong Kong), Smyth (Chicago), El Chato (Bogotá). Only the
1–50 entries link a venue page.

## Result

| List | Entries | In catalogue, ranked | Not in catalogue | Held back |
|---|---|---|---|---|
| Asia 2026 | 100 | **51** (36 of 1–50, 15 of 51–100) | 46 | 3 (QA-490) |
| North America 2026 | 50 | **32** | 18 | 0 |
| Latin America 2025 | 100 | **28** (23 of 1–50, 5 of 51–100) | 72 | 0 |
| **Total** | 250 | **111** | 136 | 3 |

All 111 matched rows are `status = open`. Lookups returning a wrong record: 0.

**Not in the catalogue is not added.** A regional ranking does not make a
restaurant eligible (the scope rule in `DATABASE_ARCHITECTURE.md` §3.3 is
MICHELIN star, the global 50 Best 1–100, its hall of fame, or the
Selection), so the 136 are listed in the CSV and nothing else. Whether
they should enter is a product decision, not a side effect of this import.

## How entries were matched

Names only proposed candidates (same city, or a name hit anywhere with
evidence). A match was accepted on:

- **website, phone or address** from the publisher's page agreeing with
  the catalogue row — the venue page for 1–50, the discovery page for
  51–100;
- **prior_rank_row** — the row already carries that restaurant's global 50
  Best ranks, set when that list was matched, and the city agrees. Used
  where the address disagreed (see QA-491) and nothing else on the page
  could be compared.

Look-alikes ruled out: Narisawa Tokyo, not Narisawa Shanghai (shares the
website only); Huniik, not La Barra de Huniik (next door, 417 vs 415-B);
Gaggan at Louis Vuitton is not Gaggan; Jungsik Seoul is not Jungsik New
York; Wing is not Wing Lei; no Sushi Shunji or Sushi Saito row exists,
whatever other sushi counters share Tokyo.

City-name differences, same place: Le Chique (listed Cancún, at Hotel
Xcaret Arte, Playa del Carmen), Lunario (Valle de Guadalupe / El Porvenir),
Mil (Moray / Cusco), Albi (Washington DC / Washington), Somni (Los Angeles
/ West Hollywood), The Pine (Collingwood / Creemore).

### Held back — QA-490

| Rank | Entry | Why |
|---|---|---|
| Asia 6 | Meet the Bund | Venue page: 56F West Tower, Raffles City The Bund, Hongkou. Catalogue rest_2739: The Bund Finance Center, 600 Zhongshan Dong Er Road. Not settled which venue the regional rank belongs to. |
| Asia 69 | Co- | Discovery: Shangdu Fashion Plaza, 3128 Chunxi Road. Catalogue rest_2679: Chinese Financial Center, 33 Jiaozi Avenue. No website to settle it. |
| Asia 70 | Vea | No publisher page with an address (no venue link on 51–100, no discovery page found). |

That is why Asia's coverage row is `partial`.

### Stale-looking catalogue addresses — QA-491

Matched on other evidence, but the publisher's address differs from ours:
The Chairman, Den, Lasai, Celele, Boragó, Mayta, Em, Baan Tepa. Several are
moves the catalogue has not caught up with. Identity is not in doubt; the
address and point should be re-verified in an enrichment pass. Not fixed
here.

## Local test

`supabase start` (CLI 2.122.0) on a scratch copy of `supabase/` (no
`.temp/`), own project id and ports. Every migration replayed without
error, the new one last. Fixture: the 111 matched `restaurants` rows,
exported read-only from production, loaded with
`session_replication_role = replica`.

- Run 1 of `prepared_regional_50_best_import.sql`: committed, every guard
  and post-check passed. 111 `guide_awards`, 111 `guide_venue_links`, 3
  `guide_coverage`. The (guide, rank, code, country) set read back is
  identical to `regional_50_best_matches.csv`.
- Run 2: refused by the guard ("already present"), nothing changed.
- `guide_awards_current` returns the 111 rows; No. 1 per list as above.
- As `anon`: select works on the view and every table; insert into
  `guides` is refused. As `authenticated`: delete from `guide_awards` is
  refused. RLS is on for all four tables.

Not tested: the apply against production itself; the app and site do not
read these tables yet (a separate step).

## To apply (after approval)

1. `supabase db push --linked` — applies `20261101410000` only (check
   `supabase migration list --linked` first; nothing else may be pending).
   If the CLI hangs after "Applying migration…", check for
   `public.guide_awards` in production before anything else; never re-run
   on output alone.
2. `supabase db query --linked --file supabase/data/enrichment/regional_50_best/prepared_regional_50_best_import.sql`
3. Verify the three counts (51 / 32 / 28) and the coverage rows in
   production; confirm `supabase migration list --linked` shows local and
   remote in agreement.
4. Log it in the Michelin_Database CHANGELOG with QA-490 / QA-491.

## Next

- Latin America's 50 Best 2026 on 1 December 2026: same pipeline.
- Show the rankings: the app's restaurant page and award history, and the
  site's restaurant pages and `/guides`, read `guide_awards_current` and
  `guide_coverage`. Never in gold.
- La Liste: permission request drafted in
  `docs/Architecture/guide_inventory/LA_LISTE_PERMISSION_REQUEST.md`, not sent.

---

## Latin America's 50 Best 2026 (APPLIED to production 2026-12-02)

The 2026 list was announced on 1 December 2026; both list pages on
the50.com declare `<meta name="list-year" content="2026">` (read
2026-12-02). The coverage note still said "The 2026 list follows on 1
December 2026".

| File | What it is |
|---|---|
| `_source/official_latin_america_2026.csv` | The 100 entries as read from the list page: rank, name, city, venue page (1-50 only). |
| `latin_america_2026_matches.csv` | Every entry with its match status, catalogue code + country, basis and note. |
| `prepared_latin_america_2026_import.sql` | 28 `guide_awards` rows for 2026, 1 new link, a 2026 coverage row, and the 2025 note corrected. One transaction with guards. |

| Entries | In catalogue, ranked | Not in catalogue | Held back |
|---|---|---|---|
| 100 | **28** (20 of 1-50, 8 of 51-100) | 71 | 1 (D.O.M., QA-607) |

Matching as before: the 1-50 venue page's website, phone or address
against the catalogue row; for 51-100, the 2025 match of the same
restaurant (`prior_rank_row`) or a discovery page address (La Once Mil).
Lookups returning a wrong record: 0. All 28 rows are `status = open`.

Against 2025: Le Chique dropped off the list; La Once Mil is new to it.
The 2025 rows stay as history; `guide_awards_current` reads 2026.
`announced_on` stays NULL, since no page gives the date.

Local test (2026-12-02): full replay of all migrations with `supabase
start` on a scratch copy, fixture of the 29 restaurants and the 2025 rows
exported read-only from production. Run 1 committed and every check
passed: 28 rows for 2026, 28 for 2025 untouched, 29 links, the view
returns 28 with Kjolle first, and the (rank, code, country, list) set read
back is identical to the CSV. Run 2 was refused by the guard.

To apply (after approval):
`supabase db query --linked --file supabase/data/enrichment/regional_50_best/prepared_latin_america_2026_import.sql`,
then read back the counts and log it in the Michelin_Database CHANGELOG
with QA-607.

Applied 2026-12-02 with the product owner's approval and read back: 28 / 28 / 29 links / 28 current, identical to the CSV.

---

## The missing regional 50 Best restaurants (APPLIED to production 2026-12-02)

Decided by the product owner on 2026-12-02 ("Yes, new reason"): a
restaurant ranked on a regional list may enter the catalogue, with
`inclusion_reason = 'regional_50_best'`. 138 entries were not in the
catalogue (46 + 3 held Asia, 18 North America, 71 Latin America 2026).

| File | What it is |
|---|---|
| `supabase/migrations/20261102330000_add_regional_50_best_inclusion_reason.sql` | Widens `inclusion_reason_valid`; adds 6 countries (PY, VE, BO, CR, GT, PH) and 25 cities. No function. |
| `prepared_regional_50_best_new_restaurants.sql` | 116 restaurants, their 116 rankings and links, Myojaku's ranking, 3 hotel links, the three coverage notes. One transaction with guards. |
| `new_restaurants.csv` | Every new row: source page, address, pin and the evidence for it. |
| `held_back.csv` | The 21 not added and why (QA-608, QA-490). |
| `_source/own_sites_20261202.csv` | Own-site lookups for the 17 entries the publisher gives no address for. |

| List | Before | Added | After | Held |
|---|---|---|---|---|
| Asia 2026 | 51 | 32 + Myoujyaku (= rest_0493 Myojaku) | 84 | 16 |
| North America 2026 | 32 | 18 | **50, complete** | 0 |
| Latin America 2026 | 28 | 66 | 94 | 5 + D.O.M. (QA-607) |

**Address, phone, website:** the publisher's own page (venue page for
1-50, discovery page for 51-100); for 9 entries with no publisher address,
the restaurant's own site. Phones kept only where they carry the right
country code. No cuisine, stars, Place ID or descriptive text.

**Pin:** the Google Maps record whose name matches and whose website,
phone or house number agrees with the publisher (111 rows), or, where
Google gives no pin (Seoul) or no single place, the OpenStreetMap record
named for the restaurant at the publisher's house number (5 rows: SAN,
Alla Prima, Jungsik, Kwonsooksoo at building level, Crizia where OSM and
Google agree within 30 m). OpenStreetMap on its own proved unreliable:
9 of 87 name-only hits were schools or other venues kilometres away, so
it is only ever a second witness. Phayawi's pin rests on the street only.

**Duplicates:** checked by website against the whole catalogue (that is
how Myoujyaku turned up as Myojaku) and by a 50 m guard in the SQL. Two
new pins sit near existing rows on purpose: Ms. Maria & Mr. Singh upstairs
from Gaggan (rest_0298), Selma a few doors from El Chato and Leo.

**Hotels:** linked by address: Côte by Mauro Colagreco to Capella Bangkok
(hotel_752), Mauka to Palacio Nazarenas (hotel_745), Caleta to Sofitel
Legend Casco Viejo (hotel_788). property_name for six hotels we do not
hold. Dōgon carries neither (sources disagree on the hotel's name).

**Cities** follow the list's own names, as in November (Penang, Manila for
Toyo Eatery in Makati, Wakayama for Villa Aida in Iwade, Montreal rows in
the existing Montréal).

**Not decided here:** these restaurants earn no Passport stamp under the
2026-11-29 rule (a star or World's 50 Best), so a visit is kept in the
Visited list only. `DATABASE_ARCHITECTURE.md` §3.3 still describes the old
scope; it is the record and is not edited without being asked.

Local test (2026-12-02): full replay of every migration including
20261102330000; fixture of all 3,721 production restaurants and 2,388
cities, the three hotels and every regional guide row, read-only.
Run 1 committed with every guard and post-check: Asia 84, North America
50, Latin America 94 current; 116 rows in 55 cities, all in
`restaurants_full`, readable by anon, no city in another country; three
hotel links; Myojaku ranked 33. Run 2 was refused ("116 codes already
exist"). A first run had stopped on the city guard (Montreal vs the
existing Montréal), fixed before the passing run.

To apply (after approval): `supabase db push --linked` (applies
20261102330000 only), check `supabase migration list --linked`, then
`supabase db query --linked --file supabase/data/enrichment/regional_50_best/prepared_regional_50_best_new_restaurants.sql`,
read back the counts, and log it with QA-608.

Applied 2026-12-02 with the product owner's approval: migration (ledger 216/216), then the import; read back 116 rows, rankings identical to the CSV, Asia 84 / North America 50 / Latin America 94, 3 hotel links, Myojaku 33.
