# Research brief: German restaurants for the concierge (2026-12-04)

For research agents. Each batch file in `inputs/` lists restaurants (code,
name, city, country, website, stars, and whether hours or prices are still
missing). Read every restaurant's **own website** and its own subpages
(menu, about, contact, reservations, private dining, wine, bar, events, and
menu PDFs), and write five staging files for your batch in `staging/`,
named with your batch name (for example `features_de_3.csv`). Eight files: the five below, plus `deep_`, `arrivals_` and `bios_` (sections 6 to 8).

Background on the columns: `docs/Architecture/MOOD_SEARCH_PLAN.md` ("The
features to collect" and "Vegetarian and vegan") and
`supabase/data/enrichment/moods/README.md`.

## The rule that matters most

Never guess. A blank cell is unknown and is always correct. Write `yes` only
when the venue's own site clearly says it; `no` only when the site clearly
says the opposite. Absence of a mention is never `no`. If a site is down,
belongs to a different business, or does not match the name and city: fill
nothing for that restaurant, set certainty `unclear`, explain in notes.
Closures, moves and renames are valuable findings: note them.

Sources: the venue's own site, menus and PDFs only. Not aggregators, review
sites, Google, TripAdvisor, TheFork listing pages found by search,
listicles, or a page's meta description. Never search a booking platform for
a restaurant's name (name matching is forbidden in this project). Sites are
mostly in German, some in English: read them in their own language.

## 1. features_<batch>.csv (every restaurant)

Header:
`restaurant_code,name,country_code,terrace,bar_seating,chefs_table,private_room,max_group,sommelier,wine_list_size,natural_wine_focus,cocktail_bar,bar_after_dinner,music_nights,dj,a_la_carte,short_menu,walk_ins,celebrations_welcome,celebration_touch,room_size,fully_vegetarian,fully_vegan,vegetarian_menu,vegan_menu,vegetarian_on_request,site_source_urls,certainty,notes`

- yes/no columns: terrace, bar_seating, chefs_table, private_room,
  sommelier (a sommelier is named or part of the service), natural_wine_focus,
  cocktail_bar (a bar serving cocktails, not just a cocktail list),
  bar_after_dinner, dj, a_la_carte (`no` only if the site says set menus
  only), short_menu (yes when a menu of four courses or fewer, or à la carte,
  is offered; no when only 5+ course menus), walk_ins, celebrations_welcome
  (the site names birthdays, anniversaries or occasions),
  fully_vegetarian / fully_vegan (`no` when the menu clearly has meat or fish),
  vegetarian_menu / vegan_menu (a complete vegetarian or vegan menu, not a
  few dishes), vegetarian_on_request (the site says it adapts its menu for
  vegetarians).
- max_group: a number the site states.
- wine_list_size: small (under 100), medium, large (over 500), only if
  stated or countable on a published list.
- music_nights: days such as `Fri,Sat`, only a recurring night.
- celebration_touch: a few words from the site, e.g. "cake on request".
- room_size: intimate (about 30 seats or fewer), medium, large (over ~80),
  only when the site states seats or covers.
- site_source_urls: every URL used, separated by `|`.

## 2. hours_<batch>.csv (only rows with todo_hours = yes)

Header: `restaurant_code,name,weekday,slot,opens_at,closes_at,source_url,checked_on,certainty,notes`
ISO weekday (1 = Monday), slot 1 or 2 (lunch, then dinner), HH:MM 24h. One
row per open slot; closed days get no row. Only clock times: a site that
prints only a start time ("vanaf 18:00", "until late"), reservation slots,
or days without times gets one row with empty times and a note. Never
invent a closing time. Conflicting pages: empty times and a note.

## 3. prices_<batch>.csv (only rows with todo_prices = yes)

Header: `restaurant_code,name,kind,menu_name,amount,currency_on_page,courses,per_person,includes_drinks,price_basis,source_url,checked_on,certainty,notes`
kind: dinner_menu, lunch_menu, pairing, other. Full set or tasting menus and
pairings only, no à la carte dish prices. currency_on_page: the sign shown
(€ or EUR), or `none` when the page shows no sign (write `none`; whether a bare amount on a German menu is read as euros is the product owner's decision at review). courses, per_person (yes/no), includes_drinks (yes/no)
only when stated.

## 4. booking_<batch>.csv (every restaurant)

Header: `restaurant_code,name,booking_url,booking_platform,source_url,checked_on,certainty,notes`
The link the venue's own site gives for reserving. Platforms: own_site,
thefork, zenchef, resy, sevenrooms, opentable, tock, covermanager,
formitable, resengo, guestplan, tebi, tbls, other (name it in notes),
email_only, phone_only, walk_in_only. Where the site only embeds a widget,
booking_url is the venue's own page with the widget.

## 5. opened_<batch>.csv (only when the site states it)

Header: `restaurant_code,name,opened_on,precision,quote,source_url,checked_on,certainty,notes`
Only a row when the venue's own site states when it opened (or since when,
"sinds 2019"): YYYY-MM-DD with precision day, YYYY-MM-01 month, YYYY-01-01
year; quote the words. No press search needed.

## 6. deep_<batch>.csv (every restaurant, text only)

Header: `restaurant_code,name,feature,value,evidence_kind,evidence,source_url,checked_on,notes`

One row per fact the site **states in words**; `evidence_kind` is always
`text`, `evidence` the quote in the site's own language (max 200
characters). No photos in this round. Features and values, exactly as in
`supabase/data/enrichment/atmosphere/DEEP_READ_BRIEF.md`: sharing_plates
(yes), wine_by_glass (yes), dress_code (casual/smart/formal, only a stated
code), children_welcome (yes/no), dogs_welcome (yes/no), wheelchair_access
(yes/no), garden (yes, guests sit in a garden), view
(water/city/garden/countryside, stated), rooftop (yes), open_kitchen (yes,
stated), live_music (yes, recurring), has_rooms (yes, the venue itself
offers rooms), own_produce (yes, own garden, farm or estate),
dinner_minutes (a number: the stated length of the full menu, "ca. 3
Stunden" = 180). A restaurant with no such fact gets one row with
`feature` empty and a short reason.

## 7. arrivals_<batch>.csv (only rows with todo_hours = yes)

Header: `restaurant_code,name,weekday,slot,wording,first_time,last_time,quote,source_url,checked_on,certainty,notes`

For a site that gives **arrival or start times instead of opening hours**
("Ankunft zwischen 18:30 und 20:00 Uhr", "Menübeginn 19:00 Uhr", "Einlass
ab 18:00"): one row per weekday and slot. `wording`: `arrival` (a window
or a latest arrival) or `start` (a fixed start, "Beginn"). first_time and
last_time HH:MM; for a single fixed time last_time equals first_time; for
"ab 19:00" with no end, last_time empty. Quote the words. Only days the
site says the restaurant is open. A restaurant that has proper opening
hours goes in hours_ and not here.

## 8. bios_<batch>.csv (only rows with todo_bio = yes)

Header: `restaurant_code,name,country_code,about_text,source_url,read_on,certainty,notes`

Two or three plain English sentences, 40 to 90 words, from the venue's own
site only: what kind of restaurant it is and where, how the menu works
(set menu, courses, à la carte, lunch and dinner), and two or three dishes
or products named on the current menu. No praise, no adjectives the site
does not support, no stars or awards, no chef's biography beyond a name,
no dashes as sentence breaks, nothing invented. When the site gives too
little, leave about_text empty, certainty `unclear`, and say why. read_on =
2026-12-04.

## Common rules

checked_on = 2026-12-04. certainty = confirmed or unclear (unclear rows are
held back). No dashes as sentence breaks in notes. Write files with Python's
csv module. Touch no other file, no database, no git. Use Firecrawl
(`mcp__96dda6b8-bcb1-4180-9041-bda026f1cbaa__firecrawl_scrape`, formats
["markdown","links"], an `objective` is required; load it with ToolSearch
"select:mcp__96dda6b8-bcb1-4180-9041-bda026f1cbaa__firecrawl_scrape"). Homepage
plus at most five relevant subpages per restaurant (menu, about, practical
info or FAQ, reservations, wine), menu PDFs included. If Firecrawl reports that
credits ran out, stop, write what you have, and say so in your report.

## Report back (short)

Counts per file (rows, restaurants, unclear), booking platforms seen,
closures, moves, renames, and anything that did not fit the rules.
