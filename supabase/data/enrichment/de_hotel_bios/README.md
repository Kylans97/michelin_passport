# DE hotel bios: starting values from each hotel's own website

Product owner, 2026-11-30: "Yes, Germany's hotels" (after the Benelux hotels,
`../benelux_hotel_bios/`). Paused the same day ("pauze this please until we
get more tokens") and resumed on 2026-12-01 ("kan je hiermee doorgaan?").
Same method, rules and table as the Benelux hotels.

**Status: applied to production 2026-12-01** (product owner: "Yes, load them"), one transaction with its checks passing. Read back: 798 starting values in the table (667 before); 131 of the 142 open DE hotels show theirs through `venue_about_current` with `source = 'starting_value'`.

## Files

| File | What |
|---|---|
| `de_hotel_bios.csv` | One row per open DE hotel (142): `hotel_code, country_code, name, bio, source_url, read_on, notes`. |
| `de_hotel_bios_evidence.csv` | Per hotel, `fact \| page url \| original wording`, separated by ` \|\| `. |
| `de_hotel_bios_load.sql` | Loads the 131 written bios in one transaction, with the hotel guards (code AND `country_code`, refuses an existing starting value, a sentence break dash or an award word including "key", exact count 131). |
| `build.py`, `research/` | The production list (`todo.csv`, read only, rechecked on 2026-12-01: still no DE hotel with a starting value or submission), the brief, the four batches and their output. `python3 -I build.py research` regenerates the files with the review edits and withdrawals. |

## How the bios were written

- Four agents read the 134 hotel sites with curl under the hotel brief.
  The run stopped on 2026-11-30 left fetched pages and some drafts; the
  resumed agents reused them, reading each draft before keeping it.
- Two sites refusing curl (Rocco Forte The Charles Hotel, Bayerischer Hof)
  were read by an agent in the app's browser pane; on bayerischerhof.de it
  chose "only necessary cookies". Noted in both rows.
- Review here: every bio scanned for dashes, award words, second person
  and dated or promotional wording, each hit read in context (all fine:
  "now" and "today" contrast past and present). One bio withdrawn: RIVA
  (`hotel_179`) rested on a summarising fetch whose quotes were not checked
  against the page. Not every bio was read line by line.
- Spot check: 12 random bios refetched; every name and number is on the
  pages read, apart from translations and possessives.
- Tested on a throwaway Postgres 17: 131 loaded, a decoy row with the same
  code in another country untouched, a rerun refused.

## Counts

131 written, 11 blank:

- **No `website_url` (8):** Andaz Munich Schwabinger Tor, Brenners
  Park-Hotel & Spa, Waldorf Astoria Berlin, Weissenhaus, Das König Ludwig,
  Hotel Gut Immenhof, Hotel VILLINO, Wald & Schlosshotel Friedrichsruhe.
- **Site blocks automated reading (2):** JW Marriott Frankfurt and
  Koenigshof Munich (marriott.com, 403).
- **Withdrawn on review (1):** RIVA.

## Data findings for review (not acted on)

- **Links to check:** Ritz-Carlton Wolfsburg (`hotel_256`) is linked to Aqua
  (closed, `rest_0186`); its site's fine dining restaurant is Terra.
  Strandhotel Fischland: the site says Ostseelounge belongs to the sister
  Strandhotel Dünenmeer, not to Fischland. Diepeschrather Mühle
  (`hotel_2795`) and Seehotel Überfahrt (`hotel_28`) have no link to their
  own restaurants Schote and Restaurant Überfahrt; Diepeschrather Mühle's
  `website_url` is the Schote page.
- **Names:** Kronelamm's restaurant is now WEIT. im Kronelamm (QA-599);
  Der Öschberghof joined Severin's on 1 July 2026 (Severin*s Resort & Spa
  Öschberghof); Gut Steinbach is leased to Die Vorreiter AG since early
  2026.
- **Addresses:** Hotel Oswald (site "Am Patzl 2", catalogue "Am Platzl 2");
  Blaue Burg Falkenstein (site postcode 87459, catalogue 87629); Villa
  Sonnenhof is in Bayerisch Gmain (catalogue city Bad Reichenhall); Bachmair
  Weissach in Kreuth (catalogue Rottach-Egern); hotel_253 in Radebeul
  (catalogue Dresden); two Sylt hotels in Hörnum and Keitum.
