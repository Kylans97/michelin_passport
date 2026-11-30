# NL restaurant bios: starting values from each restaurant's own website

Product owner, 2026-11-29: "starting with the Netherlands, can we write a
short bio on all the restaurants using text from their own website? When
restaurants claim their page they can change it."

**Status: applied to production 2026-11-29.** Migration `20261102110000`, then `nl_restaurant_bios_load.sql` (124) and `selection_restaurant_bios_load.sql` (12): 136 starting values; `selection_restaurant_bios_2_load.sql` (3) and `selection_restaurant_bios_3_load.sql` (13): 152; `selection_restaurant_bios_4_load.sql` (4): 156; `selection_restaurant_bios_5_load.sql` (6, 2026-11-30): 162. Each on the product owner's go; see `docs/Plannnig/CHANGELOG.md`.

## Files

| File | What |
|---|---|
| `nl_restaurant_bios.csv` | One row per NL restaurant in production (144): `restaurant_code, name, bio, source_url, read_on, notes`. `source_url` lists every page read, space separated. Blank `bio` means not written; `notes` says why. |
| `nl_restaurant_bios_evidence.csv` | Per restaurant, the facts each bio rests on, as `fact \| page url \| original wording`, separated by ` \|\| `, so every claim can be checked against the site. |
| `nl_restaurant_bios_load.sql` | Loads the 124 written bios into `venue_about_starting_values` in one transaction, resolving on `restaurant_code` + `country_code = 'NL'` (never on name). It refuses to write if any code doesn't resolve to exactly one NL restaurant, if any of them already has a starting value, if any bio has a sentence break dash or an award word, or if the loaded count isn't 124. |
| `selection_restaurant_bios.csv`, `_evidence.csv`, `_load.sql` | The Mantelier Selection restaurants not in the NL file (12: three outside NL and nine Amsterdam additions), with the same columns plus `country_code`. The load resolves each row on `restaurant_code` and its own `country_code`, with the same guards. See "Mantelier Selection" below. |
| `selection_restaurant_bios_2.csv`, `_evidence.csv`, `_load.sql` | Three Selection restaurants added after the first loads went live: InVINcible (Antwerp), Boon & de Koot and Wolf Atelier (Amsterdam). Same columns and the same guards, expected count 3. |
| `selection_restaurant_bios_3.csv`, `_evidence.csv`, `_load.sql` | Sixteen Selection restaurants added later on 2026-11-29 (rest_4240 to rest_4255, Lisbon, Madrid, Andalusia, Valencia, Amsterdam): 13 written, 3 blank. Same guards, expected count 13. |
| `selection_restaurant_bios_4.csv`, `_evidence.csv`, `_load.sql` | Sushi Misaki, Tewatashi Sushi (Amsterdam), Bar Berta and Louise Petit (Rotterdam), added on 2026-11-29: all 4 written. Same guards, expected count 4. |
| `selection_restaurant_bios_5.csv`, `_load.sql` | Album, Bar Bordell, Veranda (Antwerp), Blossem (Breda), Pikaar (Riethoven), Roze Gastro (Oslo), added on 2026-11-30: all 6 written from the research in `../editorial_selection/candidates_20261130.csv` (sources in each row's notes). Same guards, expected count 6. |
| `../../../migrations/20261102110000_add_venue_about_starting_values.sql` | The table and the updated `venue_about_current` view. It must be applied before either load. |

## Where the text lives (the design)

There was no place for a bio written by us. `venue_about_submissions` holds
the venue's own text, `venue_about_current` resolves the latest approved one,
and `restaurants_full` has no about column. The migration adds
`venue_about_starting_values (venue_type, venue_id, about_text, source_url,
read_on)`. Only `service_role` writes to it; `anon` and `authenticated` can
read it under RLS. `venue_about_current` keeps its four columns and adds
`source` (`'venue'` or `'starting_value'`). The venue's latest approved text
always wins, and ours shows only while the venue has none. Shipped builds
read `about_text` from that view, so the bios appear with no app change. A
manager's About editor prefills from the same view, so it opens on our text,
ready to replace. Approving a venue's submission never deletes our row; the
row just stops being shown.

## How the bios were written (2026-11-29)

- Production read only: 144 NL restaurants (`michelin_star` and
  `editorial_selection`), 141 with a `website_url`, none with an about
  submission of any status.
- Each restaurant's own site was read: the home page plus at most a few
  about, chef or restaurant pages on the same site. For a restaurant inside
  a hotel, that was the hotel's page about the restaurant. No third party
  sources were used.
- Each bio is in English, two to four sentences, in our own words from facts
  on the site. It names chefs only where the site does, never mentions
  awards, uses no dash as a sentence break (ordinary hyphenated words are fine; the
  product owner clarified this the same day, and the first draft's
  avoided hyphens were put back, for example walk-in and 17th-century), and leaves out prices, hours and
  anything time limited.
- Review pass: all 124 bios were read. Accents dropped by the drafting step
  were restored (André, Geneviève, Juliën, Huwaë, Joëlle, Persévérance, Céu,
  Dão). Phrasing that would go out of date was removed ("28 years",
  "almost forty years", "some forty years ago", "now"). Umeno was cut to
  four sentences. Each change is recorded in that row's `notes`.
- Spot check: 16 bios (10 from the two batches read through an extraction
  tool rather than raw HTML) were refetched with curl. Every proper name
  and number in them appears on the pages read, apart from spelling
  variants (Château, Noordzee, Nationaal). Key claims in six of them (Flore,
  De Librije, Ciel Bleu, Petit Péché, Kaatje bij de Sluis, Restaurant 1857)
  were matched to the site's own wording.

## Counts

124 written, 20 blank:

- **No `website_url` (3):** Demain, Sense, Graphite by Peter Gast.
- **Closed or closing (3):** The White Room by Jacob Jan Boerma ("officially
  closed"), Noor ("The Final Chapter", last tables up to 9 December), Ron
  Gastrobar (closing mid February 2027).
- **Moving or changing hands (3):** Sabero (moves to Eindhoven on
  1 February 2027), Restaurant Calva (site announces a new location at
  Markt 53, Nootdorp; a draft bio is in `notes`), 't Lansink (farewell note
  from Lars van Galen, operation passes to new owners "per 1 januari", year
  not given).
- **Site down (2):** Vista (connection refused), De Groene Lantaarn (agency
  maintenance page).
- **Site has nothing usable (8):** Bistro de la Mer, Restaurant 212,
  Brut172 (JavaScript only), Studio, Spectrum, Rozewied, Troef, Sushi Oodo.
- **Site not confirmed as this restaurant (1):** Remouillage. The catalogue
  URL is `cafe.remouillage.com`, which gives no city, address or chef.

## Data findings for review (not acted on)

These came up while reading the sites. None was changed. Each is a catalogue
question for the Michelin_Database changelog and `qa_issues.csv`, so each
needs a human decision.

- **Closures:** The White Room by Jacob Jan Boerma (closed), Noor (closing
  December 2026), Ron Gastrobar (closing February 2027).
- **Da Vinci (rest_0029):** its own /over-da-vinci/ page says it held its star
  "van 1999 tot oktober 2026". Check against the 2027 edition.
- **Addresses to check:** Restaurant Calva (new location on the Markt,
  Nootdorp), Daalder (back at Lindengracht 90), Versaen (moves to Marktstraat
  14, Hotel de Keurvorst, mid February 2027), Sabero (to Eindhoven, February
  2027), Petit Péché (Amsterdam from November to April, Zandvoort from May to
  September).
- **City as stored vs site:** Herberg Onder de Linden is in Aduard (stored
  as Groningen); Apicius is in Bakkum (stored as Castricum, of which Bakkum
  is part).
- **Website to check:** Remouillage (`cafe.remouillage.com`).

## Mantelier Selection (added the same day)

Product owner, 2026-11-29: "zorg je er gelijk voor dat alle restaurants die
in de mantelier selection staan ook een korte toelichting krijgen wanneer je
dat van de website kan afhalen?"

Production read only: 18 restaurants with a current `editorial_selections`
row (`removed_on is null`). The same method and rules apply.

- **15 in NL**, already in `nl_restaurant_bios.csv`: 12 with a bio; 3 blank
  (Troef and Sushi Oodo have nothing usable on their sites, and Remouillage's
  site isn't confirmed as this restaurant).
- **3 outside NL**, in `selection_restaurant_bios.csv`, all written:
  - Candeal (Marbella, rest_4216).
  - Chez Hugo (Seillans, rest_4226). The site says the chef trained in
    "restaurants étoilés"; the bio says "fine dining kitchens" to keep
    awards out.
  - Ofício (Lisbon, rest_4225). It was read from its page on the site of
    Paradigma, the group that runs it, which is the catalogue's own URL.

- **9 Amsterdam additions**, inserted into production later on 2026-11-29
  (product owner: "Yes, add all nine"), all written and in the same file:
  Parea, Kai, Toscanini, Kaagman & Kortekaas, Café de Klepel, Restobar
  Massalia, Élan, Roux and Enoteca Capri (rest_4228 to rest_4236). Parea's
  and Kai's sites are a single page each, so their bios stay short. Élan's
  site gives first names only. Roux's site names Sebastiano Guglielmucci as
  one of its two chefs, while Élan's names a Sebastiano among its founders,
  so the Roux kitchen may have changed and is worth confirming. Sushi Oodo
  (rest_4227), added earlier the same day, is in the NL file and is blank
  because its site has no text.

Each of these bios was checked against the page text while it was written.
Both loads were run one after the other on a stub database: 124 plus 12,
no clash.

### Three more, after the first loads went live

InVINcible (rest_4237, Antwerp), Boon & de Koot (rest_4238) and Wolf
Atelier (rest_4239), inserted into the Selection on 2026-11-29, all written,
in `selection_restaurant_bios_2.csv`. InVINcible's site is a single page, so
its bio is two sentences; the page also shows a guide score and a wine list
award, which are left out. Boon & de Koot's catalogue URL is the group
overview page (Zoldering, Boon & de Koot, Lof); the bio comes from the
restaurant's own page at `/boonendekoot`. Production was checked read only
first: no starting value or submission for any of the three. On a stub the
three earlier and new loads ran in order (124, 12, 3) and a rerun of the
new one was refused.

### Sixteen more (rest_4240 to rest_4255)

Product owner, 2026-11-29: "En kan je voor alle ook een bio schrijven?".
Production was checked read-only first: all sixteen in the Selection, none
with a starting value or submission. Sites were read with curl, by two
agents under the same rules, and every bio was reviewed here.

- **Written (13):** Skizzo, Familjen, Da Noi and Bono Lisboa (Lisbon);
  Gioia and Tramo (Madrid); La Bulla Gastrobar (Estepona); La Perla
  (Benalmádena, its address confirmed as the old village); Dynamit
  (Málaga); Haku, Karak and Xanglot (Valencia); Fyr (Amsterdam).
- **Blank (3):** Fismuler (its Madrid page has only a tagline, hours and
  the address), Sala de Despiece (the site's text is only addresses and
  hours across several venues; nothing describes the original at Alonso
  Cano 28 on its own), Cávala (no website in the catalogue).
- **Worth a look:** Karak's bio is two sentences from a site with no
  about page, and the site never calls Rakel Cernicharo the chef, so the
  bio doesn't either. Tramo's and Xanglot's sites list awards (Tramo a
  Green Star), all left out. Reviewer edits: Da Noi's site says the name
  means "from us" but not that it is Italian, so "Italian for" was taken
  out; Gioia's first sentence was untangled. Gioia's "joy and jewel" and La
  Bulla's lunch in the sun were checked against the live pages.
- The load ran on a stub before and after the three-bio file, in either
  order, and refused a rerun; a decoy row with the same code in another
  country was not touched.

### Four more (rest_4256 to rest_4259)

Sushi Misaki and Tewatashi Sushi (Amsterdam), Bar Berta and Louise Petit
(Rotterdam), all written. Production was checked read-only first: all four
in the Selection, none with a starting value or submission. Sushi Misaki's
announced second counter in Rotterdam is left out as time-sensitive. Bar
Berta's site also covers its sister Bistro Eddie; only the Bar Berta page
was used. Louise Petit's site is thin, so its bio is two sentences. Tested
on a stub: 4 loaded, a rerun refused.

## Needs the product owner's go-ahead

1. Run `selection_restaurant_bios_4_load.sql` against production.
2. Whether a bio from our own reading may show with no label. The app shows
   it under the same "ABOUT" heading as a venue's own text.
