# BE and LU restaurant bios: starting values from each restaurant's own website

After the Netherlands (`../nl_restaurant_bios/`), the product owner asked for
Belgium and Luxembourg. Same method, same rules, same table
(`venue_about_starting_values`, migration `20261102110000`, shown through
`venue_about_current` until a venue's own approved text takes over).

**Status: applied to production 2026-11-30** (product owner: "Yes, load them"). `be_restaurant_bios_load.sql` (119) then `lu_restaurant_bios_load.sql` (12), each one transaction with its checks passing. Read back: 293 starting values in the table (162 before); open BE restaurants with one 123 of 137, LU 12 of 12, all shown through `venue_about_current` with `source = 'starting_value'`. See `docs/Plannnig/CHANGELOG.md`.

## Files

| File | What |
|---|---|
| `be_lu_restaurant_bios.csv` | One row per open BE or LU restaurant that had no starting value (145): `restaurant_code, country_code, name, bio, source_url, read_on, notes`. `source_url` lists every page read, space separated. Blank `bio` means not written; `notes` says why. Review edits are recorded in `notes`. |
| `be_lu_restaurant_bios_evidence.csv` | Per restaurant, the facts each bio rests on, as `fact \| page url \| original wording`, separated by ` \|\| `. |
| `be_restaurant_bios_load.sql` | Loads the 119 written BE bios in one transaction. |
| `lu_restaurant_bios_load.sql` | Loads the 12 written LU bios in one transaction. |
| `build.py` | Generates the four files above from `research/`, applying the review edits. `python3 -I build.py research` |
| `research/` | `todo.csv` (the production list, read only) and the five research batches as the reading agents wrote them. |

Both loads have the NL guards: each row resolves on `restaurant_code` AND its
own `country_code`, never on name; the transaction stops without writing if
any code does not resolve to exactly one restaurant, if any of them already
has a starting value, if a bio has a sentence break dash (en or em dash, or a
spaced hyphen) or an award word, or if the loaded count is not exactly 119
(BE) or 12 (LU). Only the first `source_url` goes into the table, as in the
NL loads; the full list stays in the CSV.

## Scope (production, read only, 2026-11-30)

Open restaurants in BE and LU: 137 BE `michelin_star`, 4 BE
`editorial_selection` (all four already with a starting value: InVINcible,
Album, Bar Bordell, Veranda) and 12 LU `michelin_star`. None had an about
submission of any status. So 145 to do: 133 BE, 12 LU.

## How the bios were written

- The 137 with a `website_url` were read by five agents in parallel, with
  curl, under one brief: the restaurant's own site only (home plus a few
  about, chef or restaurant pages; for a restaurant inside a hotel, the
  hotel's page about it), no third party sources, no searching for another
  site when the catalogue URL failed.
- English, two to four sentences, in our own words from facts on the site.
  Chefs named only where the site names them, accents kept. No awards or
  guides (many sites list them; each is noted per row), no prices, hours,
  holiday dates or time limited news, no sentence break dash, never
  "kitchens" for venues.
- Review pass here: all 131 bios read. Eight edits, each in its row's
  `notes`: dated wording removed (Slagmolen and De Mijlpaal "now", Da
  Mimmo "more than 25 years ago", Le Roannay "almost century-old", Le
  Chalet de la Forêt "more natural light" after its reopening), Bar Bulot's
  parking line dropped, Guillou Campagne's last sentence untangled, Fields
  no longer starting with a lower case letter.
- Spot check: ten bios (Zilte, Hof van Cleve, Misera, Comme chez Soi,
  humus x hortense, Zur Post, Ryôdô, Le Lys, Maison Marit, Komaf) refetched
  here; every name and number checked appears on the pages read. Zilte's
  page is built by JavaScript, so its Gitte and Aaron Moeraert were
  confirmed on the rendered English and Dutch pages.
- Three sites deliver their text by JavaScript and were read from the
  same site's own script or fragment files: Modest, Fleur de Lin, De
  Zuidkant.
- Tested on a throwaway Postgres 17 with stub tables: BE 119 and LU 12
  loaded, a decoy NL row with a BE code untouched, a rerun refused, a bio
  with an inserted em dash refused.

## Counts

131 written (119 BE, 12 LU), 14 blank (all BE):

- **No `website_url` (8):** La Durée, Ralf Berendsen, Benoit en Bernard
  Dewitte, Mémoire, La Paix, Table d'Amis, Aurum by Gary Kirchens, La
  Table de Manon.
- **Site has nothing to write from (4):** Sense (Waasmunster; practical
  info, menu, awards and job ads only), Zet'Joe by Geert Van Hecke (one
  line welcome and menus), Ogst (one page, menu and hours), Philippe
  Meyers (menus; its general page is unedited template text).
- **Site is a placeholder (1):** Héliport Brasserie ("Notre site est en
  cours de création").
- **Site not confirmed as this restaurant (1):** 't Fornuis. The catalogue
  URL redirects to fornuis.be, a near empty page for "Het Fornuis" at
  Leeuwenstraat 1, not the catalogue's Reyndersstraat 24.

## Data findings for review (not acted on)

Each is a catalogue question for the Michelin_Database changelog and
`qa_issues.csv`; none was changed.

- **Chef changes:** Slagmolen ("In 2025 neemt Giel de rol van kapitein over
  in de keuken"); La Table-Lasne (now Alain Bianchin, after "plus de dix ans
  à Overijse"; former chef Benjamin Laborie is at L'Impératif d'Eole);
  Guillou Campagne (Guillaume Rotario and Fabien Duvauchelle "dirigent
  désormais la cuisine"); Moscou (Nicolaï Vanquickelberghe leads with Danny
  Horseele).
- **Takeovers and renames:** EST took over Restaurant Arenberg in Heverlee
  in 2025 (check for an old Arenberg row); Alter was Altermezzo until 2023.
- **Addresses to check:** 't Fornuis (above); Grünewald Chef's Table (site:
  10-14 route d'Echternach, L-1453 Luxembourg; catalogue: 2 Rue des
  Hauts-Fourneaux, Dommeldange); Innesto (site Kapelhof 13-15, catalogue
  13); ¡Toma! (site 70bis, catalogue 70); Hert (English footer still gives
  the old Grote Markt 38; Dutch footer matches).
- **City as stored vs site:** Ma langue sourit is in Moutfort (stored as
  Oetrange Contern); Vicomté in Roucourt, Péruwelz; Les Pieds dans le Plat
  in Hotton (stored as Marenne); Chai Gourmand gives Gembloux (stored as
  Beuzet).
- **Hotel link:** Hertog Jan at Botanic is on the grounds of the Botanic
  Sanctuary hotel; `property_name` is NULL and there is no link row.
- **Second location:** Carcasse also has a Knokke-Heist restaurant
  (Oosthoekplein 1), which the site leads with; check whether it belongs
  in the catalogue.
- **Website URLs:** Tinèlle's catalogue URL is a near empty catering page,
  the restaurant is at `tinelle.be/home`; Fields' URL redirects to the
  Airfield hotel's page; Fani's `ristorantefani.lu/Fani.lu` redirects to
  `fani.lu`.
- **Name spelling:** the site writes "D'Eugénie à Émilie"; the catalogue
  has "d'Eugénie à Emilie".
