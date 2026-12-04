# Venue features for mood search: research template

Pilot for `docs/Architecture/MOOD_SEARCH_PLAN.md`. Written 2026-12-04.
**Nothing here has been researched or imported.** No table exists yet for
these features; this is the worksheet the research fills in, for review
before any migration.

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
