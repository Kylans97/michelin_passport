# Concierge groundwork: Selection facts

Researched 2026-12-04 for `docs/Architecture/CONCIERGE_PLAN.md` (step 1:
verified facts for every suggested place). **Staged for review, nothing
imported.** Each file goes in through its existing import procedure, and
only on a yes.

`inputs/selection_*.csv` are the 65 current Selection restaurants with what
each still lacked. `staging/` holds the research, in three batches each:

| File | What | Confirmed |
|---|---|---|
| `hours_*.csv` | Opening hours, ISO weekday, slot 1 or 2, clock times | 17 more restaurants (of 39 without hours) |
| `prices_*.csv` | Set menus and pairings, the `be_menu_prices` format | 8 more restaurants (of 37 without prices) |
| `booking_*.csv` | The booking link the venue's own site gives, and its platform | 57 of 65 |
| `opened_*.csv` | Opening date with precision and the quote | 3 (of 35 without one) |

All values were read from the venue's own site, menus and PDFs (opening
dates also from press), with Firecrawl. Booking links were only followed
from the venue's own site; no platform was searched by name. Every file
was checked for valid weekdays, slots, clock times, price kinds,
currencies, amounts and duplicates.

## Why so few hours and prices

- **Hours:** many sites print only a start time ("vanaf 18.00", "18:00
  till late") or reservation slots, and a closing time is never made up.
  Others name days without times, or two pages disagree (Hatsune, Candeal,
  Bistro LOF). Those rows are blank and `unclear`.
- **Prices:** most of the Selection is à la carte (Dame aan de Kade, Élan,
  KID, Parea, Toet, Toscanini, Bar Berta, Louise Petit, Ofício and more);
  the band is set from a set menu, so they get none. Some menus are images
  that could not be read (Troef, Roze Gastro, Chez Hugo, Camarat).

## For review

- **Booking platforms:** Zenchef 12, Guestplan 6, CoverManager 3, TheFork
  3, phone only 3, and 34 "other": Tebi (21), Frank, Fresto, TBLS,
  WeReserve, myrestoo, easyTable, Gastroplanner, Reserve with Google. Where
  the site only embeds a widget, the link is the venue's own page with the
  widget. Bar Bordell takes no reservations (walk in). InVINcible's
  Guestplan widget is filed as "other"; it can be `guestplan`.
- **Unclear opening dates, held back:** Album (2020-10-01, an announcement
  before it opened, and then as a breakfast place), Karak (2017-09-01, the
  move to new premises, not the first opening), Tewatashi Sushi
  (2024-10-08, a pre-opening press release).
- **Binnenvisser:** "5 courses | 49/56" with no currency and no
  explanation of the two amounts; held back.
- **Hours past midnight:** Wolf Atelier to 01:00, Ofício to 00:00.
- **Opening dates found but not asked for**, not written:
  Dynamit opened 19 August 2020, Candeal June 2023, Boon & de Koot May
  2025, Chez Hugo since 2012 (these restaurants already had a date or were
  not in the opening-date list).

## Found on the way (catalogue, not changed)

- **Pikaar** in Riethoven is Cas Pikaar's new restaurant; he closed the
  starred Pikaar in Hilvarenbeek on 24 August 2025. Worth checking how the
  catalogue holds both.
- **Christmas closures** for `restaurant_closures`: Dynamit 21 Dec to 6
  Jan, Boon & de Koot 25 Dec to 3 Jan, Remouillage 24 Dec to 6 Jan,
  Toscanini 25 Dec to 3 Jan.
- **Deposit and fraud warnings:** Toet and Troef take a €30 deposit through
  Frank; Toet, Troef and Kaagman & Kortekaas warn about fake deposit
  requests in their name.
- **Roze Gastro** still shows "opening soon" on its homepage although it is
  open; **Sushi Misaki** opens in Rotterdam on 10 December.
