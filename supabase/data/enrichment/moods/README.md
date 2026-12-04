# Venue features for mood search: research template

Pilot for `docs/Architecture/MOOD_SEARCH_PLAN.md`. Written 2026-12-04.
**Site columns researched on 2026-12-04, not yet reviewed, nothing
imported.** No table exists yet for these features; the editorial columns
are still empty.

## The file

`venue_features_selection_20261204.csv`: one row per current Mantelier
Selection restaurant (65, read from production on 2026-12-04 with
`editorial_selections.removed_on is null`). Prefilled from production:

- `restaurant_code`, `name`, `city`, `country_code`, `website_url`
  (identity is the code and country, never the name);
- `has_hours`, `has_prices`, `has_pairing_price`, `has_opened_on`, and
  `todo_hours`, `todo_prices`, `todo_opened_on` marking what to complete in
  the same pass (39 without hours, 37 without prices, 35 without an
  opening date). Those go through the existing price, hours and opening
  date imports, not into this file.

Everything else is blank, to be researched.

## How to fill a row

- **A blank means unknown.** Write `no` only when a source says so. Never
  fill a cell to make a mood fit.
- **Allowed values** are in the plan's feature tables: `yes`/`no`,
  `room_size` = `intimate`/`medium`/`large`, `noise` = `quiet`/`lively`,
  `wine_list_size` = `small`/`medium`/`large`, `max_group` = a number,
  `music_nights` = days such as `Fri,Sat`, `celebration_touch` = a few
  words from the venue's own text.
- **Site columns** (from the venue's own site, menu or group booking page;
  Firecrawl when connected): `terrace`, `bar_seating`, `chefs_table`,
  `private_room`, `max_group`, `sommelier`, `wine_list_size`,
  `natural_wine_focus`, `cocktail_bar`, `bar_after_dinner`, `music_nights`,
  `dj`, `a_la_carte`, `short_menu`, `walk_ins`, `celebrations_welcome`,
  `celebration_touch`, and `room_size` when covers are stated. Every URL
  used goes in `site_source_urls` (separated by `|`), with
  `site_checked_on` and `site_checked_by`.
- **Editorial columns** (judgement by a named person, labelled as ours):
  `room_size` when not stated, `candlelit`, `warm_interior`, `noise`,
  `fireplace` when the site does not say, and `worth_the_journey_flag`.
  Fill `editorial_checked_on` and `editorial_checked_by`.
- **Vegetarian and vegan** (added 2026-12-04, a second pass after the
  first research): `fully_vegetarian`, `fully_vegan`, `vegetarian_menu`,
  `vegan_menu`, from the venue's own menu and site. `yes` for a menu only
  when it is a full vegetarian or vegan menu, not one dish; "can be
  adapted on request" goes in `notes`, not in the column.
- **Not a source:** aggregators, listicles, review sites, a page's meta
  description, or anyone's guess from photos. Instagram counts only for
  `music_nights` and `dj`, from the venue's own account.
- `certainty` = `confirmed` or `unclear`; anything unclear is explained in
  `notes` and held back from import.

## After the research

1. Review by the product owner.
2. A migration for `venue_features` and `venue_mood_overrides` (plan,
   "What a migration would need"), tested on a local replay, applied only
   on a yes.
3. Import, read back, log a QA id in `supabase/data/qa_issues.csv` and an
   entry in `docs/Architecture/Michelin_Database/CHANGELOG.md`.

## Research run, 2026-12-04

The site columns and the four vegetarian and vegan columns were filled from
each venue's own site, menus and PDFs (Firecrawl), in five batches and then
three, by research agents working to the rules above; every row carries its
URLs, `site_checked_by = claude-research` and a `Veg:` note. The merged file
was checked for allowed values, untouched prefilled columns and sources
behind every filled cell.

**What was found (of 65):** a feature for 63; short_menu 53, a_la_carte 40,
wine_list_size 22, bar_seating 18, max_group 17, celebrations_welcome 15,
walk_ins 13, sommelier 12, terrace 10, private_room 10, cocktail_bar 6,
natural_wine_focus 4, bar_after_dinner 4, room_size 3. **Never on a site:**
chefs_table, fireplace, music_nights, dj. Those, and so Cocktails & dance and
Cosy night, depend on the editorial pass and the venues themselves.

**Vegetarian and vegan:** no Selection restaurant is fully vegetarian or
vegan. A full vegetarian menu at Fyr, Hatsune (Shojin course), Vis aan de
Schelde, Wolf Atelier and Onglet. Explicitly none at Sushi Misaki and Umeno;
no vegan menu at Pikaar, Héroine, Jus & Pepper and Café de Klepel. Most
others have a few vegetarian dishes à la carte or "on request", which is
noted, not counted.

**Unclear, nothing filled:** Cávala (no site, QA-584) and Sushi Oodo (the
site has only contact details).

**For review (marked `Review:` or explained in notes):**
- Candeal `a_la_carte`: rests on a menu link to a Google Drive file that was not opened.
- Tewatashi Sushi `sommelier`: a sake sommelier; does it count for Wine first?
- Sushi Misaki `vegan_menu = no`: derived from its stated "no vegetarian menu".
- Omakase counters (Sushi Misaki, Tewatashi, Umeno) counted as `bar_seating`.
- `celebrations_welcome` for Toscanini, Wolf Atelier, Blossem and Toet rests on private hire pages naming birthdays.
- Near a size boundary: La Bulla and Dame aan de Kade (about 90 to 95 bottles, small), Bar Berta (about 105, medium), Toscanini (about 520, large).

**Menus only as images, worth a manual look:** Chez Hugo, Toet, Troef,
Bar Bet, Roze Gastro, Sala de Despiece, Camarat.

**Found on the way, for the catalogue (not changed):**
- Ofício (Lisbon) now presents itself as "Ofício, Wine & Dining Room", with a new concept and chef Maurício Varela.
- Petit Péché (Amsterdam) is seasonal: Amsterdam from November to April, a beach location in Zandvoort from May to September.
- Boon & de Koot (Amsterdam) says it has been open since May 2025 (an opening date to add).
- Sushi Misaki opens a second counter in Rotterdam on 10 December 2026.
- Closed over the holidays: Dynamit (21 Dec to 6 Jan 2027) and Remouillage (24 Dec to 6 Jan), for `restaurant_closures`.
- Bistro LOF's site still shows a 2024 Christmas block filled with placeholder text.

## Editorial pass (prepared 2026-12-04)

What no website states (room size where unknown, candlelit, warm interior,
fireplace, noise, worth the journey) is filled in by a named person:

- Sheet: "Concierge: editorial pass, Mantelier Selection" in Drive, Mantelier
  Marketing (https://docs.google.com/spreadsheets/d/1FCSlBHludusmQfCMVCQsQFFSecNo_H8MJAqbX_v6uOo),
  started from `editorial_pass_selection_20261204.csv` with what is already
  known and the moods each restaurant fits now.
- Guide, in Dutch, beside it: "Concierge: editorial pass, hoe in te vullen"
  (https://docs.google.com/document/d/1AfHT4D6bus_hDn7oGzlUU25vffSsiF7ivq3xwfjcLcY).
- `build_editorial_import.py <filled.csv>` turns the filled sheet into a
  guarded `prepared_editorial_features_<date>.sql`: only filled cells, the
  allowed values, a name, a date and how it is known (`bezoek` becomes source
  `editorial`, `venue` becomes source `venue`), never over a feature the
  venue's own site gave. Tested on a made-up copy: it refused a missing name
  and a wrong value, and skipped a cell the site already covered.
