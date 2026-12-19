# Editorial Selection — first entries

Prepared 2026-10-28. **Applied 2026-10-28**: the migration, then step 1 of `prepared_insert.sql` (Tacite `rest_1840`, Petit Péché `rest_1841`). Google Place IDs are still NULL; find them with find-place-id and update the rows.

The Selection ("Mantelier Selection" in the app) is the fourth way a
restaurant enters the catalogue, added by
`supabase/migrations/20261023120000_add_editorial_selection.sql`. See the
scope rule in `docs/Architecture/Michelin_Database/DATABASE_ARCHITECTURE.md`.

| File | What it is |
|---|---|
| `candidates.csv` | Tacite and Petit Péché, Amsterdam: researched values with sources and notes |
| `prepared_insert.sql` | Checks, then one statement that inserts both restaurants and their Selection entries |

## Before apply

1. **Review `candidates.csv`.** Two open points on Petit Péché:
   - **Spelling.** The venue writes "Petit Péché"; the request said
     "Petit Pêche".
   - **Season.** The Amsterdam restaurant runs November–April; the team is
     in Zandvoort May–September. Recorded as `open`. Whether to record the
     summer months another way is your call.
2. **Find the Google Place IDs** with find-place-id, using the coordinates
   in the CSV as proof. No Places API access was available here, so both are
   blank. Fill them in `prepared_insert.sql` or leave them NULL on purpose.
3. **Apply the migration**, then run `prepared_insert.sql` step 0 and read
   its output: the Amsterdam city row, zero restaurants within 50 m, and the
   highest code.
4. **Run step 1, then step 2.** Record the apply in both changelogs.

## Sources

- Addresses, phones and hours come from each venue's own site.
- Tacite's postcode comes from Amsterdam's alcohol-licence notice
  (gmb-2026-55686).
- Coordinates are BAG address points from PDOK.

## Left blank on purpose

| Field | Why |
|---|---|
| Cuisine | Neither restaurant has a MICHELIN description, so there is no source to map to `cuisine_id` without guessing. |

Tacite's Instagram (`tacite.amsterdam`) was supplied by the product owner on
2026-10-28. It is not linked from the venue's own site.

## 2026-11-22: Mont Blanc, Troef, Dame aan de Kade, Camarat

`candidates_20261122.csv` and `prepared_insert_20261122.sql`. **Applied 2026-11-22** as `rest_4208`–`rest_4211`, with Place IDs. QA-534–QA-536; see the Michelin_Database changelog.

## 2026-11-25: Candeal (Marbella), Onglet (Maastricht)

`candidates_20261125.csv` and `prepared_insert_20261125.sql`, with Place IDs and MICHELIN cuisines. **Applied 2026-11-25** as `rest_4216` and `rest_4217`. Step 0 was read against production on 2026-11-25 and step 1 checked with `explain` (no rows written). QA-563, QA-564.

## 2026-11-29: nine more (Amsterdam, Rotterdam, Lisbon, Seillans)

`candidates_20261129.csv` and `prepared_insert_20261129.sql`: John Dory, Oocker, Wils Bakery Café, Remouillage, Hatsune and Umeno (Amsterdam), Héroine (Rotterdam), Ofício (Lisbon), Chez Hugo (Seillans, with a new city row), as `rest_4218` to `rest_4226`. **Applied 2026-11-29.** QA-573 to QA-578; see the Michelin_Database changelog. Step 0 read against production on 2026-11-29 (expected rows only: Wils `rest_0118` and Zoldering `rest_0122`, both different venues) and step 1 checked with `explain` (no rows written).

- Left out: La Dame de Pic London, closed 15 February 2025. Held: De Utrechtse Dwarstafel, no BAG point for 107-109 and no 2026 sign it is open.
- Umeno: the venue and Google write 1076 JA; the BAG has Agamemnonstraat 27 under 1076 LP, which is stored.
- No Place ID yet for John Dory, Oocker, Wils Bakery Café, Ofício and Chez Hugo.
- Chez Hugo: BAN address point (exact house number); not in MICHELIN, Gault&Millau 2026 11/20. A seasonal closure (about January to mid March) appears only in the tourism office listing, not on the venue's site, so it is stored as `open`. Gault&Millau writes 4a; the venue writes 4.
- John Dory's MICHELIN page returns 404; possibly dropped from the guide. Wils Bakery Café, Héroine and Ofício are MICHELIN listed without a star (Bib for Ofício, likely for Wils Bakery Café); no award is stored, only their cuisines.
- Ofício has no domain of its own; the website is its page on the operator group's site, where MICHELIN links too.

## 2026-11-29: Sushi Oodo (Amsterdam)

`candidates_20261129b.csv` and `prepared_insert_20261129b.sql`, as `rest_4227`. **Applied 2026-11-29.** QA-580. Step 0 read against production and step 1 checked with `explain`. Stored as "Sushi Oodo" (the product owner's name, the domain and Instagram); the site's title says "Oodo". Not in MICHELIN; no Place ID yet; BAG point shared by 33-H, 33-1 and 33-2.

## 2026-11-29: nine more in Amsterdam

`candidates_20261129c.csv` and `prepared_insert_20261129c.sql`: Parea, Kai (the teppanyaki bar on De Clercqstraat, chosen by the product owner), Toscanini, Kaagman & Kortekaas, Café de Klepel, Restobar Massalia, Élan, Roux and Enoteca Capri, as `rest_4228` to `rest_4236`. **Applied 2026-11-29.** QA-582. Step 0 read against production (only Daalder, a different venue, within 150 m) and step 1 checked with `explain`. Kaagman & Kortekaas, Massalia and Roux carry MICHELIN cuisines, no award. Massalia's Place ID is blank (Google says number 17; venue, MICHELIN and BAG say 21). Élan's phone is from its Google listing only.

## 2026-11-29: InVINcible (Antwerp), Boon & de Koot, Wolf Atelier (Amsterdam)

`candidates_20261129d.csv` and `prepared_insert_20261129d.sql`, as `rest_4237` to `rest_4239`. **Applied 2026-11-29.** QA-583. Step 0 read against production (no duplicates, nothing within 150 m) and step 1 checked with `explain`. All three MICHELIN listed without a star (Boon & de Koot Bib Gourmand 2026): cuisines only, no award. InVINcible: the venue writes Haarstraat 9, MICHELIN 7, one building; coordinates from the Flanders address register. Boon & de Koot: BAG point for 173, no 171 in the BAG. No Place IDs yet.

## 2026-11-29: sixteen in Lisbon, Madrid, Andalusia, València and Amsterdam

`candidates_20261129e.csv` and `prepared_insert_20261129e.sql`, as `rest_4240` to `rest_4255`, with new city rows Estepona and Benalmádena. **Applied 2026-11-29.** QA-584 to QA-586. Step 0 read against production (only Toki, a different venue, within 150 m) and step 1 checked with `explain`. Left out as already starred: Belcanto, Blossom, Cañabota. Karak carries `property_name` One Shot Mercat 09 (not a catalogue hotel). La Perla is the Benalmádena Pueblo restaurant the product owner chose; its house number (2 or 12) and postcode (29631 or 29639) differ between sources. Cávala has no website of its own.

## 2026-11-29: Sushi Misaki, Tewatashi Sushi (Amsterdam), Bar Berta, Louise Petit (Rotterdam)

`candidates_20261129f.csv` and `prepared_insert_20261129f.sql`, as `rest_4256` to `rest_4259`. **Applied 2026-11-29.** QA-587. Step 0 read against production (Zeezout and Mont Blanc nearby, different venues) and step 1 checked with `explain`. None in MICHELIN. Tewatashi's address and phone come from its Google listing (its own site gives neither); stored as BAG 326H. Louise Petit as it writes itself, Veerhaven 12-13b.

## 2026-11-30: Album, Bar Bordell, Veranda (Antwerp), Blossem (Breda), Pikaar (Riethoven), Roze Gastro (Oslo)

`candidates_20261130.csv` and `prepared_insert_20261130.sql`, as `rest_4260` to `rest_4265`, with a new city row Riethoven. **Applied 2026-11-30.** QA-588. Step 0 read against production (only Kommilfoo, a different venue, within 150 m) and step 1 checked with `explain`. Left out: Misera (already `rest_0799`) and Le Pristine (closes after 19 December 2026; the product owner's choice). Bar Bordell is a wine bar, added on the product owner's word. Roze Gastro confirmed by the product owner; pin between Thereses gate 20A and 20B. Album and Pikaar carry MICHELIN cuisines, no award. No Place IDs yet.


`place_ids_20261130b.csv` and `prepared_place_ids_20261130b.sql`: Place IDs for Bottleshop, KID and Cafe Binnenvisser (`rest_4286` to `rest_4288`), all three confirmed 1 to 7 m from the BAG pin. **Applied 2026-11-30** on the product owner's word. QA-604. The pre-checks (3 rows to fill, no ID held by a restaurant or hotel) were read against production on 2026-11-30.

## 2026-12-02: Jus & Pepper, Bar Bet (Utrecht), Bistro LOF (Leersum)

`candidates_20261202_utrecht_leersum.csv` (evidence beside it) and `prepared_insert_20261202_utrecht_leersum.sql`, as `rest_4408` to `rest_4410`. **Applied 2026-12-02**, read back. QA-609. The first additions to bring bio, hours and prices in the same import (product owner, 2026-12-02). Jus & Pepper: hours from its site footer (its contact page says Wednesday, not Tuesday). Bar Bet and LOF: no hours (no closing times). Prices: LOF's surprise menu stored (EUR 57.50 and 75, band €); Jus & Pepper's and Bar Bet's held because their menus print no currency sign. Neither Utrecht venue is in MICHELIN; LOF carries MICHELIN's cuisine Modern French and pin, and `property_name` Parc Broekhuizen. No Place IDs yet.

## 2026-12-02: cuisines for 20 Selection restaurants, and Omakase

`cuisines_20261202.csv` (every restaurant researched, with the restaurant's own phrase and the independent source), `build_cuisines_20261202.py` and `prepared_cuisines_20261202.sql`. **Applied 2026-12-02**, read back. None of the 33 Selection restaurants without a cuisine has a current MICHELIN page (John Dory's and Xanglot's now return 404), so all are `editorial`. 12 rest on their own words plus an independent source; 7 on their own words alone, approved by the product owner (John Dory, Kai, Jus & Pepper, La Bulla, Skizzo, Blossem, Roze Gastro). New cuisine **Omakase** in the Japanese family, on the owner's word, for Sushi Oodo, Sushi Misaki and Tewatashi Sushi, and for Umeno, whose own site says "Japanese Omakase". 13 stay blank because their own words name no cuisine or the sources disagree (Oocker, Remouillage, Hatsune, Parea, Élan, Familjen, Bono Lisboa, Sala de Despiece, La Perla, Dynamit, Fyr, Bar Bordell, Bar Bet).

Found on the way: Xanglot has moved to Carrer de l'Almirall 14 and Dynamit to Calle Dos Aceras 1 (their own sites); the catalogue addresses were not changed here.

Later the same day: **Hatsune** (`rest_4222`) gets Omakase on the owner's word ("Hatsune is also Omakase"), `prepared_cuisine_hatsune_20261202.sql`, applied and read back. 12 Selection restaurants remain without a cuisine.

Then, on the owner's word that own words alone may do ("and if you can pull something from the websites of the rest"): Familjen (Scandinavian), Bono Lisboa (Creative, Contemporary), Fyr (Contemporary) and Bar Bet (Seasonal Cuisine), `prepared_cuisines_20261202b.sql`, applied and read back. Eight stay blank because their own sites describe a format or their produce, not a cuisine: Bar Bordell, Dynamit, Élan (checked by the owner too), La Perla, Oocker, Parea, Remouillage, Sala de Despiece.

2026-12-16: **Peps** (`rest_4411`), **Wijnbar Paulus** (`rest_4412`) and **Bar François** (`rest_4413`), Amsterdam, `prepared_insert_20261216_peps_francois_paulus.sql` and `prepared_insert_20261216_bar_francois.sql`, applied and read back (QA-629). Bar François has no site of its own and went in on the owner's word with only its BAG address and a short bio from Het Parool's headline. The same day the Selection got categories: `prepared_selection_categories_20261216.sql`, 60 rows on 47 restaurants.

2026-12-19: **Ikaria Park** (`rest_4414`), **Wijnbar Clos** (`rest_4415`) and **Barlotta** (`rest_4416`), Amsterdam, `prepared_insert_20261219_ikaria_clos_barlotta.sql`, applied and read back (QA-631). Wolf Atelier was already in; Roest held back (address not in the BAG).
