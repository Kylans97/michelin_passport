# Opening hours research brief

You are collecting the regular weekly opening hours of high-end restaurants for a
reviewable staging file. Nothing you write goes to a database; a human reviews it.
Today is 2026-12-02.

## The one rule
Never guess. A blank is correct; a plausible wrong value is not. If a source does
not state a time, do not infer it from another day, from "typical" hours, or from a
booking widget's first/last slot. Do not convert "dinner from 18:30" into a closing
time. Leave it blank and say why.

## Sources, in order
1. The venue's own website (website_url in your input; if blank or dead, find the
   official site by web search and record it — confirm it is the same venue by
   address/city, never by name alone; chains and same-named venues exist).
   Look at the homepage footer, "contact", "reserveren/reservations", "openingstijden",
   "info", "visit", "horarios", "horários", "practical information" pages.
   Check the language variants if the English page has no hours.
2. Google only as a cross-check. You may use web search result snippets / Google
   business info if visible. Record whether it agrees. If the venue's site gives
   no hours and only Google does, you may record Google's hours with certainty
   "low" and source_type "google" — never "high".
3. MICHELIN guide page (guide.michelin.com) may list hours: treat like Google
   (secondary, cross-check only, certainty at most "medium" when it is the only source).

## Target shape (what the database can hold)
Per weekday: closed, or one or two ranges HH:MM-HH:MM (24h), e.g. lunch and dinner.
A range past midnight is allowed (18:00-01:00) only as the day's last range.
Every range needs BOTH an opening and a closing time.
- If the site gives only a start time (e.g. "dinner from 19:00", "one seating at 19:30"),
  that day cannot be stored: leave the day blank, status "unclear", note it.
- If the site states "kitchen closes 21:30" but no closing time, the closing time is
  unknown: blank + note. If it gives both opening and closing hours, use those
  (not kitchen times); note kitchen times in notes if given.
- If hours are seasonal, record the schedule valid for December 2026 / winter and
  note the seasonality; certainty medium unless the site clearly dates it.
- If the site lists annual closing dates (holidays, Christmas weeks), copy them into
  closures_noted (YYYY-MM-DD..YYYY-MM-DD; ...). Do not let them change the weekly hours.

## Status values (column `finding`)
- `found`: all seven days known (each either ranges or closed).
- `unclear`: hours published but at least one day can't be expressed (missing
  closing time, contradictory sources, partial week, "by appointment", etc.).
- `no_hours_published`: site reachable, no hours anywhere; Google also nothing usable.
- `closed`: evidence the restaurant has closed permanently (say what evidence).
- `renamed`: evidence it now trades under another name or concept (say what).
- `moved`: evidence it moved to another address.
- `site_unreachable`: official site down and no other usable source.
- `skipped_closed_in_db`: input status is permanently_closed — do not research, just output the row.
Partial evidence counts: if Google says "Permanently closed" but the site is live
with bookings, say so in notes and keep it `unclear` rather than `closed`.

## Output
Write a CSV (UTF-8, comma, RFC-4180 quoting) to the path given in your task, one row
per input row, same order, with exactly these columns:

restaurant_code,country_code,name,finding,mon,tue,wed,thu,fri,sat,sun,source_url,source_type,certainty,google_cross_check,closures_noted,notes

- Copy restaurant_code, country_code, name from input unchanged.
- Day columns: `closed`, or `HH:MM-HH:MM`, or `HH:MM-HH:MM|HH:MM-HH:MM`, or blank (unknown).
- source_url: the exact page the hours came from.
- source_type: venue_site | google | michelin | other.
- certainty: high (venue's own site, unambiguous, all days) | medium | low.
- google_cross_check: agrees | differs (say how in notes) | not_checked | no_google_hours.
- notes: short, factual; quote the site's wording for anything ambiguous.
Use Python's csv module to write the file so quoting is right.

When done, reply with only: counts per `finding`, and a list of codes whose row
needs a human look most (differs, closed, renamed, moved), one line each.
