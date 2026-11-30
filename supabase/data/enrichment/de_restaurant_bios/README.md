# DE restaurant bios: starting values from each restaurant's own website

Product owner, 2026-11-30: "En ga daarna door met Duitsland", after Belgium
and Luxembourg (`../be_lu_restaurant_bios/`). Same method, rules and table
(`venue_about_starting_values`, shown through `venue_about_current` until a
venue's own approved text takes over).

**Status: applied to production 2026-11-30** (product owner: "Yes, load them"), `de_restaurant_bios_load.sql` in one transaction with its checks passing. Read back: 608 starting values in the table (293 before); 315 of the 340 open DE restaurants show theirs through `venue_about_current` with `source = 'starting_value'`. See `docs/Plannnig/CHANGELOG.md`.

## Files

| File | What |
|---|---|
| `de_restaurant_bios.csv` | One row per open DE restaurant without a starting value (340): `restaurant_code, country_code, name, bio, source_url, read_on, notes`. Blank `bio` means not written; `notes` says why. |
| `de_restaurant_bios_evidence.csv` | Per restaurant, `fact \| page url \| original wording`, separated by ` \|\| `. |
| `de_restaurant_bios_load.sql` | Loads the 315 written bios in one transaction, with the NL and BE/LU guards (code AND `country_code = 'DE'`, refuses an existing starting value, a sentence break dash or an award word, exact count 315). |
| `build.py`, `research/` | As in the BE/LU folder: the production list (`todo.csv`, read only) and the eight research batches; `python3 -I build.py research` regenerates the files above with the review edits. |

## Scope (production, read only, 2026-11-30)

341 DE restaurants: 340 open (all `michelin_star`), 1 permanently closed.
None had a starting value or an about submission. 338 have a `website_url`.

## How the bios were written

- Eight agents read the 338 sites in parallel with curl under one brief:
  the restaurant's own site only (for a hotel restaurant, the hotel's page
  about it), no third party sources, no searching for another site, no
  getting round bot checks.
- English, two to four sentences, from facts on the site; names only where
  the site gives them (first names only where that is all it gives); no
  awards, prices, hours, holiday dates or time limited news; no sentence
  break dash; never "kitchens" for venues.
- Review here: every bio scanned for dashes, award words, second person,
  "kitchens" and dated words ("now", "currently", "recently", a year from
  2026 on), each hit read in context; the bios the agents flagged as
  inferences or thin were read in full. Two edits, in their rows' notes:
  Söl'ring Hof names no head chef (the site names two different people as
  head chef), and LA VIE's "plant-based" became "a menu called Botanical".
  Not every bio was read line by line, unlike the NL and BE/LU sets.
- Spot check: 15 random bios refetched; every name and number in them is
  on the pages read, apart from translations (Munich, Zurich, Heligoland,
  Lake), Jae's curly apostrophe and Eichhalde, read from its own About PDF.
- Tested on a throwaway Postgres 17: 315 loaded, a decoy row with the same
  code in another country untouched, a rerun refused.

## Counts

315 written, 25 blank:

- **No `website_url` (2):** bianc, Courtier.
- **Site blocks automated reading (6, needs a look in a browser):** Ophelia
  (JavaScript challenge), Atelier (Cloudflare; the URL is also the
  Bayerischer Hof's home page), Eckert (HTTP 429), KUNO 1408 and La
  Boucherie (Cloudflare 403), LECH-LINE (Wordfence 503).
- **Site has nothing to write from (6):** HAEBEL (under construction),
  halbedel's Gasthaus (images only), Hupperts, Kulmeck by Tom Wickboldt,
  Seven Swans, Im Schiffchen (its URL redirects to a Facebook page).
- **Site unreachable (1):** Nagaya (certificate for another domain, then 503).
- **Closing, closed, moved or changed (10):** Laudensacks (hotel closed
  11 October 2026, restaurant open until 31 December 2026), pars (last
  evening 20 December 2026), Le Moissonnier Bistro (regular restaurant
  ended, Friday evenings only), Mountain Hub Gourmet (temporarily closed,
  head chef left), OX (water damage, pop-up only), elements ("bis auf
  Weiteres geschlossen", possibly a stale notice), Ente (moved from Kloster
  Eberbach back to Wiesbaden, Webergasse 8), Esszimmer im Oberschwäbischen
  Hof (merging with the Lazarus Stube into one new restaurant), Berlins
  Krone (renamed WEIT. im Kronelamm from 25 November 2026, new dining
  room), Schwarz Gourmet (only theme menus from 9 January 2027).

## Data findings for review (not acted on)

From the sites, quoted in each row's `notes`. Catalogue questions for the
Michelin_Database changelog and `qa_issues.csv`; none was changed.

- **Status:** the ten in the last group above.
- **Status worth a check, bio written:** Nose & Belly (undated "kleine
  Schaffenspause" notice), Lamm Rosswag (new, smaller concept),
  BODENDORF'S (closed 6 October to 26 December 2026, seasonal).
- **Name:** Meisenheimer Hof's fine dining restaurant is now La Mésange;
  HOCHZWEI writes "HOCH ZWEI"; bi:braud writes "bibraud"; BjörnsOx
  "BjoernsOx"; Schiller's Manufaktur adds "& Brasserie"; Tantris covers two
  restaurants (Restaurant Tantris and Tantris DNA), so which one this row
  means is worth confirming.
- **Chef changes:** GOLVET (Nicholas Hahn), Hugos (Johannes Gehrich, end
  2025), midi (Marcus Langer, September 2026), Restaurant Karner (Hannes
  Fussel), BOK (Johannes Kemper, July 2026), Atlantic Restaurant (Fokke
  Mick), Dobler's (Eric Schumacher; Dobler retired spring 2025), La Vallée
  Verte (Alexander Mayer, June 2025, and moved within Schloss Hohenhaus),
  Shiraz (new location and chef in 2025).
- **Addresses to check:** Admiral (site Leistadter Straße 10, catalogue 6),
  Schote (site Diepeschrath 4, catalogue Diepeschrather Weg 80; moved from
  Essen in 2025), Dobler's (postcode 68165 on the site, 68159 stored), Die
  Brasserie (Landauer Straße 103-105), Ich weiß ein Haus am See (Paradiesweg
  3, 18292 Kuchelmiß), Traube (Blansingen) and Winzerhof Stahl (Auernhofen)
  are villages of the stored cities.
- **Hotel restaurants with no `property_name` and no link:** bi:braud
  (Hotel Maison Meissner), Das Grace (Hotel Das James), DiVa (Hotel Gran
  BelVeder). Each needs the hotel scope rules applied before anything is
  stored.
- **Website URLs:** dead catalogue URLs with a live page on the same site:
  GLORIE, DiVa (`/bar-restaurants.html`), Ontra's Gourmetstube
  (`/gourmetstube`), Laudensacks (`/kulinarik/gourmetrestaurant/`);
  Goldener Anker's URL is the chef's personal site, which points to
  goldeneranker.info; many catalogue URLs are hotel home pages or redirect
  (listed in the notes). Mod by Sven Nöthel's home page carries injected
  casino spam, so the site looks compromised.

## Findings followed up (2026-11-30, QA-595 to QA-602)

Product owner: "Yes, follow them up". Each finding was checked against
production, the venue's site and its MICHELIN page; addresses against
OpenStreetMap.

- **To correct, in `prepared_catalogue_fixes.sql` (applied
  2026-11-30, product owner: "Yes, apply them"; read back):** hotel links for Das Grace (Das James) and the dune (The
  Florentin), both hotels already in `hotels` (QA-595); `property_name`
  for bi:braud (Hotel Maison Meissner) and DiVa (Hotel Gran BelVeder),
  hotels not in `hotels` (QA-596); Dobler's postcode 68165 (QA-597);
  seven website URLs, four of them dead (QA-598). Every statement is
  guarded by the value stored that day; each guard was checked read only
  to match exactly one row.
- **For the product owner (QA-599):** Im Schiffchen (MICHELIN: "Restaurant
  closed."), Mountain Hub Gourmet (MICHELIN page gone, site: temporarily
  closed) and Berlins Krone (MICHELIN page gone, renamed WEIT. im
  Kronelamm). Im Schiffchen marked `permanently_closed` the same day (product owner: "Yes, mark it closed"; `prepared_im_schiffchen_closed.sql`, applied and read back); the other two stay as they are until decided.
- **To recheck later (QA-600):** pars, Laudensacks, Schwarz Gourmet, Ente
  (moving back to Wiesbaden), Esszimmer, Le Moissonnier, OX, elements, Nose
  & Belly, Nagaya.
- **Not changed (QA-601, QA-602):** the address and name differences all
  match MICHELIN (Admiral's house number open); chef changes have no field.
