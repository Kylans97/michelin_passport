# Benelux hotel bios: starting values from each hotel's own website

Product owner, 2026-11-30: "Kan je bio's gaan schrijven voor hotels in de
Benelux?" Same method and rules as the restaurant bios
(`../nl_restaurant_bios/`, `../be_lu_restaurant_bios/`), same table:
`venue_about_starting_values` with `venue_type = 'hotel'`, shown through
`venue_about_current`, which the hotel page already reads
(`hotel_detail_screen.dart`), so no app change is needed. A hotel's own
approved text replaces ours.

**Status: applied to production 2026-11-30** (product owner: "Yes, load them"), one transaction with its checks passing. Read back: 666 starting values in the table (631 before); NL 17 of 18, BE 16 of 18 and LU 2 of 2 open hotels show theirs through `venue_about_current` with `source = 'starting_value'`.

## Files

| File | What |
|---|---|
| `benelux_hotel_bios.csv` | One row per open NL, BE or LU hotel (38): `hotel_code, country_code, name, bio, source_url, read_on, notes`. |
| `benelux_hotel_bios_evidence.csv` | Per hotel, `fact \| page url \| original wording`, separated by ` \|\| `. |
| `benelux_hotel_bios_load.sql` | Loads the 35 written bios in one transaction. Each row resolves on `hotel_code` AND its own `country_code`; refuses an existing starting value, a sentence break dash or an award word (the restaurant list plus "key"/"keys"), and any count but 35. |
| `build.py`, `research/` | The production list (`todo.csv`, read only) and the two research batches; `python3 -I build.py research` regenerates the files with the review edits. |

## Scope (production, read only, 2026-11-30)

38 open hotels: 18 NL, 18 BE, 2 LU. All have a `website_url`; none had a
starting value or an about submission.

## How the bios were written

- Two agents read the 38 hotel sites with curl under the restaurant brief,
  adapted for hotels: the building and its history, setting, rooms in
  general terms, spa or garden, and the restaurants and bars by name where
  the site names them. No Keys, stars, "five-star", rankings, memberships
  (Relais & Châteaux, Leading Hotels, Small Luxury Hotels) or awards; no
  rates, packages or seasonal offers.
- Review here: all 35 bios read. Three edits, each in its row's notes: The
  Notary's suite count (taken from the site menu, not stated), Faubourg 21's
  two restaurant names (only in a festive offer panel) and Central Park's
  wine count (the site gives both 1,750 and 2,750).
- De L'Europe's history and restaurant pages were read through a
  summarising fetch after its site started blocking curl; a second,
  separate fetch confirmed the opening on 23 September 1896, the 107 rooms
  with 55 suites and the five restaurant and bar names, quoted.
- Tested on a throwaway Postgres 17: 35 loaded (17 NL, 16 BE, 2 LU), a
  decoy row with the same code in another country untouched, a rerun
  refused.

## Counts

35 written, 3 blank, each because the site blocks automated reading:
Botanic Sanctuary Antwerp (Cloudflare), Hôtel Amigo (Akamai), Tivoli Doelen
(403). Each needs a look in a browser.

## Data findings for review (not acted on)

- **La Butte aux Bois (`hotel_151`):** its fine dining restaurant is now La
  Source under chef Ralph Hermans; our linked restaurant is still "Ralf
  Berendsen" (`rest_0167`, already in QA-212 as possibly no longer trading
  as stored).
- **Corinthia (`hotel_153`):** La Paix by David Martin opened in the hotel
  on 15 September 2026; `rest_0836` La Paix still has its Anderlecht
  address and no link (QA-214). The hotel calls itself Corinthia Brussels;
  the catalogue name is Corinthia Grand Hotel Astoria Brussels.
- **Dukes' Palace (`hotel_150`):** the home page names a Dukes' restaurant
  and chef, the culinary page Restaurant Julien and Bar Julien; the bio
  follows the culinary page and names no chef.
- **Soho House (`hotel_04`):** a private members' club whose bedrooms can be
  booked; worth a look against the hotel scope rule.
- **Smaller:** La Réserve's site writes Elizabetlaan (catalogue
  Elizabethlaan); Het Roode Koper gives Leuvenum, a village of the stored
  Ermelo; The Dylan's `/en/` path redirects to an unrelated blog post.
