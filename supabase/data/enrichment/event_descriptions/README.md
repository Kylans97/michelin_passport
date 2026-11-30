# Event descriptions: starting values from each event's own page

Product owner, 2026-11-30: "Kan je ook tekst toevoegen aan de events,
zelfde principe als bij restaurants bio". This is the same idea as the
restaurant bios in `../nl_restaurant_bios/`: a short description written
from the organiser's or host venue's own page. It is a starting value
that the host's own text replaces.

**Status: applied to production 2026-11-30** on the product owner's go
("Yes, load them"). `event_descriptions_load.sql` ran as one transaction
with its checks passing; read back, all 64 descriptions match this file
exactly, and 4 of production's 98 events remain without a description.
See `docs/Plannnig/CHANGELOG.md`.

## Files

| File | What |
|---|---|
| `event_descriptions.csv` | One row for every production event that had no description on 2026-11-30 (68): `event_id, start_date, name, description, source_url, read_on, notes`. `source_url` lists every page read, space separated. A blank `description` means none was written, and `notes` says why. `notes` also records discrepancies with our data. |
| `event_descriptions_evidence.csv` | For each written description, the facts it rests on, as `fact \| page url \| original wording`, separated by ` \|\| `. |
| `event_descriptions_load.sql` | Writes the 64 descriptions into `events.description` in one transaction. Matching is on `events.id`, never on name. See "Guards" below. |

## Where the text lives (the design)

Unlike restaurants, events need **no migration and no app change**:

- `events.description` already exists. The app (`EventDetailScreen`, shown under the About heading) and the website (`site-next/src/lib/events.ts`) both read it straight from `events`.
- Every one of the 68 empty events is a catalogue event we sourced (`submitted_at` is null). A venue-submitted event always carries its own description, because `submit_venue_event` requires 1 to 5000 characters.
- The host's own text wins by construction. An active manager of a host venue sees the event in `get_venue_events` and edits it through `update_venue_event` (`is_event_host_manager`). That call replaces `description` outright, and `event_edits` records the change for the admins. The 30 events that already had text were filled the same way when they were sourced.
- What we lose, compared with `venue_about_starting_values`, is the ability to tell *in the database* whether the current text is ours or the host's. This file keeps that record instead: the exact text, its source and the date. If the database ever needs it, a mirror table (`event_description_starting_values`) plus a coalescing view would need a migration, and app and website reads moved onto the view. Shipped builds read `events` directly, so they would not show text kept only in such a table.

## How the descriptions were written (2026-11-30)

- Production was read read-only: 98 events. 30 already had a description (28 catalogue events, plus 2 venue-submitted test events). The other 68 had none. Many of the 68 are already past, but they stay in Passport and history, so they were included.
- Four agents read each event's own page under the same rules, and every text was reviewed here. Each page was the organiser's own site or the host venue's own page. Where our `official_url` was a third party (a press-release wire, TableCheck, Tickettailor, e-guma), the organiser's or host's own page was used instead. Two exceptions are recorded in `notes`. Pages that had gone were read from a web.archive.org copy of the organiser's own page: the taku winemaker dinner, and the Falstaff Wine Trophy at Schloss Bensberg. The Schleswig-Holstein Gourmet Festival was read from its own site's data file, because the site is a single-page app.
- Rules: English, two to four sentences in our own words, present tense. No awards (titles such as "3-Sternekoch" are left out of the text), no prices, no clock times, no booking or availability, no sentence-break dashes. Guest chefs, winemakers and their restaurants are named only as the page names them.
- Review edits: the seven Weinberg Arlberg dinner texts ended on a fragment ("part of Weinberg Arlberg."), which was made into full sentences. Each such row says so in `notes`.
- Spot check: Gravner x Hiša Franko (archive vintages by the glass) and Club Leroy x Latour (Sunday 22 November, chef Kenny Friederichs) were matched to the live pages with curl.

## Counts

64 written, 4 blank:

- **Signature Sessions: Sapiens X Kol** (Lima, 5 Nov). The50.com no longer lists it, and the archived copies predate its line-up. The only remaining page is a third-party booking page.
- **KRUG 4-Hands-Dinner** (Dolder Grand, 10 Nov). The page is 404, and the only archived copy is the 2023 edition. The 2026 line-up appears only on third-party listings.
- **Galaxy Stars of Gastronomy 2026** (Macau, 20 to 21 Nov). Our URL is a press wire, and Galaxy Macau's own page refuses automated reads.
- **Cuchara × Alma Carraovejas** (Lommel, 25 Nov). Cuchara's own site, live and archived, never mentions it.

## Guards (load file)

The transaction stops without writing if:

- any `event_id` does not exist;
- any target event already has a description (a host may have written one since 2026-11-30; theirs is never overwritten);
- any target is venue-submitted;
- any text has a sentence-break dash, an award word, a price or a clock time, or is over 900 characters;
- the number written is not 64.

These were tested on a stub database. The load wrote 64 descriptions and left an unrelated event's text untouched. A rerun was refused. One event pre-filled with host text was refused. One event marked venue-submitted was refused. The dash, award, price and time checks fire on samples, and pass on ordinary hyphenated words.

## Data findings for review (not acted on)

None of these was changed. Each one needs a human decision.

- **Participants on the page but not linked:**
  - Raymond Plat (Restaurant Troef & Toet) at all seven YVESKE'S Kitchen sittings, and Sidney Schutte at the 14 Dec lunch.
  - Ratanà (Cesare Battisti) and Gostilna Pri Lojzetu (Tomaž Kavčič) at the Gourmet Skisafari.
  - Five participating restaurants at the Bangkok truffle auction dinner (Cannubi by Bombana, CLARA, Côte by Mauro Colagreco, etcha, Borgo Sant'Anna).
  - Lars Wolf (Hanse Stube) at the Falstaff Wine Trophy.
  - Bonheur (Matt Abé) at Vasse Felix x Bonheur.
- **Links the page does not support:**
  - Le Gabriel for the Cos d'Estournel dinner (the page says only "La Réserve Paris").
  - PUR for the Berchtesgaden four-hands dinner (the page names chef Ulrich Heimann, not the restaurant).
  - Troisgros - Le Bois sans Feuilles for the Lions gala (the page names Michel Troisgros only).
  - St. JOHN at Wayfinder x St JOHN (only its co-owner Trevor Gulliver attends; the cooking is by Wayfinder).
  - De Librije and Brass Boer Thuis at the 13 Dec YVESKE'S lunch, which the page shows as one chef, Nelson Tanate.
- **Times:**
  - Mezzaluna x L'Osier: lebua's own page says "5:30 PM onwards", while our row has 18:00 to 21:30 (taken from TableCheck).
  - Château d'Yquem x Anne-Sophie Pic: the host page gives a 6:30pm start, and our `start_time` is null.
- **Titles and URLs:**
  - Several titles carry awards ("3-Sternekoch", "(Two Michelin Stars)", "2**").
  - Martin Öfner's title says Taiwan, but the festival's own chef page says he left Zén Singapore and has no fixed restaurant.
  - Daniel Schimkowitsch's title says three stars, but his festival page says two.
  - Dead or moved official URLs:
    - the Cheval Blanc page (301 redirect);
    - the taku e-guma page (gone);
    - the Dolder KRUG page (404);
    - Falstaff (404);
    - Trimbach meets Figeac (points at the events list, not its own page).
- **Dates:** the Rheingau festival also lists a pre-opening party on 7 Feb 2027, before our start date of 18 Feb.
- **The 30 existing descriptions** use em dashes as sentence breaks (for example VanOost, Andorra Taste), which goes against the copy rule. They were left unchanged.
