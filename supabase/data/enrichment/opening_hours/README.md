# Opening hours and NL menu prices, staged 2026-12-02

Nothing here has been written to production. Waiting on product-owner review.

## Where hours live and who edits them

- Table `restaurant_opening_hours` (migration `20261101180000_add_restaurant_opening_hours.sql`):
  per ISO weekday, up to two ranges. If a restaurant has any row, a weekday with no row counts as closed. With no rows at all, the page shows nothing.
  Restaurants only.
- A claimed venue edits its own hours in the app: VenueManagementScreen → "Opening hours" → `VenueOpeningHoursScreen`.
  That screen calls the `set_restaurant_opening_hours` RPC, which checks `is_active_venue_manager()`, replaces the whole week and goes live without review (decided 2026-11-02).
  Closed days go through `add_restaurant_closure` / `remove_restaurant_closure`. **The edit path already exists, so no migration is needed.**
- On 2026-12-02 no restaurant had any hours, and none of the 191 target restaurants had an active manager.

## Files

| File | What |
|---|---|
| `nl_opening_hours_candidates.csv` | All 168 NL restaurants |
| `selection_opening_hours_candidates.csv` | All 62 current Mantelier Selection restaurants (39 NL, overlapping the file above, plus 23 in ES/PT/BE/FR/NO) |
| `prepared_opening_hours.sql` | **Prepared, not applied.** Inserts only the rows where `apply = yes` |
| `nl_menu_prices_20261202.csv` | NL published menu prices (extra scope, product owner 2026-12-02). No band, no schema |
| `BRIEF.md`, `PRICES_BRIEF.md`, `build_staging.py` | Research rules, and the merge/validation script |

## How to read the hours files

- `finding`: one of `found`, `unclear`, `no_hours_published`, `closed`, `site_unreachable`, `skipped_closed_in_db`.
- `apply`:
  - `yes`: found on the venue's own site, high certainty, all seven days stated.
  - `review`: hours are complete, but at least one of these holds:
    - they rest on MICHELIN;
    - closed days were inferred because the site leaves them out;
    - the closing time may be a last seating.
  - `no`: nothing storable.
- Day columns: `closed`, `HH:MM-HH:MM`, two ranges joined by `|`, or blank (unknown).
  Every day was checked against the same rules the RPC enforces.
- Google was not cross-checked for any row (`google_cross_check = not_checked`). Google's pages could not be read reliably by the research tools.
- Venue times are often arrival or seating windows ("ontvangst 18:30–19:30", "vanaf 18:00"). Those were left blank, never turned into closing times. This explains most `unclear` rows.

## Coverage

| | NL (168) | Selection (62) |
|---|---|---|
| found | 56 (31 `apply=yes`, 25 `review`) | 27 (21 yes, 6 review) |
| unclear | 103 | 29 |
| no hours published | 5 | 6 |
| closed (new evidence) | 1: rest_0108 The White Room, the site says "officieel gesloten" | 0 |
| site unreachable | 1: rest_0043 Demain | 0 |
| already closed in DB | 2: rest_0144, rest_0149 | 0 |

38 distinct restaurants are in `prepared_opening_hours.sql`.

## Catalogue findings for review (not acted on)

None of these has a QA id yet. Ids come from `qa_issues.csv` at apply time.

- **rest_0108 The White Room:** the venue's own site says it has closed; no date given. The DB status is still open.
- **rest_0043 Demain (Cadzand):** no official site found, and the MICHELIN page is 404. MICHELIN's phone differs from ours.
- **rest_0098 Sense:** no site found, and the MICHELIN page is 404.
- **rest_0781 Graphite by Peter Gast:** no site found, and the MICHELIN pages are 404.
- **rest_0072 Noor:** closing. The site says "until Noor closes", with last tables on 10 Dec 2026.
- **rest_0095 Ron Gastrobar:** plans to close in mid-February 2027.
- **rest_0096 Sabero:** moving on 1 Feb 2027 to Torenallee 18, Eindhoven, as "Restaurant Matsu | Chef's Table Sabero".
- **rest_0085 Restaurant 212:** the site shows "Coming 2027", unexplained.
- **rest_4260 Album (BE):** the website_url serves TBLS marketing pages, so the URL looks wrong.
- **rest_4222 Hatsune:** two different addresses appear in secondary sources.

## Menu prices (NL)

760 rows across all 168 restaurants:
- 101 restaurants have at least one confirmed price.
- 31 have only unclear prices.
- 36 have none: à la carte, prices shown only as images, no site, or closed.

`currency` is blank wherever the venue prints no currency sign. It was not assumed to be EUR. Wine pairings are separate rows.
