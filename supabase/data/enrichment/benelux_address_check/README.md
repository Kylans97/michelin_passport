# Benelux address check, 2026-11-29

Product owner, 2026-11-29: "kan je een check doen op alle addressen in de
benelux? het adres van la provence klopte bijvoorbeeld al niet".
**Applied 2026-11-29** (`prepared_fix.sql`, one transaction). QA-565 to QA-572.

## What was checked

All 317 open Benelux venues in production (NL 134 restaurants and 18
hotels, BE 133 and 18, LU 12 and 2), exported 2026-11-29.

| Country | Checked against | Result |
|---|---|---|
| NL | BAG via PDOK Locatieserver: the stored address looked up and measured against the pin, and the address nearest the pin (`check_nl.py`, `nl_bag_check.csv`) | 73 of 152 off: 5 postcode only, 10 pin elsewhere, 58 address not in the BAG |
| BE, LU | OpenStreetMap Nominatim, one request a second (`check_be_lu.py`, `be_lu_osm_check.csv`) | 156 of 165 within 150 m; the other 9 are spelling or OSM gaps with the pin on the stored address, except Sensum Gent and Philippe Fauchet, researched below and both right |

The NL errors sit almost entirely in the original import (`rest_00xx`,
`hotel_0x`/`hotel_1x`): wrong streets, house numbers and postcodes, often
from another city (De Kromme Watergang's postcode belonged to Buinen,
Wiesen's to Roosendaal). De Juwelier carried Zoldering's address; De
Librije its address from before 2000; Fred its address before its 2022
move. The pins were nearly always right.

## Research

The 75 flagged venues (73 NL, 2 BE) were each read on two primary
sources, the venue's own website and its MICHELIN page, 2026-11-29, never
Google or aggregators (`research_sources.json`: both addresses verbatim
with the URL read). Every agreed address was then found in the BAG
(`place_bag.py`), which settles house letters and postcodes and gives the
pin.

## The proposal (`review.csv`, `prepared_fix.sql`)

- **70 updates**: 69 addresses, 6 pins (Noor 4.6 km, Wolfslaar 2.8 km,
  Ambrozijn 103 m, Odille 83 m, Tivoli Doelen 19 m, The Dylan 18 m). An
  address is written as street, number and house letter from the BAG, the
  postcode, and the place as MICHELIN writes it; the BAG's floor addition
  (`-H`) is left out, as venues write it.
- **Pieters Restaurant**: address only. MICHELIN and the venue agree on
  Hoofdstraat 75, 2861 AL Bergambacht, which the BAG doesn't have; the pin
  stays (34 m from Hoektoren 19).
- Every update is guarded by the address stored on 2026-11-29; all 70
  matched exactly one row in a read-only check that day.

## Held back

| Venue | Why | QA |
|---|---|---|
| The White Room by Jacob Jan Boerma | Own site: "The restaurant has now officially closed". MICHELIN still lists it at Dam 9. Status is the product owner's call | QA-566 |
| Demain, Cadzand | Gone from MICHELIN (404, not in the Cadzand list) and from the host hotel's site; no closure notice | QA-567 |
| Vista, Willemstad | Own site unreachable; only MICHELIN (Havenhoofd 2, 4797 SR, in the BAG) | QA-568 |

Also found, not changed here: Noor closing (tables to 9 December 2026),
Sabero moving to Torenallee 18, Eindhoven, from 1 February 2027, Versaen
to Marktstraat 14, Ravenstein, mid February 2027 (QA-569); Herberg Onder
de Linden filed under the city Groningen while it is in Aduard, and the
city row "Capelle aan de Ijssel" misspelt (QA-571); wrong `michelin_url`
for Sense (opens SENSE in Athens) and Da Vinci (404) (QA-572).
