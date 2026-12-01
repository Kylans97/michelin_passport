# FR hotel bios: starting values from each hotel's own website

Product owner, 2026-12-01: "En daarna graag Frankrijk", then "Hotels first
(221)". Same method, rules and table as the Benelux and German hotels
(`../benelux_hotel_bios/`, `../de_hotel_bios/`).

**Status: applied to production 2026-12-01** (product owner: "jaa laad ze"), one transaction with its checks passing. Read back: 1004 starting values in the table (800 before); 204 of the 221 open FR hotels show theirs through `venue_about_current` with `source = 'starting_value'`.

## Files

| File | What |
|---|---|
| `fr_hotel_bios.csv` | One row per open FR hotel (221): `hotel_code, country_code, name, bio, source_url, read_on, notes`. |
| `fr_hotel_bios_evidence.csv` | Per hotel, `fact \| page url \| original wording`, separated by ` \|\| `. |
| `fr_hotel_bios_load.sql` | Loads the 204 written bios in one transaction, with the hotel guards (code AND `country_code`, refuses an existing starting value, a sentence break dash or an award word including "key", exact count 204). |
| `build.py`, `research/` | The production list (`todo.csv`, read only 2026-12-01: 221 open FR hotels, all with a `website_url`, none with a starting value or submission), the brief and the six batches. `python3 -I build.py research` regenerates the files with the review edits. |

## How the bios were written

- Six agents read the 221 sites with curl. The brief for this run added:
  WebFetch only when curl is blocked, with the claims resting on it named
  in notes; no browser; at most four sentences. In the end no bio rests on
  WebFetch. A few sites that build their text in JavaScript (the two
  Cheval Blanc houses, Auberge La Fenière) were read from the content
  embedded in their own HTML.
- Review here: every bio scanned for dashes, award words, second person,
  dated or promotional wording and "palace" (the French Palace
  distinction), each hit read in context. Four edits, in their rows' notes:
  Maison Aribert's room count (the site gives nine and ten), Capelongue's
  chef (named on the site only in its awards list), Domaine de Primard's
  "more than 35 years ago", and Airelles Courchevel's "a palace in the
  snow". Not every bio was read line by line.
- Spot check: 12 random bios refetched; every name and number is on the
  pages read, apart from translations and curly apostrophes.
- Tested on a throwaway Postgres 17: 204 loaded, a decoy row with the same
  code in another country untouched, a rerun refused.

## Counts

204 written, 17 blank:

- **Site blocks automated reading (16):** Four Seasons George V, Megève and
  Cap-Ferrat, Le Meurice, Bvlgari Paris, L'Apogée Courchevel, Le Negresco,
  The Peninsula Paris, Château Saint-Martin, COMO Le Montrachet, SAX Paris,
  Shangri-La Paris, Hôtel du Cap-Eden-Roc, Le Bristol, Plaza Athénée, Ritz
  Paris. Each needs a look in a browser.
- **URL looks stale (1):** Hôtel du Palais (home page a thin shell, every
  inner page 404).

## Data findings for review (not acted on)

- **Restaurant or chef changes:** Les Prés d'Eugénie (Michel Guérard died
  in 2024; Hugo Souchet succeeds him; the restaurant keeps his name);
  Castigno (home page La Table, menu pages Maison Robert); Villa La Coste
  (Florent Pietravalle runs all dining); Royal Evian (Yohan Fatela, "a new
  chapter"); Fontevraud L'Ermitage (no chef named, simpler format);
  Anne de Bretagne (restaurant is La Table de Mathieu Guibert).
- **Names on the hotels' own sites:** Le Kaïla, Mas Les Eydins, Le Petit
  Nice Passedat, Le Prieuré-Baumanière, Hôtel Les Suites (catalogue Maison
  Bouvier - Les Suites), Manoir de Lan Kerellec.
- **Address:** Hotel des Berges (site 2 rue de Collonges, catalogue 4).
- **Site oddities:** Domaine de Biar's footer and spa pages carry a sister
  property's text (only Biar's own statements used); Moulin de l'Abbaye
  still shows an old curfew notice.
- **Seasonal closures** (not permanent) are noted per row.

## Findings followed up (2026-12-01, QA-603 to QA-606)

Product owner: "pak gelijk die bevindingen op". Each was checked; none
could be corrected on the evidence, so nothing in production changed.

- **Hotel des Berges (QA-603, open):** the BAN has both 2 and 4 rue de
  Collonges au Mont d'Or, about 90 m apart; the stored pin is at 4, the
  hotel page's footer says 2, which may be the Auberge de l'Ill's own
  address. Needs the hotel's word.
- **Hôtel du Palais (QA-604, open):** the stored site's inner pages all
  return 404; no other URL looked up.
- **Names (QA-605) and restaurants and chefs (QA-606), closed:** the
  catalogue follows MICHELIN and has no chef field; recorded for the 2027
  guide.
