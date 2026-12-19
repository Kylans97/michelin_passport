# Changelog

Mantelier — documentation changes.

Two passes are recorded. **Pass 1** implemented `ENGINEERING_REVIEW.md`; **Pass 2** implemented the accepted findings of `MAINTAINABILITY_AUDIT.md`. No schema was redesigned in either. One constraint was widened in Pass 1; Pass 2 changed no schema at all.

---

# 2026-12-19 — Ikaria Park, Wijnbar Clos and Barlotta added to the Selection (QA-631)

| | |
|---|---|
| Applied | 2026-12-19, to production, at the product owner's request ("Kan je de volgende restaurants toevoegen: Ikaria park, restaurant wolf atelier, wijnbar clos, barlotta Amsterdam en Roest Amsterdam", then "Yes, apply"). One guarded transaction. Read back: `rest_4414` to `rest_4416` in the Selection with bio, Instagram, hours, categories; Ikaria Park Greek; Clos three prices and band 1 |
| Migration | none |
| Data files | `supabase/data/enrichment/editorial_selection/`: `candidates_20261219_amsterdam_ikaria_clos_barlotta.csv`, `candidates_20261219_amsterdam_ikaria_clos_barlotta_evidence.csv`, `prepared_insert_20261219_ikaria_clos_barlotta.sql` |

**Sources.** Each venue's own site, BAG pins from PDOK, Instagram only where the site links it. Barlotta's site is images only: its address and the words of its bio come from the Zenchef booking page the site embeds, its hours from its own hours image. Ikaria Park's Instagram `ikariafood` is the group's account (shared with its coffee bar, not added).

**Left blank:** prices for Ikaria Park and Barlotta (à la carte only); cuisine for Clos (none stated) and Barlotta ("Mediterranean" is its own word, but the catalogue has no such cuisine); opening dates.

**Not added.** Wolf Atelier is already in the Selection (`rest_4239`, since 2026-11-29) and was not touched. Roest is held back: its own site prints Jacob Bontiusplaats 1, 1018 LG, which the BAG does not hold.

**Tested before the write** on a local replay of every migration; a second run was refused. **Found on the way:** Cafe Binnenvisser (`rest_4288`) sits 78 m from Ikaria Park and Restobar Massalia (`rest_4233`) 53 m from Clos; both different venues, excluded from the 150 m guard by code.

---

# 2026-12-16 — MOS Instagram starting handle (QA-630)

| | |
|---|---|
| Applied | 2026-12-16, to production, at the product owner's request ("ja doe maar", after asking how to tag MOS in an Instagram post). One guarded transaction. Read back: `rest_0069` MOS has starting handle `mosamsterdam` |
| Migration | none |
| Data files | `supabase/data/enrichment/instagram/prepared_instagram_mos_20261216.sql` |

**Source.** The venue's own contact page, https://mosamsterdam.nl/contact, links https://www.instagram.com/mosamsterdam/ (read 2026-12-16). The homepage links no Instagram account. A starting value: the venue's own handle takes over once it submits one.

---

# 2026-12-16 — Selection categories, and Peps, Wijnbar Paulus and Bar François added (QA-629)

| | |
|---|---|
| Applied | 2026-12-16, to production, at the product owner's request ("maak de migratie klaar en ik wil dat je dus Peps toevoegd, Bar Francois ook in Amsterdam, dit is een wijnbar en ook wijnbar Paulus uit Amsterdam mag erin", the migration pushed by the product owner, then "bar francois wel toepassen"). Migration first (ledger 230/230), then three guarded transactions in order. Read back: Peps `rest_4411`, Wijnbar Paulus `rest_4412`, Bar François `rest_4413`, all current Selection members with `inclusion_reason = 'editorial_selection'`, `michelin_stars` NULL; `restaurant_selection_categories` 60 rows on 47 restaurants |
| Migration | `20261102470000_add_selection_categories.sql` |
| Data files | `supabase/data/enrichment/editorial_selection/`: `candidates_20261216_peps_francois_paulus.csv`, `candidates_20261216_peps_francois_paulus_evidence.csv`, `prepared_insert_20261216_peps_francois_paulus.sql`, `prepared_selection_categories_20261216.sql`, `prepared_insert_20261216_bar_francois.sql` |

**Categories.** Proposed per restaurant from its own about text, cuisine and menu prices (`docs/Architecture/SELECTION_CATEGORIES_PLAN.md`). Only the 44 proposals not marked check were written, plus the three new places; the 21 check rows wait for the product owner. Keyed on `restaurant_code`, never on name.

**Sources for the additions.** Peps and Wijnbar Paulus from their own sites, BAG pins from PDOK, Instagram only where their own site links it. Bar François has no site of its own (barfrancois.nl is a placeholder that cannot be confirmed as theirs), so it went in on the product owner's word with only the BAG address and pin and a two-sentence bio taken from Het Parool's headline; the article body sits behind a consent gate and was not read, so the chef's name, earlier restaurants, opening month and seat count are left out.

**Left blank:** Peps hours (the page says from 16:00 until late, its hidden schema data says 16:00 to 01:00) and prices (à la carte only); Paulus phone (the site gives only email) and hours (no closing times except Sunday); Bar François website, phone, Instagram, cuisine, prices and hours.

**Tested before the write** on a local replay of every migration: the migration, the Peps and Paulus addition and the backfill in that order, then Bar François; each data file refused a second run.

**Found on the way:** Sinne (`rest_0099`, one star) sits 11 m from Wijnbar Paulus at Ceintuurbaan 342; a different venue, excluded from the 150 m guard by code.

---

# 2026-12-05 — France and Germany facts for the concierge: features, hours, arrival times, prices, booking links, opening dates, bios (QA-627, QA-628)

| | |
|---|---|
| Applied | 2026-12-05, to production, at the product owner's request ("Kan je bij doorgaan met het vullen van die bio, prijzen, openingstijden en data voor de concierge voor openstaande restaurants land voor land?", "Ga maar door met Frankrijk", bare amounts "Yes, count as euros" for each country, then "Yes, apply both"). Fourteen guarded transactions, no migration. Read back, Germany (339 restaurants): 1,832 features on 321; hours 560 slots on 109; 223 arrival-time rows; 1,363 prices on 277; 288 booking links; 34 opening dates; bios 315 → 327. France (654 restaurants): 2,482 features on 577 (4 existed); hours 1,579 slots on 187 (one restaurant had hours); 403 arrival-time rows on 55; 2,575 prices on 535, none outside EUR; 543 booking links; opening dates 1 → 69; bios 593 (1 existed). `restaurant_moods` now 2,432 rows |
| Migration | none |
| Data files | `supabase/data/enrichment/concierge/germany/` and `.../france/`: `RESEARCH_BRIEF.md`, `inputs/`, `staging/*.csv`, `state_20261204.csv` (production before the build), `build_imports_<country>_20261204.py`, `REVIEW.md`, `CATALOGUE_FINDINGS.md`, and the seven `prepared_*_<country>_20261204.sql` files |

**Sources.** Every value from the venue's own site, menus and PDFs, read with Firecrawl by research agents (15 German batches, 27 French), merged and checked by the builder: allowed values, clock times, currencies, a source behind every filled cell. Identity by code and country, never by name. Nothing written where production already had a value.

**Held back:** everything in each country's `REVIEW.md`. The French and German sites added traps the Benelux round did not have, each now a hold in the builder: midpoints and service windows written as opening hours, last-order times, seasonal hours, guide and press quotes, facts of the hotel rather than the restaurant, takeover dates read as openings, two prices for one menu, festive menus, and a menu plus wine total read as a pairing (now kind `other` with drinks included).

**Tested before the write** on a local replay of every migration, seeded with each country's real codes: every file applied cleanly and a second run was refused.

**Near miss.** The French opening-dates file was refused on production by its own guard: Chez Hugo (rest_4226) already had an opening date. The builder's state check compared against `t`/`true` while the state file says `True`, so it never skipped a restaurant with an existing value; the per-file guards caught it and nothing was overwritten. Fixed, rebuilt (only Chez Hugo dropped; the six files already applied were unchanged), then applied. Germany's state had no existing values, so its files were unaffected. Also caught on the replay before any write: an hours row with no weekday passed the check (`'' in '1234567'` is true in Python).

**Found on the way, not changed:** QA-627, QA-628 and each country's `CATALOGUE_FINDINGS.md`.

---

# 2026-12-04 — Deep read and monument registers: facts for the new concierge moods (QA-626)

| | |
|---|---|
| Applied | 2026-12-04, to production, at the product owner's request ("yes, go ahead with all of it", then "Yes, apply"). Migration first (`supabase db push --linked` by the product owner; ledger 225/225), then one guarded transaction; read back: 319 features with source `site` and 48 with source `register`, on 188 restaurants. `restaurant_moods` 378 → 1,266 rows: Dinner and a room 561, Worth the journey 232, Celebrate 89, Long lunch 66, Late table 64, With friends 48, Historic setting 48, Front row 46, Wine first 44, A view 33, Business lunch 22 |
| Migration | `20261102420000_add_more_concierge_moods.sql` (eight moods, fifteen feature kinds, `register` as a source) |
| Data files | `supabase/data/enrichment/atmosphere/`: `DEEP_READ_BRIEF.md`, `REGISTER_BRIEF.md`, `inputs/`, `staging/deep_*.csv`, `staging/registers_*.csv`, `existing_features_20261204.csv`, `build_deep_import.py`, `prepared_deep_features_20261204.sql`, `DEEP_REVIEW.md`, `CATALOGUE_FINDINGS.md` |

**Sources.** Facts the venue's own site states in words (menus, wine lists, practical pages), read by research agents. Historic buildings from the official registers only: the Rijksmonumentenregister, linked through BAG (PDOK) to the restaurant's own address object; in Belgium the Inventaris Onroerend Erfgoed and the Walloon and Brussels lists of protected heritage. Protected only; inventory entries and protected townscapes do not count. Never matched on name.

**Not written:** photo-only facts and readings a researcher doubted (a fact that belongs to a bar, a sister venue or a private room; a passing mention) wait on the editor's review page with the atmosphere suggestions. Unclear register rows (two monuments fit, or our address is doubtful) and inventory-only buildings are in `DEEP_REVIEW.md`. Municipal (gemeentelijk) monuments were not checked: there is no national register for them.

**Tested before the write** on a local replay of every migration, seeded with the 335 real codes and the features production already had: the file applied cleanly and a second run was refused.

**Found on the way, not changed:** QA-626 and `CATALOGUE_FINDINGS.md` (Boury closed until summer 2027, twelve addresses that disagree with the official address registers, closures and moves).

---

# 2026-12-04 — Benelux facts for the concierge: features, hours, arrival times, prices, booking links, opening dates, bios (QA-625)

| | |
|---|---|
| Applied | 2026-12-04, to production, at the product owner's request ("No let's start with your four points on how to make it work", "can we do something with the arrival times only?", "Yes, build it", then "Yes, apply"). Migrations first (`supabase db push --linked` by the product owner; ledger 224/224), then seven guarded transactions. Read back for the 271 Benelux restaurants: 1,380 venue features on 257; restaurants with hours 25 → 84; 340 arrival-time rows on 47, none on a restaurant with opening hours; 851 menu prices on 129; booking links 0 → 246; opening dates 0 → 37; 14 bios. `restaurant_moods` 270 → 378 rows on 358 restaurants (Celebrate 89, Wine first 44, Something new 6, Cocktails & dance 3, Date night 2, Easy weeknight 2, Worth the journey 232; Cosy night still 0, it needs the editorial features) |
| Migration | `20261102400000_add_concierge_measurement_and_venue_features.sql` and `20261102410000_add_restaurant_arrival_times.sql` (the new `restaurant_arrival_times`) |
| Data files | `supabase/data/enrichment/concierge/benelux/`: `inputs/`, `staging/*.csv` (13 research batches, 3 arrival re-reads, bios), `state_20261204.csv` (production before the build), `build_imports_benelux_20261204.py`, `REVIEW.md`, and `prepared_venue_features_`, `prepared_opening_hours_`, `prepared_arrival_times_`, `prepared_menu_prices_`, `prepared_booking_links_`, `prepared_opening_dates_`, `prepared_bios_benelux_20261204.sql` |

**Sources.** Every value from the venue's own site, menus and PDFs, read with Firecrawl (and plain fetches of the venue's own pages for footers) by research agents, then merged and checked here: allowed values, clock times, currencies, a source behind every filled cell. A rerun batch wins cell by cell over its first read, disagreements listed. Identity by code and country. Nothing written where production already had a value.

**Arrival times.** About 120 restaurants publish only when guests arrive or when a service starts. Those are stored in `restaurant_arrival_times` with the venue's own words, never as a closing time. Held back: a restaurant whose arrival times cover only part of its week, plain ranges without arrival wording, conflicting times, and kitchen or last-order times.

**Held back:** everything in `REVIEW.md`. Opening dates that describe a takeover, a reopening or a wider business are not written. Bios only for restaurants with no about text at all, 2 to 4 sentences from the venue's own words, with no award words and no sentence-break dashes; none for 't Fornuis (identity unclear), Héliport (holding page) or Noor (farewell page).

**Tested before the write** on a fresh local replay of every migration, seeded with the 271 real codes and production's state: each file applied cleanly with the expected counts, and each second run was refused.

**Found on the way, not changed:** see QA-625 (closures, moves, operator and chef changes, Calva's new address, Bar Bulot Zedelgem's award row).

---

# 2026-12-04 — Selection facts for the concierge: features, hours, prices, booking links, opening dates (QA-624)

| | |
|---|---|
| Applied | 2026-12-04, to production, at the product owner's request ("Yes, prepare imports", then "Yes, apply"). Five guarded transactions; read back: 342 venue features; Selection restaurants with hours 26 → 43, with prices 28 → 36 (29 with a price band), with an opening date 30 → 33; booking links 0 → 57. `restaurant_moods` 259 → 270; the Selection now fits Something new 6, Celebrate 5, Wine first 3, Cocktails & dance 2, Easy weeknight 2 |
| Migration | None in this step; the tables came with `20261102390000_add_concierge_foundation.sql`, applied earlier the same day |
| Data files | `supabase/data/enrichment/moods/venue_features_selection_20261204.csv`; `supabase/data/enrichment/concierge/`: `staging/*.csv`, `build_imports_20261204.py`, `prepared_venue_features_selection_20261204.sql`, `prepared_opening_hours_selection_20261204.sql`, `prepared_menu_prices_selection_20261204.sql`, `prepared_booking_links_selection_20261204.sql`, `prepared_opening_dates_selection_20261204.sql`, `README.md` |

**Sources.** Every value from the venue's own site, menus and PDFs, read with Firecrawl by research agents and merged and checked here (allowed values, clock times, currencies, a source behind every filled cell). Booking links only as the venue's own site gives them, never found by searching a platform for a name. Opening dates from press naming the opening (Blossem, Jus & Pepper, Familjen). Identity by code and country.

**Held back:** Candeal `a_la_carte` (an unopened menu link), Tewatashi Sushi `sommelier` (a sake sommelier), Cafe Binnenvisser's "5 courses | 49/56" and Familjen's price (no currency, Portugal), the opening dates of Album, Karak and Tewatashi Sushi. Nothing for Cávala (no site) or Sushi Oodo (contact page only). No hours where a site prints only a start time or reservation slots: a closing time is never made up.

**Tested before the write** on a local replay of every migration with the 65 Selection codes: each file applied cleanly, each second run was refused, and the read-back matched.

**Found on the way, not changed:** Pikaar (Riethoven) is Cas Pikaar's new restaurant after he closed the starred Pikaar in Hilvarenbeek on 24 August 2025; Ofício (Lisbon) now presents itself as "Ofício, Wine & Dining Room"; Petit Péché is seasonal (Zandvoort beach from May to September); Christmas closures at Dynamit, Boon & de Koot, Remouillage and Toscanini.

---

# 2026-12-02 — Instagram for 57 restaurants

| | |
|---|---|
| Applied | 2026-12-02, to production, at the product owner's request ("Kan je die instagram handle optie bouwen voor hotels, restaurants en events?"). Migration first (ledger 221/221), then one guarded transaction; read back: 57 rows in `venue_instagram_current`, all `source = starting_value` |
| Migration | `20261102380000_add_instagram_starting_values.sql`: `venue_instagram_starting_values` (restaurant, hotel or event), shown by `venue_instagram_current` only while the venue has never had a handle approved |
| Data files | `supabase/data/enrichment/instagram/`: `venue_instagram_20261202.csv` (each handle, its source file and how it was matched), `build_instagram_import_20261202.py`, `prepared_instagram_starting_values_20261202.sql` |

**Sources.** Every handle comes from the venue's own website. 53 were recorded during the Selection additions of 22 November to 2 December (`editorial_selection/candidates_*.csv`) and matched to production by code, Place ID, phone or website within the country, never by name; all 53 matched exactly one restaurant, with no conflicting handles. The 4 Antwerp handles were read with Firecrawl on 2026-12-02, and 3 of them independently agree with earlier candidate files. `source_url` is the venue's own site; `read_on` is the date of the file it came from.

**Not yet:** no hotel or event handles have been collected.

---

# 2026-12-02 — First Belgian prices: Album and Veranda (Antwerp); Album's hours (QA-610)

| | |
|---|---|
| Applied | 2026-12-02, to production, at the product owner's request ("Yes, apply"). Two guarded transactions; read back: Album 6 prices, band 2 from 85.00, 7 opening-hour slots; Veranda 6 prices, band 1 from 69.00. Totals now 743 prices, 103 bands |
| Migration | None. Data SQL only |
| Data files | `supabase/data/enrichment/prices/be/`: `be_menu_prices_20261202.csv` (every row and its basis, including the two venues with nothing to import), `prepared_be_restaurant_prices_20261202.sql`, `prepared_album_opening_hours_20261202.sql` |

**Sources.** Each venue's own site, read with the Firecrawl connector. Album's address and phone on its site match the catalogue row, as do Veranda's. Album's amounts carry no currency sign and are read as euros: the product owner extended decision 7 of `PRICE_CATEGORIES_PLAN.md` to Belgium the same day ("Yes, count as euros"). Neither venue says per person.

**Left out:** InVINcible (no menu on its site; only an undated meta description names prices) and Bar Bordell (a wine bar; bottle prices only). Veranda has no hours, since its site names days but no times.

**Tested before the write** on a local replay with the two restaurants as fixtures: the same bands, and a second run of either file refused.

**Correction to an earlier note:** "albumantwerpen.be shows unrelated content" (Fresh find entry below) was most likely an outage: the site showed Album correctly today, while its menu page returned 503.

---

# 2026-12-02 — Cuisines for 20 Mantelier Selection restaurants; Omakase

| | |
|---|---|
| Applied | 2026-12-02, to production, at the product owner's request ("er missen nog best wel een aantal keukens bij mantelier selection restaurants, kan je die toevoegen?"). One guarded transaction; read back: 26 cuisine rows on 20 restaurants, `restaurants.cuisine_id` set where empty |
| Migration | None. Data SQL only, including one new `cuisines` row |
| Data files | `supabase/data/enrichment/editorial_selection/cuisines_20261202.csv`, `build_cuisines_20261202.py`, `prepared_cuisines_20261202.sql` |

**Sources.** No MICHELIN page for any of them, so every cuisine is `editorial`: the restaurant's own words (`source_label`) with an independent source that agrees, or, for seven, the owner's approval of the own words alone. **Omakase** is a new cuisine in the Japanese family (owner: "Sushi Oodo is Omakase, the other sushi place too"; Sushi Misaki and Tewatashi Sushi by the follow-up answer; Umeno by its own "Japanese Omakase"). 13 Selection restaurants stayed without a cuisine on purpose; later the same day Hatsune got Omakase on the owner's word (`prepared_cuisine_hatsune_20261202.sql`), leaving 12. Then four more from their own words alone, on the owner's word (`prepared_cuisines_20261202b.sql`: Familjen, Bono Lisboa, Fyr, Bar Bet), leaving 8 whose sites name no cuisine.

**Found, not changed:** Xanglot and Dynamit have moved (their own sites); John Dory's and Xanglot's MICHELIN pages now return 404.

---

# 2026-12-02 — Opening dates for the Selection; Fresh find

| | |
|---|---|
| Applied | 2026-12-02, to production, at the product owner's request ("Yes, apply"). Migration first (ledger 218/218), then one guarded transaction; read back: 30 restaurants dated, 6 in `restaurants_new_openings` |
| Migration | `20261102350000_add_restaurant_opened_on.sql`: `opened_on`, `opened_on_precision`, `opened_on_source_url`, `opened_on_verified_on` on `restaurants`, and the view `restaurants_new_openings` |
| Data files | `supabase/data/enrichment/new_openings/`: the research for all 62 Selection restaurants, the 30 rows imported and why |

**Sources.** The venue's own site or announcement, then chef or group, then press that states the date. Never Google's "opened in", a first review or an article's date. Dates nobody confirmed stay blank. Four dates the research held as unclear were confirmed by the product owner (Élan November 2026, Sushi Oodo September 2026, Tacite April 2026, Dame aan de Kade January 2026), stored at month precision.

**Fresh find today:** Dame aan de Kade, Tacite, Sushi Oodo, Élan, Enoteca Capri, Parea. A restaurant leaves the list by itself twelve months after it opened.

**Found on the way, not changed:** Pikaar reopened in Riethoven after its starred Hilvarenbeek restaurant closed on 24 August 2025 (its award data should be checked); albumantwerpen.be shows unrelated content; Roze Gastro's site shows "opening soon".

---

# 2026-12-02 — Selection: Jus & Pepper, Bar Bet (Utrecht), Bistro LOF (Leersum) (QA-609)

| | |
|---|---|
| Applied | 2026-12-02, to production, at the product owner's request ("kan je de restaurants Jus & Pepper en Bar Bet kunnen toevoegen aan de Mantelier selection" and "kan je bistro Lof ook toevoegen"). One guarded transaction; read back: rest_4408 to rest_4410 in the Selection with bios |
| Migration | None. Data SQL only |
| Data files | `supabase/data/enrichment/editorial_selection/prepared_insert_20261202_utrecht_leersum.sql`, `candidates_20261202_utrecht_leersum.csv` and its evidence |

**With bio, hours and prices**, by the owner's rule of the same day. Jus & Pepper's hours come from its site footer; its contact page disagrees on Tuesday. Bar Bet and LOF give no closing times, so no hours. LOF's prices are stored; Jus & Pepper's and Bar Bet's are held because their menus print no currency sign (QA-609).

**Locations.** BAG pins for the two Utrecht venues (Bar Bet at Wed 1-1, as the BAG has no plain Wed 1). LOF takes MICHELIN's pin: the BAG's Broekhuizerlaan 2 is the estate's main house, where Voltaire's pin sits. LOF carries `property_name` Parc Broekhuizen; Voltaire, on the same estate, carries none.

---

# 2026-12-02 — The missing regional 50 Best restaurants (QA-608)

| | |
|---|---|
| Applied | 2026-12-02, to production, at the product owner's request ("Yes, apply"). Migration first (ledger 216/216, local and remote in agreement), then one guarded transaction; read back afterwards: 116 rows rest_4292 to rest_4407 in 55 cities, their rankings identical to the CSV, 3 hotel links, Myojaku ranked 33 |
| Migration | `20261102330000_add_regional_50_best_inclusion_reason.sql`: inclusion_reason `regional_50_best`, countries PY, VE, BO, CR, GT, PH, and 25 cities |
| Data files | `supabase/data/enrichment/regional_50_best/prepared_regional_50_best_new_restaurants.sql`, every row and its evidence in `new_restaurants.csv`, the 21 not added in `held_back.csv` |

**Why.** Decided by the product owner on 2026-12-02 ("Yes, new reason"): a restaurant ranked on Asia's, North America's or Latin America's 50 Best may enter the catalogue on that ranking. Until now 135 ranked restaurants were listed but not added.

**Result.** Asia 2026: 84 of 100 in the catalogue (was 51). North America 2026: all 50 (was 32). Latin America 2026: 94 of 100 (was 28).

**Method.** Address, phone and website from the publisher's own page, or the restaurant's own site for 9 the publisher gives no address for. Pin from the Google Maps record whose name matches and whose website, phone or house number agrees with the publisher (111), or from OpenStreetMap at the publisher's house number where Google gives none (5, mostly Seoul). OpenStreetMap alone was wrong in 9 of 87 name-only hits, so it is only ever a second witness. No cuisine, stars, Place ID or text.

**Found.** Myoujyaku (Asia 33) is rest_0493 Myojaku: same website, missed in November on the spelling. Hotel links by address: Côte by Mauro Colagreco (hotel_752), Mauka (hotel_745), Caleta (hotel_788). Two new pins deliberately near existing rows: Ms. Maria & Mr. Singh above Gaggan, Selma near El Chato.

**Held back, QA-608.** 21 entries, each with its reason in held_back.csv: five Seoul pins, two Shanghai buildings, Gaggan at Louis Vuitton, a possible move (Samrub Samrub Thai), Diacá, eight with no clear own source, and QA-490's three.

**Not changed.** DATABASE_ARCHITECTURE.md §3.3 still describes the earlier scope. Visits to restaurants on a regional list only earn no Passport stamp under the 2026-11-29 rule.

---

# 2026-12-02 — Latin America's 50 Best 2026 (QA-607)

| | |
|---|---|
| Applied | 2026-12-02, to production, at the product owner's request ("Yes, both"). One guarded transaction; read back afterwards: 28 rows for 2026 identical to the CSV, 28 rows for 2025 untouched, 29 links, `guide_awards_current` returning 28 |
| Migration | None. Data SQL only |
| Data files | `supabase/data/enrichment/regional_50_best/prepared_latin_america_2026_import.sql`, with every entry, its match status and basis in `latin_america_2026_matches.csv` and the list as read in `_source/official_latin_america_2026.csv` |

**Why.** The 2026 list was announced on 1 December 2026, while the site and app still showed the 2025 edition with the note "The 2026 list follows on 1 December 2026".

**Source.** the50.com only, read 2026-12-02; both list pages declare `list-year` 2026. No page gives the announcement date, so `announced_on` stays NULL.

**Found.** 28 of the 100 entries are in the catalogue (20 of 1-50, 8 of 51-100), matched on the venue page's website, phone or address, on the 2025 match of the same restaurant, or (La Once Mil) on its discovery page address. Lookups returning a wrong record: 0. Le Chique dropped off the list; La Once Mil is new to it. 71 entries are not in the catalogue and were not added.

**Held back, QA-607.** D.O.M. (rank 76): no publisher page with an address or website, and a name match alone is not accepted.

**Changed.** The 2025 coverage note now reads "Shown for the 28 restaurants of the 100 that were in our catalogue."; the 2026 row is `partial`, saying one more is still being checked.

---

# 2026-11-30 — Place IDs for MICHELIN Brazil and three Amsterdam Selection restaurants (QA-603, QA-604)

| | |
|---|---|
| Applied | 2026-11-30, to production, at the product owner's request ("Yes, apply all 23"). Two guarded transactions (20 Brazil, 3 Amsterdam), each stopping on any count other than expected; read back afterwards, all 23 matching the CSVs and Lasai unchanged |
| Migration | None. Data SQL only |
| Data files | `supabase/data/enrichment/michelin_brazil/prepared_place_ids_20261130.sql` with evidence in `place_ids_20261130.csv`; `supabase/data/enrichment/editorial_selection/prepared_place_ids_20261130b.sql` with evidence in `place_ids_20261130b.csv` |

**Why.** The 23 restaurants added on 2026-11-30 had no `google_place_id`: rest_4266 Oro to rest_4285 (Brazil, QA-603) and rest_4286 Bottleshop, rest_4287 KID, rest_4288 Cafe Binnenvisser (Amsterdam, QA-604).

**Method.** Google Maps searched for name and address around the stored pin; the record's feature id converted to a Place ID and opened back through its place_id URL to the same record. Proof is the pin already in production, not the name.

**Found.** All 23 confirmed: pins 0 to 42 m from the stored coordinates (median 10 m), name and type agreeing. None is held by another restaurant or by a hotel. The two hotel restaurants resolve to the restaurant, not the hotel: Mee's record is "Restaurante Mee", while Copacabana Palace (hotel_195) holds a different ID; Tangará Jean-Georges has its own record, separate from Palácio Tangará's. San Omakase and Madame Olympe share Rua Conde de Bernadotte 26 and have separate records. Names on Google that differ only by a word: Restaurante Mee, Kuro Restaurante, Restaurante Murakami, Kazuo Restaurante, KID Amsterdam, Café Binnenvisser.

**Lasai (rest_0140), checked, not changed.** Its existing Place ID is Lasai's own long-standing record, but Google already shows it at Av. Vieira Souto 460, 21st floor, Ipanema: 3.8 km from the pin corrected today to Largo dos Leões 35. A search at Largo dos Leões returns the same record. The trip-map location audit of 2026-11-20 recorded MICHELIN and the Sofitel Rio de Janeiro Ipanema announcing Lasai's move there in December 2026. The ID is the right venue and stays; the address and pin will need the move once Lasai reopens there.

**Not changed, noted in the CSV.** Google differs from the stored row on some postcodes (Murakami, Maní, Kan Suke, Jun Sakamoto, Tangará Jean-Georges) and phones (Oro, Murakami, Maní, Ryo Gastronomia, Tangará Jean-Georges); Google is not a source for either. Google lists a phone for KID and Cafe Binnenvisser that neither venue publishes on its own site.

---

# 2026-11-29 — Benelux address check: 70 Dutch addresses corrected (QA-565–QA-572)

| | |
|---|---|
| Applied | 2026-11-29, to production, at the product owner's request ("Yes, apply them"). One transaction, every update guarded by the address stored that morning |
| Migration | None. Data SQL only |
| Data file | `supabase/data/enrichment/benelux_address_check/prepared_fix.sql`. Evidence: `review.csv`, `research_sources.json`, the check scripts and `README.md` in the same folder |

**Why.** The product owner found La Provence's address wrong and asked for a check of every Benelux address.

**Checked.** All 317 open Benelux venues. NL against the BAG (PDOK): 73 of 152 off. BE and LU against OpenStreetMap: 156 of 165 within 150 m, the rest spelling or OSM gaps with the pin on the stored address; Sensum Gent and Philippe Fauchet researched and right.

**Source of each correction.** The venue's own website and its MICHELIN page, both read 2026-11-29, then the address found in the BAG. Never Google or an aggregator.

**Changed.**
- 69 addresses: street, number and house letter from the BAG, the postcode, the place as MICHELIN writes it, without the BAG's floor addition. Examples: La Provence Langbroekerdijk A 14 to Hoofdstraat 109, 3971 KG Driebergen-Rijsenburg; De Librije's pre-2000 Broerenkerkplein 13 to Spinhuisplein 1; Fred's pre-2022 Honingerdijk 95 to Boompjes 41; De Juwelier carried Zoldering's address.
- 6 pins moved to the BAG point: Noor 4.6 km, Wolfslaar 2.8 km, Ambrozijn 103 m, Odille 83 m, Tivoli Doelen 19 m, The Dylan 18 m. Every other pin was already right.
- Pieters Restaurant: address only (Hoofdstraat 75, 2861 AL Bergambacht from both sources, not in the BAG; QA-570).

**Checked after the apply.** The BAG check rerun on all 152 Dutch venues: 6 left, all expected (the three held back, Pieters, and two where the quick free-text check picks another number while the exact match and pin agree).

**Still open.**
- QA-566: The White Room's own site says it has closed; MICHELIN still lists it. Status is the product owner's call.
- QA-567: Demain gone from MICHELIN and from the host hotel's site, no closure notice.
- QA-568: Vista, one source only; the stored address stays until a second.
- QA-569: Noor closing; Sabero (1 February 2027) and Versaen (mid February 2027) moving.
- QA-571: Herberg Onder de Linden filed under Groningen instead of Aduard; city row "Capelle aan de Ijssel" misspelt.
- QA-572: wrong `michelin_url` for Sense and Da Vinci.

---

# 2026-12-01 — Mantelier Selection: Vis aan de Schelde and Toet (Amsterdam) (QA-606)

| | |
|---|---|
| Applied | 2026-12-01, to production, at the product owner's request ("Ik wil vis aan de schelde uit Amsterdam ook toevoegen aan de Mantelier selection", "En Toet ook in Amsterdam") |
| Migration | None. Data SQL only |
| Data file | `supabase/data/enrichment/editorial_selection/prepared_insert_20261201_vis_toet.sql`; values in `candidates_20261201_visaandeschelde.csv` and `candidates_20261201_toet.csv`, evidence beside each |

**Added.** rest_4290 Vis aan de Schelde, Scheldeplein 4, 1078 GR Amsterdam (Fish and Seafood), and rest_4291 Toet, Europaplein 67, 1078 GW Amsterdam (Mediterranean Cuisine, Modern Cuisine), both in the Selection from 2026-12-01 with bios from their own sites. Both listed by MICHELIN without a star: cuisines from MICHELIN, no award. Pins on the BAG address, exact on street, number and postcode. Phones from their own sites. No duplicate by phone, website, MICHELIN page or within 150 m. No Place IDs.

**Notes (QA-606).** The venue writes both Visaandeschelde and Vis aan de Schelde; stored as the latter. Toet's own site calls it a bistro with French influences; its postcode comes from the BAG and MICHELIN.

---

# 2026-12-01 — Mantelier Selection: R21 (Amsterdam) (QA-605)

| | |
|---|---|
| Applied | 2026-12-01, to production, at the product owner's request ("Ik wil het restaurant R21 in Amsterdam toevoegen aan de Mantelier selection") |
| Migration | None. Data SQL only |
| Data file | `supabase/data/enrichment/editorial_selection/prepared_insert_20261201_r21.sql`; values in `candidates_20261201_r21.csv`, evidence beside it |

**Added.** rest_4289 R21, Peperstraat 23, 1011 TJ Amsterdam, in the Selection from 2026-12-01, with a bio from its own site and MICHELIN's cuisines (Creative, Seasonal Cuisine; listed without a star, so no award). Pin on the BAG address, exact on street, number and postcode; secondary sources' 1011 TZ is wrong. Phone from its own site, the same as MICHELIN's. No duplicate by phone, website, MICHELIN page or within 150 m. No Place ID.

---

# 2026-11-30 — Mantelier Selection: Bottleshop, KID, Cafe Binnenvisser (Amsterdam) (QA-604)

| | |
|---|---|
| Applied | 2026-11-30, to production, at the product owner's request ("Kan je bottleshop, KID en Binnenvisser toevoegen aan de mantelier selection? Alle 3 in Amsterdam") |
| Migration | None. Data SQL only |
| Data file | `supabase/data/enrichment/editorial_selection/prepared_insert_20261130b.sql`; values in `candidates_20261130b.csv`, evidence in `candidates_20261130b_evidence.csv` |

**Added.** rest_4286 Bottleshop (Wibautstraat 130), rest_4287 KID (Frederik Hendrikplantsoen 36), rest_4288 Cafe Binnenvisser (Bilderdijkstraat 36), each in the Selection from 2026-11-30 with a bio written from its own site. Address and name as each venue writes them on its own site; pins on the BAG address, which matched street, number and postcode for all three. None is listed by MICHELIN: no cuisine, no award. No duplicate by phone, website or within 150 m. No Place IDs.

**Cuisines, same day** (product owner: "zoek apart de keukens op en voeg die nog toe"; `supabase/data/enrichment/selection_cuisines/selection_cuisines_20261130.sql`, sources beside it): KID Asian Influences (own dinner menu and AmsterdamNow), Cafe Binnenvisser Seasonal Cuisine (own site and Roadbook Amsterdam; not Vegetarian, its menu has meat and fish). Bottleshop left without one: its current guest chef menu leans Mexican with Asian and French touches and names no cuisine, AmsterdamNow says French-Japanese, Amsterdam Foodie European.

Bottleshop then got Mexican and Fusion on the product owner's word ("It's Mexican Fusion"; no single list entry), backed by its own menu: `selection_cuisines_20261130b.sql`.

**Open (QA-604).** KID's earlier addresses in secondary sources; no phone on KID's or Cafe Binnenvisser's site; Place IDs.

---

# 2026-11-30 — MICHELIN Brazil: Oro and 19 more starred restaurants added, 20 bios (QA-603)

| | |
|---|---|
| Applied | 2026-11-30, to production, at the product owner's request ("Yes add Oro and after that add the full Brazil set and also write bio's for all the places in Brazil based on their website") |
| Migration | None. Data SQL only |
| Data files | `supabase/data/enrichment/michelin_brazil/`: `prepared_oro_20261130.sql`, `prepared_brazil_20261130.sql`, `brazil_restaurant_bios_load.sql` (with `brazil_restaurant_bios.csv` and `_evidence.csv`), and `lasai_moved_20261130.sql` |

**Why.** The product owner found Oro missing. MICHELIN's own Brazil list (guide.michelin.com/en/br/restaurants/all-starred, read 2026-11-30, every page dateAwarded 2026) has 24 starred restaurants; the catalogue held 4 (Tuju, Evvai, Lasai, Oteque).

**Added.** Oro (rest_4266, two stars) and rest_4267 to rest_4285: D.O.M. (two stars), Mee, Casa 201, Oseille, San Omakase, Madame Olympe (Rio), KANOE, Kuro, Picchi, Murakami, Maní, Kan Suke, Jun Sakamoto, Fame Osteria, Kazuo, Ryo Gastronomia, Kinoshita, Oizumi Sushi, Tangará Jean-Georges (São Paulo). Address, postcode, phone, pin and cuisine from each MICHELIN page; a current 2026 `award_history` row each; MICHELIN cuisine. Where the venue's own site writes the address differently, the venue wins: Oro "Rua", not "Avenida"; Ryo Gastronomia Rua Pedroso Alvarenga 665, 04531-001 (MICHELIN 667, 04531-011). Mee is linked to Copacabana Palace (hotel_195, same address); Tangará Jean-Georges carries `property_name` Palácio Tangará (not in `hotels`). No Place IDs.

**Checked after the apply.** Brazil matches MICHELIN exactly: 2 three-star, 3 two-star, 19 one-star, 24 current 2026 star rows. The insert's own guard first stopped the run (it expected 8 distinct cuisines; there are 10); nothing was written, the guard was corrected and the run repeated.

**Bios.** 20 of the 24 written from the venue's own site (the hotel's own page for Mee and Tangará Jean-Georges), same rules and guards as the NL bios: 628 starting values after. Blank: Oseille, Kan Suke, Fame Osteria (no own website found), Kazuo (site down, HTTP 522).

**Lasai moved.** Rua Conde de Irajá 191, Botafogo, was out of date; its own site and MICHELIN both give Largo dos Leões 35, Humaitá. Address, pin (MICHELIN's), MICHELIN page and website corrected on the product owner's go ("Yes, apply it"); phone unchanged, still on its site.

**Still open (QA-603).**
- Maní's site carries injected pharmacy spam; its bio uses only the restaurant's own text around it. Worth telling the venue.
- Kazuo's site was unreachable; retry the bio later.

---

# 2026-11-30 — Mantelier Selection: Album, Bar Bordell, Veranda (Antwerp), Blossem (Breda), Pikaar (Riethoven), Roze Gastro (Oslo) (QA-588)

| | |
|---|---|
| Applied | 2026-11-30, to production, at the product owner's request ("Kan je de volgende restaurants toevoegen …"), after their answers on Le Pristine, Bar Bordell and Roze Gastro. One statement: a city row, six restaurants, their Selection entries and two cuisines |
| Migration | None. Data SQL only |
| Data file | `supabase/data/enrichment/editorial_selection/prepared_insert_20261130.sql`. Evidence: `candidates_20261130.csv` in the same folder |

**Added.** All `editorial_selection`, `michelin_stars` NULL, `selected_on` 2026-11-30: `rest_4260` Album (Vlaamsekaai 6, Antwerp; MICHELIN Modern Cuisine), `rest_4261` Bar Bordell (Oudemansstraat 34, Antwerp), `rest_4262` Veranda (Lange Lobroekstraat 34, 2060 Antwerp), `rest_4263` Blossem (Ettensebaan 10, Breda), `rest_4264` Pikaar (Dorpsstraat 9, Riethoven; MICHELIN Classic French, no star), `rest_4265` Roze Gastro (Thereses gate 20, Oslo). New city row Riethoven (NL). Points: Flemish address register, BAG, Kartverket. No Place IDs.

**Left out.** Misera: already in the catalogue (`rest_0799`, one star). Le Pristine: lost its star in the 2026 guide and closes after 19 December 2026; the product owner chose not to add it.

**Before the write.** Highest code was 4259. No match on phone or website domain; within 150 m only Kommilfoo (`rest_0798`), a different venue. Step 1 was checked with `explain` first.

**Checked after the apply.** All six in `editorial_selections` with `removed_on` NULL; Album and Pikaar carry their MICHELIN cuisine.

**Still open.** QA-588.

---

# 2026-11-29 — Mantelier Selection: Sushi Misaki, Tewatashi Sushi (Amsterdam), Bar Berta, Louise Petit (Rotterdam) (QA-587)

| | |
|---|---|
| Applied | 2026-11-29, to production, at the product owner's request ("Yes, add all four"). One statement: four restaurants and their Selection entries |
| Migration | None. Data SQL only |
| Data file | `supabase/data/enrichment/editorial_selection/prepared_insert_20261129f.sql`. Evidence: `candidates_20261129f.csv` in the same folder |

**Added.** All `editorial_selection`, `michelin_stars` NULL, `selected_on` 2026-11-29: `rest_4256` Sushi Misaki (Van Woustraat 224H, Amsterdam), `rest_4257` Tewatashi Sushi (Govert Flinckstraat 326H, Amsterdam), `rest_4258` Bar Berta (Calandstraat 6B, Rotterdam), `rest_4259` Louise Petit (Veerhaven 12-13b, Rotterdam). BAG points, Place IDs reopened on their listings. None in MICHELIN.

**Before the write.** Highest code was 4255. Within 150 m only Zeezout (`rest_0121`) and Mont Blanc (`rest_4208`), both different venues. Bar Berta and Louise Petit share a latitude exactly; checked in the BAG, both are right. Step 1 was checked with `explain` first.

**Checked after the apply.** All four in `editorial_selections` with `removed_on` NULL.

**Still open.** QA-587.

---

# 2026-11-29 — Mantelier Selection: sixteen in Lisbon, Madrid, Andalusia, València and Amsterdam (QA-584 to QA-586)

| | |
|---|---|
| Applied | 2026-11-29, to production, at the product owner's request ("Yes, add all sixteen"). One statement: two city rows, sixteen restaurants, their Selection entries and their cuisines |
| Migration | None. Data SQL only |
| Data file | `supabase/data/enrichment/editorial_selection/prepared_insert_20261129e.sql`. Evidence: `candidates_20261129e.csv` in the same folder |

**Added.** All `editorial_selection`, `michelin_stars` NULL, `selected_on` 2026-11-29.
- Lisbon: `rest_4240` Skizzo, `rest_4241` Familjen, `rest_4242` Da Noi, `rest_4243` Bono Lisboa (Place IDs, Google pins).
- Madrid: `rest_4244` Gioia (Italian 223), `rest_4245` Fismuler (Traditional Cuisine 314, Contemporary 170), `rest_4246` Sala de Despiece, `rest_4247` Tramo (Contemporary 170); CartoCiudad points, Place IDs.
- `rest_4248` La Bulla Gastrobar, Estepona, and `rest_4249` La Perla, Benalmádena: new `cities` rows Estepona and Benalmádena (ES, region NULL).
- Málaga: `rest_4250` Cávala (Creative 308), `rest_4251` Dynamit.
- València (the restaurants' row): `rest_4252` Haku (Japanese Contemporary 384), `rest_4253` Karak (Fusion 213; `property_name` One Shot Mercat 09), `rest_4254` Xanglot.
- Amsterdam: `rest_4255` Fyr, BAG point.
- Cuisines from MICHELIN where listed without a star; no award stored.

**Not added.** Belcanto (`rest_0324`), Blossom (`rest_1622`) and Cañabota (`rest_1629`): already in with MICHELIN stars.

**Before the write.** Highest code was 4239. No row shared a Place ID, phone or website domain. Within 150 m only Toki (`rest_1810`, Sagasta 28), a different venue. No Estepona or Benalmádena row existed. Step 1 was checked with `explain` first.

**Checked after the apply.** All sixteen in `editorial_selections` with `removed_on` NULL, in the cities above; seven cuisine rows.

**Found on the way.** QA-585: València exists twice in `cities`. QA-586: Cañabota's catalogue address (Orfila 3) against its own site (Orfila 1). Neither changed.

---

# 2026-11-29 — Mantelier Selection: InVINcible (Antwerp), Boon & de Koot and Wolf Atelier (Amsterdam) (QA-583)

| | |
|---|---|
| Applied | 2026-11-29, to production, at the product owner's request ("Yes, add all three"). One statement: three restaurants, their Selection entries and their cuisines |
| Migration | None. Data SQL only |
| Data file | `supabase/data/enrichment/editorial_selection/prepared_insert_20261129d.sql`. Evidence: `candidates_20261129d.csv` in the same folder |

**Added.** All `editorial_selection`, `michelin_stars` NULL, `selected_on` 2026-11-29.
- `rest_4237` InVINcible, Haarstraat 9, 2000 Antwerpen. Cuisines Modern Cuisine (395) and Creative French (350) from MICHELIN. Coordinates from the Flanders address register.
- `rest_4238` Boon & de Koot, Barentszstraat 171-173, 1013 NM Amsterdam. Cuisine Modern Cuisine (395). BAG point for 173.
- `rest_4239` Wolf Atelier, Westerdoksplein 20, 1013 AZ Amsterdam. Cuisine Modern French (241). Exact BAG point.
- All three are MICHELIN listed without a star; Boon & de Koot's Bib Gourmand is out of scope and not stored.

**Before the write.** Highest code was 4236. No row shared a phone or website domain, none within 150 m. Step 1 was checked with `explain` first.

**Checked after the apply.** All three in `editorial_selections` with `removed_on` NULL; cuisines as above.

**Still open.** QA-583: house numbers to confirm, no Place IDs.

---

# 2026-11-29 — Mantelier Selection: nine more in Amsterdam (QA-582)

| | |
|---|---|
| Applied | 2026-11-29, to production, at the product owner's request ("Yes, add all nine"). One statement: nine restaurants, their Selection entries and their cuisines |
| Migration | None. Data SQL only |
| Data file | `supabase/data/enrichment/editorial_selection/prepared_insert_20261129c.sql`. Evidence: `candidates_20261129c.csv` in the same folder |

**Why.** The product owner chose them for the Selection on 2026-11-29 ("Parea, Kai, Toscanini, Kaagman & Kortekaas, Cafe de Klepel en Massalia", then "Elan en Roux" and "Capri enoteca"); for Kai they picked "KAI, teppanyaki, Oud-West".

**Added.** All `editorial_selection`, `michelin_stars` NULL, `selected_on` 2026-11-29, city Amsterdam.
- `rest_4228` Parea, Eerste van der Helststraat 59-61, 1073 AD.
- `rest_4229` Kai, De Clercqstraat 81H, 1053 AG.
- `rest_4230` Toscanini, Lindengracht 75, 1015 KD.
- `rest_4231` Kaagman & Kortekaas, Sint Nicolaasstraat 43, 1012 NJ. Cuisine Farm to table (319) from MICHELIN.
- `rest_4232` Café de Klepel, Prinsenstraat 22, 1015 DD.
- `rest_4233` Restobar Massalia, Beukenplein 21, 1092 BB. Cuisines Greek (370) and French (197) from MICHELIN.
- `rest_4234` Élan, Frans Halsstraat 76, 1072 BV.
- `rest_4235` Roux, Westerstraat 132H, 1015 MP. Cuisine Modern Cuisine (395) from MICHELIN.
- `rest_4236` Enoteca Capri, Lindengracht 63, 1015 KC; Toscanini's wine bar, a separate venue with its own address, phone, site and Google listing.
- Addresses and phones from each venue's own site (Élan's phone from Google, QA-582), coordinates BAG points, Place IDs for all but Massalia.

**Before the write.** Highest code was 4227. No row shared a Place ID, phone or website domain. Within 150 m only Daalder (`rest_0783`, Lindengracht 90), a different venue. Step 1 was checked with `explain` first.

**Checked after the apply.** All nine in `editorial_selections` with `removed_on` NULL; cuisines on rest_4231, rest_4233 and rest_4235 as above.

**Still open.** QA-582.

---

# 2026-11-29 — Mantelier Selection: Sushi Oodo (Amsterdam) (QA-580)

| | |
|---|---|
| Applied | 2026-11-29, to production, at the product owner's request ("Yes, add it"). One statement: the restaurant and its Selection entry |
| Migration | None. Data SQL only |
| Data file | `supabase/data/enrichment/editorial_selection/prepared_insert_20261129b.sql`. Evidence: `candidates_20261129b.csv` in the same folder |

**Added.** `rest_4227` Sushi Oodo, Utrechtsestraat 33, 1017 VH Amsterdam, `editorial_selection`, `michelin_stars` NULL. Address, phone and website from the venue's own site; coordinates the BAG point for number 33.

**Before the write.** Highest code was 4226. No row shared its phone or website. Within 150 m: Spectrum (`rest_0144`), De Juwelier (`rest_0032`), CUE (`rest_0028`) and Bistro de la Mer (`rest_0013`), all different venues at other addresses. Step 1 was checked with `explain` first.

**Checked after the apply.** In `editorial_selections` with `removed_on` NULL and `selected_on` 2026-11-29.

**Still open.** QA-580: display name, Place ID.

---

# 2026-11-29 — Mantelier Selection: nine restaurants in Amsterdam, Rotterdam, Lisbon and Seillans (QA-573 to QA-578)

| | |
|---|---|
| Applied | 2026-11-29, to production, at the product owner's request ("Yes, apply all three"). One statement: the Seillans city row, nine restaurants, their Selection entries and their cuisines |
| Migration | None. Data SQL only |
| Data file | `supabase/data/enrichment/editorial_selection/prepared_insert_20261129.sql`. Evidence: `candidates_20261129.csv` in the same folder |

**Why.** The product owner chose them for the Selection on 2026-11-29 ("Oficio in Lissabon, Restaurant Heroine in Rotterdam, John Dory, Oocker, De Utrechtse Dwarstafel, wils cafe, Remouillage, hatsune, Umeno", then "Wils bakery cafe moet er nog bij" and Chez Hugo in Seillans).

**Added.** All `editorial_selection`, `michelin_stars` NULL, `selected_on` 2026-11-29.
- `rest_4218` John Dory, Prinsengracht 999, 1017 KM Amsterdam (QA-574).
- `rest_4219` Oocker, Frederiksplein 29H, 1017 XL Amsterdam.
- `rest_4220` Wils Bakery Café, Stadionplein 24, 1076 CM Amsterdam; a separate venue from Wils (`rest_0118`) in the same building. Cuisine French (197) from MICHELIN.
- `rest_4221` Remouillage, Trompenburgstraat 111, 1079 TV Amsterdam.
- `rest_4222` Hatsune, Beethovenstraat 180, 1077 JX Amsterdam.
- `rest_4223` Umeno, Agamemnonstraat 27, 1076 LP Amsterdam (QA-573: the venue writes 1076 JA).
- `rest_4224` Héroine, Kipstraat 12, 3011 RT Rotterdam. Cuisine Modern Cuisine (395) from MICHELIN.
- `rest_4225` Ofício, Rua Nova da Trindade 11K, 1200-301 Lisboa. Cuisines Traditional Cuisine (314) and Contemporary (170) from MICHELIN.
- `rest_4226` Chez Hugo, 4 Rue de l'Hospice, 83440 Seillans, with a new `cities` row Seillans (FR, region NULL like every French city) (QA-577).
- Addresses and phones from each venue's own site, checked against MICHELIN where listed and Google. Coordinates: BAG points for the Dutch venues, the BAN point for Chez Hugo, MICHELIN's for Ofício. Place IDs for Remouillage, Hatsune, Umeno and Héroine, each opened back on the matching Google listing; none yet for the other five.
- Wils Bakery Café, Héroine and Ofício are MICHELIN listed without a star; no award is stored (QA-578).

**Not added.** La Dame de Pic London, closed 15 February 2025 (QA-576). De Utrechtse Dwarstafel, held: no exact BAG point and no 2026 sign it is open (QA-575).

**Before the write.** Highest code was 4217. No row shared a Place ID, phone or website domain. Within 150 m only Wils (`rest_0118`) and Zoldering (`rest_0122`, Utrechtsestraat 141), both different venues. No Seillans row existed. Step 1 was checked with `explain` first.

**Checked after the apply.** All nine in `editorial_selections` with `removed_on` NULL; cuisines on rest_4220, rest_4224 and rest_4225 as above.

**Still open.** QA-573, QA-574, QA-575, QA-577. None has photos yet.

---

# 2026-11-25 — Mantelier Selection: Candeal (Marbella) and Onglet (Maastricht) (QA-563, QA-564)

| | |
|---|---|
| Applied | 2026-11-25, to production, at the product owner's request ("Yes, apply"). One statement: both restaurants, their Selection entries and their cuisines |
| Migration | None. Data SQL only |
| Data file | `supabase/data/enrichment/editorial_selection/prepared_insert_20261125.sql`. Evidence: `candidates_20261125.csv` in the same folder |

**Why.** The product owner chose both restaurants for the Selection on 2026-11-25.

**Added.**
- `rest_4216` Candeal, Plaza Blas Infante 1, 29601 Marbella. Address and phone from MICHELIN, matching Google; coordinates are Google's pin.
- `rest_4217` Onglet, Wycker Brugstraat 27, 6221 EB Maastricht. Address, phone and website from the venue's own site, matching MICHELIN; coordinates are the BAG point.
- Both are `editorial_selection` with `michelin_stars` NULL. Each is in the MICHELIN Guide without a star or Bib Gourmand, read 2026-11-25.
- Cuisines from MICHELIN: Candeal is Creative (308) and Mediterranean Cuisine (392); Onglet is Modern Cuisine (395).
- Place IDs were converted from the Google records' feature ids and opened back in Google Maps.

**Before the write.** Highest code was 4215. No row shared a Place ID, phone or website. The only row within 150 m was Studio (`rest_0101`, Kesselskade 66), a different venue. Step 1 was checked with `explain` first.

**Checked after the apply.** Both rows are in `editorial_selections` with `removed_on` NULL and `selected_on` 2026-11-25. `cuisine_id` was set from position 1.

**Still open.**
- QA-563: Google has one record for Onglet's shop and restaurant, categorised "Slagerij". Onglet's Instagram is not linked from its site and is left blank.
- QA-564: Candeal's own site gives no address or phone.
- Neither has photos yet.

---

# 2026-11-22 — MICHELIN Czechia 2027: four new Prague stars (QA-537–QA-539)

| | |
|---|---|
| Applied | 2026-11-22, to production, at the product owner's request ("Ja, pas prepared_cz_2027.sql toe op productie."). One transaction, every guard and post-condition passed |
| Migration | None. Data SQL only |
| Data file | `supabase/data/enrichment/michelin_cz_2027/prepared_cz_2027.sql`. Evidence: `candidates.csv` in the same folder |

**Why.** The product owner reported four new Prague one-stars on 2026-11-22. They come from MICHELIN's second national Czech selection, announced 2026-11-20, and MICHELIN dates every star in it 2027. So this is a new edition for all of Czechia, not four extra rows.

**Source.** MICHELIN's live Czech list (`/en/cz/restaurants/all-starred`, read 2026-11-22) has 13 starred restaurants: Papilio with two stars and 12 with one. Every restaurant page carries `dateAwarded` 2027. The nine already in the catalogue keep their stars.

**Changed.**
- `rest_4100`–`rest_4108`: the 2026 star row was closed and a current 2027 row opened with the same value.
- Added `rest_4212` Zlatá Praha, `rest_4213` Taro, `rest_4214` Salabka and `rest_4215` Reason. All are in Prague with one star and a 2027 award row, `announced_on` 2026-11-20.
- For the new rows, address, phone and Instagram come from each venue's own site, and the coordinates are MICHELIN's pin. The Place IDs were taken from the Google records' feature ids and opened back in Google Maps to confirm each venue (3 to 53 m from the pin).
- Zlatá Praha is linked to `hotel_3105` Fairmont Golden Prague (`exact`). It is the hotel's rooftop restaurant at the same address, 6 m away.

**Before the write.** The nine were at their expected stars. Nothing in production was within 50 m of a new row, and none shared its code, Place ID or MICHELIN URL.

**Checked after the apply.** Czechia is 1 two-star and 12 one-stars, each with exactly one current star row, from 2027. The 2026 rows remain as history. The hotel link is present. `restaurants_full` serves the four new rows to `anon`.

**Still open.**
- QA-538: Taro's phone has only MICHELIN as a source and is left NULL.
- QA-539: `announced_on` is the press release date. The ceremony may have been the evening before.
- None of the 13 Czech restaurants has MICHELIN cuisines yet. That is a separate pass.

---

# 2026-11-22 — Mantelier Selection: four Amsterdam restaurants (QA-534–QA-536)

| | |
|---|---|
| Applied | 2026-11-22, to production, at the product owner's request ("Ja, schrijf alle vier naar productie als Mantelier Selection."). One statement |
| Migration | None. Data SQL only |
| Data file | `supabase/data/enrichment/editorial_selection/prepared_insert_20261122.sql`, step 1. Evidence: `candidates_20261122.csv` in the same folder |

**Why.** The product owner asked on 2026-11-22 for Mont Blanc, Troef and Dame aan de Kade to join the Selection, then for Camarat (Amsterdam Noord).

**Added.** `rest_4208` Mont Blanc, `rest_4209` Troef, `rest_4210` Dame aan de Kade and `rest_4211` Camarat. All four are in Amsterdam (`3736b37d-…`), NL, with `inclusion_reason` `editorial_selection`, `michelin_stars` NULL and `status` `open`. Each has a current `editorial_selections` row with `selected_on` 2026-11-22. Troef also has one `restaurant_cuisines` row, `michelin` position 1, Modern French (241).

**Source.**
- Name, phone, website and Instagram come from each venue's own site.
- Each address is backed by a municipal licence notice that names the venue at that address. The coordinates are its BAG address point (PDOK).
- Each Google record sits 2 to 20 m from the BAG point. Its Place ID was taken from the record's feature id and opened back in Google Maps to confirm the venue.
- Mont Blanc and Troef are in the MICHELIN Guide without a star or Bib Gourmand (MICHELIN's own pages, 2026-11-22). They enter through the Selection only, with no `michelin_url`, like Tacite and Petit Péché.

**Before the write.** Nothing was in production within 150 m, and no row had the same Place ID, website or phone. Never matched on name. The highest code was `rest_4207`. These codes were claimed in the shared notes before the write.

**Checked after the write.** All six current Selection rows read back, the four new ones carrying exactly the staged values. `restaurants_full` returns them in Amsterdam, NL. The app's own Selection query, run as `anon` over REST, returns all six, newest first. Troef's `cuisine_id` is 241, set by the cuisine trigger. The restaurants total is 3641, up from 3637.

**Still open.**
- QA-536: Mont Blanc's cuisine is held back. MICHELIN's "Savoyard" is not in the cuisines vocabulary.

**Near-miss.** QA-535: Google and every review site give Camarat's address as Gedempt Hamerkanaal 4, 1021 KL, and that address does not exist in BAG. Taking the consensus would have stored an address nobody can find. The municipality's permit gives Johan van Hasseltweg 51, 1021 KN.

---

# 2026-11-20 — Seed restaurant coordinates (QA-530–QA-533)

| | |
|---|---|
| Applied | 2026-11-20 10:14, to production, at the product owner's request ("Apply prepared_seed_location_corrections.sql to production"), from `claude/trip-map-positions`. One transaction, every guard passed |
| Migration | None. Data SQL only |
| Data file | `trip_map_location_audit/prepared_seed_location_corrections.sql`, one transaction. It moves `location` for 101 restaurants (88 NL, 13 in ES, FR, GB, IT, PE, SE, US); no other column changes. Evidence: `seed_coordinates_staged.csv`, `README.md`, `research/` |

**Why.** On 2026-11-20 the product owner reported that trip-map pins don't always land in the right place. The app-side cause was places at one address hiding each other (fixed in the app; see `docs/Plannnig/CHANGELOG.md`). The data-side cause is the original seed restaurants, `rest_0001`–`rest_0143`. Their coordinates are rounded to at most 4 decimals and sit a median 752 m from the venue: 45 are more than 1 km off, and `rest_0050` is 9.2 km off.

**Source.**
- Each venue's current address was confirmed by its own website plus the MICHELIN Guide, or World's 50 Best where MICHELIN has no guide.
- Each confirmed address was then geocoded to one building:
  - in NL, the BAG address point (PDOK Locatieserver), on exact postcode and house number with the street name checked;
  - elsewhere, the OpenStreetMap object with the same house number and postcode.
- 27 Dutch rows were verified at their stored address without research. 26 had the BAG point plus an OSM venue of the same name within 150 m; `rest_0055` matched on BAG street, number and postcode alone.
- Never matched on name: every row is keyed on its code, its country and its current name.

**Guards.** Each code must still carry the expected name and country. A point moves only while the row still holds the old point, within 5 m. A row at neither the old nor the new point aborts the transaction, and so does any count other than 101 rows ending at the new point.

**Dry run.** Read-only against production, 2026-11-20: all 101 codes still match on name and country, all 101 still hold the old point, and none is at the new point yet.

**Checked after the apply.** Same read-only check: all 101 rows are now at the new point and none at the old one. 101 seed rows have `updated_at` from the apply. 18 seed rows still carry a point with at most 4 decimals, and they are exactly the QA-531 held-back set. `restaurants_full` serves the new point (`rest_0037` De Librije: 52.5153648, 6.0978784, Spinhuisplein 1).

**Also settles.** The Vyn half of QA-403: `rest_0142`'s new point is 44 m from MICHELIN's pin.

**Still open.**
- QA-531: 18 rows held back, each with its reason.
- QA-532: the stored addresses are mostly wrong too, and this file leaves the `address` column alone.
- QA-533: moves, announced moves, a closure and a rename found during the research.

**Near-miss.** The first automated pass trusted the stored address and found 33 Dutch rows "conflicting" with an OSM venue of the same name. Those conflicts were stale addresses, not stale OSM: De Librije's stored Broerenkerkplein is its former location. Resolving them by picking either side would have put a pin back in the wrong place. Researching the current address first is what fixed them.

---

# 2026-11-16 — Guía Repsol 2026, 2 and 3 Soles, in the shared guide tables

| | |
|---|---|
| Applied | 2026-11-16, to production, at the product owner's request ("Ja, pas Guía Repsol 2 en 3 Soles (159 restaurants) toe op productie"), from `claude/guide-inventory` |
| Migration | None. Data SQL only, into the tables of `20261101410000` |
| Data | `guia_repsol_2026/prepared_guia_repsol_2026_import.sql`, one transaction: 1 guide (`guia_repsol`, tiers "1 Sol / 2 Soles / 3 Soles"), 159 `guide_awards`, 159 `guide_venue_links` keyed on Repsol's ficha id, 1 `guide_coverage` (ES, partial) |

**Source.** guiarepsol.com only, read 2026-11-16: the official 2026 Soles list (46 / 173 / 589, gala 2026-02-16) and each restaurant's ficha (address, coordinates, phone, website). Matched on code + country by phone, website or location across the Spanish catalogue, never name; per-entry basis in `repsol_2026_matches.csv`.

**Result.** 3 Soles: 46 of 46. 2 Soles: 113 of 173; 57 not in the catalogue (listed, not added), 2 held back (La Gaia, Poemas by Hermanos Padrón), 1 not staged (Béns d'Avall, marked closed). 1 Sol not loaded: its fichas were not read before Repsol's bot protection blocked further requests.

**Checked after the apply:** 46 + 113 rows; the (tier, code, country) set read back is identical to the CSV; 159 links; `guide_awards_current` returns 159; the coverage note reads as staged.

**Not checked / near-miss:** Repsol swaps latitude and longitude on 61 fichas; compared swapped back. `supabase migration list --linked` shows `20261101420000`–`20261101450000` on remote and not on this branch: applied by other sessions after this branch's last sync, not by this apply.

---

# 2026-11-16 — Regional 50 Best lists in the new shared guide tables (QA-490, QA-491)

| | |
|---|---|
| Applied | 2026-11-16, to production, at the product owner's request ("Ja, pas de migratie en de 111 rankings toe op productie"), from `claude/guide-inventory` |
| Migration | `20261101410000_add_shared_guide_tables.sql`: `guides`, `guide_awards`, `guide_venue_links`, `guide_coverage`, view `guide_awards_current`. Ledger 154/154, local and remote in agreement |
| Data | `regional_50_best/prepared_regional_50_best_import.sql`, one transaction: 3 guides, 111 `guide_awards`, 111 `guide_venue_links`, 3 `guide_coverage` |

**Source.** the50.com only, read 2026-11-16: Asia's 50 Best 2026 (100 entries), North America's 50 Best 2026 (50), Latin America's 50 Best 2025 (100; the 2026 list follows on 1 December). Matched on code + country, with website, phone or address from the publisher's venue or discovery page, or an existing 50 Best rank on the row; per-entry basis in `regional_50_best_matches.csv`.

**Result.** Asia 51 ranked, 46 not in the catalogue, 3 held back (QA-490: Meet the Bund, Co-, Vea). North America 32 and 18. Latin America 28 and 72. Restaurants not in the catalogue were not added: a regional ranking does not make a restaurant eligible. `worlds_50_best`, `award_history` and `gault_millau_awards` were not touched.

**Checked after the apply:** 51 / 32 / 28 rows; the (guide, rank, code, country) set read back from production is identical to the CSV; 111 links; coverage `partial` for Asia, `complete` for the other two; `guide_awards_current` returns 111; RLS on, four read policies, `anon` may select and may not insert.

**Not done on purpose:** the stale-looking addresses of eight matched restaurants (QA-491) are logged, not corrected. Nothing reads these tables in the app or the site yet.

**Near-miss:** the worktree held neither `20261101390000` (50 Best 2026) nor `20261101400000` (booking windows), both already applied from other branches, so `db push` would have refused. Both files were copied unchanged from their own branches before the push, and the ledger was checked to show `20261101410000` as the only pending migration.

---

# 2026-11-16 — An event's "website" was a PDF (QA-495)

| | |
|---|---|
| Applied | 2026-11-16, to production, at the product owner's request ("Haal de website van het Château d'Yquem-evenement weg (official_url leeg maken) en leg het vast in de logs"), from `claude/site-next-signin` |
| Migration | None. Data SQL only; the ledger doesn't change |
| SQL | `supabase/data/enrichment/events/qa495_yquem_official_url/prepared_qa495_clear_official_url.sql`: one row, only while it held exactly the old value |
| Row | `events` 2c1f25cd-d160-58ef-af05-25188dc4fd9c, Château d'Yquem Wine Dinner with Chef Anne-Sophie Pic, Le Normandie, Mandarin Oriental Bangkok, 18 November 2026 |
| Change | `official_url` from a Frontify asset link (`cdn-assets-dynamic.frontify.com/4001946/…`, a 7 MB `application/pdf`) to NULL |

The product owner saw it on the hidden site as "Event website →"; the app shows the same field the same way. The link is Mandarin Oriental's own file, probably the menu, but it isn't a page about the event. No such page was found on 2026-11-16: Mandarin Oriental has only the restaurant's page (Anne-Sophie Pic at Le Normandie), and putting that in its place would have made the link about something else. So the value is cleared, not replaced.

**Checked:** the SQL was run twice against a local stack first (first run cleared one row, second refused with "matched 0"); in production a snapshot before (`before_20261116.json`) and after (`after_20261116.json`) shows only `official_url` changed, `moderation_status` still `published`. The event now shows no website link; it had no ticket link either.

**Not checked:** whether other events hold file links instead of pages. A scan of `events.official_url` and `ticket_url` for asset hosts and file types would answer it.

---

# 2026-11-16 — The 50 Best Restaurants 2026, complete; 2025 No. 94 (QA-194, QA-473–QA-476)

| | |
|---|---|
| Applied | 2026-11-16, to production, at the product owner's request ("Ja, pas migratie 20261101390000 en prepared_w50b_2026_import.sql toe op productie"), from `claude/w50b-2026` |
| Migration | `20261101390000_add_w50b_2026_cities`: city Kasauli (IN). Ledger 151 → 152, local and remote in agreement |
| Data | `worlds_50_best_2026/prepared_w50b_2026_import.sql`, one transaction: 8 restaurants, 4 `award_history` rows, 102 `worlds_50_best` rows |
| Evidence | `worlds_50_best_2026/W50B_2026_REPORT.md`, `w50b_2026_matches.csv` (source URL per rank), `w50b_2026_new_restaurants.csv` (source per field), `LOCAL_TEST.md` |

**Source.** The official list only, the50.com (list/1-50 and list/51-100, Best of the Best, previous-list/2025), read 2026-11-16. From 2026 the organisers call it "The 50 Best Restaurants"; same list, same 1–100 shape (QA-475, a label question for the product).

**Matching.** On `restaurant_code` + country, never name. 92 entries matched an existing row: 80 because the row already carries 50 Best ranks in the same city, 12 by comparing the address on 50 Best's own page with ours. No lookup returned a wrong record. Two addresses differ inside 50 Best's own data without changing the match (Ling Long, Lamdre; QA-474).

**Added: 8 restaurants (QA-473, closed).** `rest_4200`–`rest_4207`: Naar (Kasauli), Nelita (São Paulo), Seroja (Singapore, 2★), Eatanic Garden (Seoul, 1★), Mosu (Seoul, 2★), Baan Tepa (Bangkok, 2★), Khufu's (Giza), Fauna (Valle de Guadalupe). Stars only from each one's own MICHELIN page, with the year it shows: 2026, except Baan Tepa at 2027, the Thailand guide its page already shows (the six Thai rows already in production are still at 2026). Nelita is listed without a star and Fauna is Bib Gourmand only: `michelin_stars` NULL, `inclusion_reason = 'worlds_50_best'`, as for Naar and Khufu's. Josun Palace, Amaya and Bruma Wine Resort are not in `hotels`, so `property_name`.

**Rankings.** 2026: 50 `top_50`, 50 `extended_51_100`, and the hall-of-fame row for Maido (`rest_0134`), 2025's No. 1, in the year it entered, as Disfrutar (2025) and Central (2024). 2025: No. 94 Meet the Bund (`rest_2739`), the row held back on 2026-10-28 because the staged record was M on the Bund; the real venue was since added by the MICHELIN China pass and its address equals 50 Best's (QA-194, closed). 2025 is now 100 of 100.

**Checked after the apply**, directly on production: `restaurants` 3629 → 3637, `award_history` 5891 → 5895, `worlds_50_best` 975 → 1077. 2026 holds 50 / 50 / 1 and 2025 100 ranked. The 100 (rank, code, country) triples read back equal `w50b_2026_matches.csv`. `restaurants_full` gives 100 current ranks (2026 is now `max(year)`), 8 hall-of-fame restaurants, Asador Etxebarri at 1, Aponiente at 100; the 8 new rows read back with the CSV's stars, award year, property, point and phone, all `open`.

**Not done (QA-476, open):** no Google Place ID on the 8 new rows. Naar's point rests on one source (its own map link to Amaya). Fauna's point is MICHELIN's pin, 1.2 km from Bruma's own map link, unsettled. Fauna's phone is NULL: three sources, three numbers.

**Effect.** The 17 restaurants ranked in 2025 but not in 2026 no longer show a current rank; their history rows stay. The app's guide and the hidden site take 2026 from the data, with no code change.

---

# 2026-11-05 — Greece and 41 countries: Place IDs, phones and websites (QA-431, QA-464–QA-471)

| | |
|---|---|
| Applied | 2026-11-05, to production, at the product owner's request, following `APPLY_2026-11-05.md`, from `claude/world-contact-gaps` |
| Migration | None. Data SQL only; the ledger doesn't change |
| Greece (QA-431) | `michelin_gr/qa431/prepared_gr_qa431_fill.sql`: 86 Place IDs, 71 phones, 65 websites. Nothing of it was filled at the start |
| World round | `world_contact_gaps/prepared_<cc>_contact_fill.sql`, 41 files, each one transaction, no failure: 300 Place IDs, 394 phones, 262 websites |

**Checked after the apply**, row by row against a read-only snapshot taken just before it:

- 5769 rows compared across `restaurants` and `hotels`; none added or removed; no name or country changed.
- 1178 fields changed, exactly the 1178 the files name, each to the file's value. No value was overwritten.
- Per country and table, the empty counts fell by exactly the number filled. The world totals per country equal `progress.csv`.
- No duplicate Place ID within a table.

**Not done on purpose:** the Greek addresses (QA-432) and the Selene/Botrini's links (QA-433), which need separate approval. The findings logged as QA-464–QA-471 stay open: this pass filled empty fields only and changed no status, address, location or existing value.

**Not checked:** `export_world_contact_gaps_query.sql` was not rerun; the row-by-row comparison stands in for it. Whether each phone or website is still right today was not retested: the evidence is the research in the CSVs.

**Near-miss:** this pass and the Egypt pass, on separate branches, both took QA-460 for different findings. Egypt keeps it, being first in `main` and quoted in its applied SQL; the Greek finding (Elix, Olea, Palladium) is now QA-472. Found at the merge, 2026-11-05.

---

# 2026-11-04 — Egypt: MICHELIN Key hotels 2026 (QA-460)

| | |
|---|---|
| Applied | 2026-11-04, to production, at the product owner's request, from `claude/michelin-eg-2026` |
| Migration | `20261101370000_add_eg_2026_country_and_cities.sql` (country EG, 7 towns). Plain `supabase db push --linked`; ledger 149 → 150, local and remote in agreement |
| Data file | `michelin_eg_2026/prepared_eg_2026.sql`. One transaction, every check passed |
| Rows | 13 Key hotels (`hotel_3121`–`hotel_3133`), `guide_year` 2026, announced 2026-09-18. Production held no Egyptian row before |

**Checked after the apply**, row by row against `michelin_eg_2026/eg_key_hotels_2026.csv` (fresh export `_source/production_after_apply_20261104.json`): all 13 carry the staged name, Key, town, address, MICHELIN URL, pin and one current award row. Keys 0/2/11, equal to MICHELIN's live listing and its global Key article (Egypt 13). Totals moved by exactly the staged amounts: hotels +13, award rows +13, cities +7, countries +1.

**Not written (QA-460):** no Place ID, phone or website. MICHELIN has no star listing for Egypt, so no restaurants and no links. MICHELIN's postal code 99999 on the St. Regis and the URL in Giza Palace's telephone field are left out.

---

# 2026-11-04 — Nine European countries: MICHELIN stars and Key hotels (QA-450–QA-459)

| | |
|---|---|
| Applied | 2026-11-04, to production, at the product owner's request, from `claude/michelin-europe9-2026` |
| Countries | CZ, HR, SI, HU, MT, LT, LV, EE, RS |
| Migration | `20261101300000_add_europe9_2026_countries_and_cities.sql` (4 countries, 35 towns). Plain `supabase db push --linked`; ledger 143 → 144, local and remote in agreement. New countries: CZ, EE, LT, LV |
| Data file | `michelin_europe9_2026/prepared_europe9_2026.sql`. One transaction, every check passed |
| Rows | 54 starred restaurants (`rest_4100`–`rest_4153`), 21 Key hotels (`hotel_3100`–`hotel_3120`), 3 hotel links, 4 `property_name`, `michelin_url` filled on 5 restaurants and 16 hotels |
| Corrections | `hotel_277` Párisi Udvar 2 → 1 Key in place, the stored value matching no edition (QA-451). `hotel_280` The Bristol Belgrade 1 → 2, `hotel_260` Villa Dubrovnik 1 → 2, `hotel_267` Palace Elisabeth Hvar 2 → 1: launch row relabelled 2025, new 2026 row (QA-452, QA-454). `hotel_301` Peterc and `hotel_305` Nebesa lost their Key and stay, per QA-387 (QA-453). `rest_0427` Platán Gourmet: permanently closed, stars NULL, 2 stars kept as 2025 (QA-450) |

**Checked after the apply**, row by row against `michelin_europe9_2026/controle/` (fresh export `_source/production_after_apply_20261104.json`):

- All 119 rows carry the staged award, MICHELIN URL and current award row; new rows also the staged name, town, address, pin and, for restaurants, phone, website and `property_name`. No difference.
- Stars and Keys (3/2/1) equal MICHELIN's live selection: CZ 0/1/8, 0/1/10; HR 0/1/13, 1/1/10; SI 1/1/8, 0/1/4; HU 0/1/8, 0/2/10; MT 0/1/6, 0/1/5; LT 0/0/4, 0/0/2; LV 0/0/2, 0/0/3; EE 0/1/1, 0/1/1; RS 0/0/2, 0/1/3.
- Totals moved by exactly the staged amounts: restaurants +54, hotels +21, award rows +81, cities +35, countries +4, links +3.

**Decided by the product owner:** new rows take the MICHELIN page's year, so Hungary 2025 and the others 2026; Stand stays on `guide_year` 2026 (QA-455). Towns keep MICHELIN's spelling: Sibenik, Porec, Korcula, Lasko, Carlsbad (QA-458).

**Platán Gourmet:** MICHELIN announced no loss and the closing date is unknown, so the current 2026 row has a NULL value and NULL `announced_on`, and `status_since` is NULL. The closure rests on the venue's own site. Its link to `hotel_268` stays.

**Not written:** Demo, Vilnius: MICHELIN's article of 5 Jun 2026 gives it a star, but the live list does not and the page gives 404 (QA-456). No Place ID on any new row; no phone or website on new hotels; 9 restaurant phones and 3 restaurant websites unconfirmed (QA-457). Six restaurants where MICHELIN does not name the host hotel (QA-459).

**Near-miss:** comparing Key tiers per country hid Croatia's two changes, which cancel out. Only the per-hotel comparison found them (QA-454).

---

# 2026-11-04 — Greece: stars 2027 and Key hotels 2026 (QA-430–QA-435)

| | |
|---|---|
| Applied | 2026-11-04, to production, at the product owner's request, from `claude/michelin-gr-2026` |
| Migration | `20261101290000_add_gr_cities.sql` (20 towns). Plain `supabase db push --linked`; ledger 142 → 143, local and remote in agreement. Cities: GR 1 → 21 |
| Data file | `michelin_gr/prepared_gr_2027.sql`. One transaction, every check passed |
| Rows | 20 starred restaurants (`rest_4000`–`rest_4019`), `guide_year` 2027, announced 2026-10-23; 73 Key hotels (`hotel_3000`–`hotel_3072`), `guide_year` 2026, announced 2026-09-18; 1 hotel link (Pelagos → `hotel_716`); 6 `property_name` |
| Corrections | `hotel_716` Four Seasons Astir Palace had no award row; a 2026 row with 3 Keys is added (QA-434). No earlier year is asserted |

**Checked after the apply**, row by row against `michelin_gr/gr_control.csv` (fresh export `michelin_gr/_source/production_after_apply_20261104.json`):

- **GR:** stars 0/1/19, Keys 1/9/64, equal to MICHELIN's live selection, its press release of 23 Oct 2026 and its global Key article (Greece 74).
- Every row has exactly one current award row equal to its value.
- All 94 rows carry the staged name, award, MICHELIN URL and pin. `hotel_716` keeps its stored point, 57 m from MICHELIN's pin, on purpose.
- Totals moved by exactly the staged amounts: restaurants +20, hotels +73, award rows +94, cities +20, links +1.

**World's 50 Best:** no Greek restaurant on ranks 1–100 of the list shown on the50.com. On the 2026 hotel list only `hotel_716`, rank 27, already stored.

**Decided by the product owner:** Crete stays as the town where MICHELIN's locality is the island; Kastri and Mouzaki come from the address where the locality is a region (QA-432); Tudor Hall's `property_name` King George rests on the restaurant's own site (QA-433).

**Still open:**

- **QA-431:** no Place IDs for the 93 new rows, no phone or website for the new hotels, four restaurant phones left blank, and `hotel_716`'s phone conflict.
- **QA-432:** addresses written as MICHELIN gives them, including probable errors.
- **QA-433:** Botrini's Santorini and Selene are not linked to a Katikies hotel.
- **QA-435:** Spondi's 2013 rank, `hotel_716`'s 2023 rank, and whether a 2026 restaurant list exists.

---

# 2026-11-01 — Poland and Türkiye stars and Key hotels 2026 (QA-404–QA-410)

| | |
|---|---|
| Applied | 2026-11-01, to production, at the product owner's request, from `claude/michelin-pl-tr-2026` |
| Migration | `20261031180000_add_pl_tr_2026_cities.sql` (14 towns). Plain `supabase db push --linked`; ledger 126 → 127, local and remote in agreement. Cities: PL 8 → 13, TR 2 → 11 |
| Data file | `michelin_pl_tr_2026/prepared_pl_tr_2026.sql`. One transaction, every check passed |
| Rows | 23 starred restaurants (`rest_3901`–`rest_3923`); 25 Key hotels (`hotel_2901`–`hotel_2925`); 2 hotel links; 2 `property_name` |
| Corrections | Araka 2 → 1 star (QA-404). PL Keys corrected in place to 2026 (QA-405): Jaskółka 1 → 2, Zamek Łeba 2 → 1, Altus Palace 2 → 1, Bristol 2 → 1. Jaskółka and Bristol without a 2025 source, by the product owner's decision. Four restaurant locations and addresses moved to MICHELIN's pin (QA-406). 5 `michelin_url` values moved to MICHELIN's current pages |

**Checked after the apply**, row by row against `pl_tr_restaurants_2026.csv` and `pl_tr_key_hotels_2026.csv` (fresh export `_source/production_after_apply_20261101.json`):

- **PL:** stars 0/1/10, Keys 0/5/9.
- **TR:** stars 0/2/15, Keys 1/3/19.

Both equal MICHELIN's live selection and its global Key article (PL 14, TR 23). Every row has exactly one current award row equal to its value. The untouched hotels (`hotel_758`, `hotel_783`, the unchanged PL Key hotels) are identical to the export.

**Still open:**

- **QA-406:** the stored Place IDs of Araka, Sankai and Turk Fatih Tutak may belong to their pre-move record.
- **QA-407:** no Place IDs for the new rows, and no phone or website for the new hotels.
- **QA-408:** four phones left blank, and Neolokal's stored phone differs from MICHELIN's.
- **QA-409:** Maçakızı has no award rows.
- **QA-410:** town choices.

---

# 2026-11-01 — Portugal stars and Key hotels 2026 (QA-398, QA-399)

| | |
|---|---|
| Applied | 2026-11-01, to production, at the product owner's request, by runbook `supabase/data/enrichment/APPLY_2026-11-01.md` from `claude/lucid-rubin-us4we5` |
| Migrations | `20261031160000_add_pt_2026_star_cities.sql` (24 towns), `20261031170000_add_pt_key_hotel_cities.sql` (25 towns). Plain `supabase db push --linked`; ledger 124 → 126, local and remote in agreement. PT cities 1 → 50 |
| Data files | `michelin_keys_pt_2026/prepared_pt_key_hotels_2026.sql`, then `michelin_pt_stars/prepared_pt_stars_2026.sql`. One transaction each, every check passed |
| Rows | 69 Key hotels (`hotel_2810`–`hotel_2878`); 52 starred restaurants (`rest_3761`–`rest_3812`) with 16 Key-hotel links and 4 `property_name` |

**Checked after the apply:** PT Key hotels 3/2/1 = 2/14/53, with 65 Place IDs, 64 phones and 65 websites; PT restaurants 0/9/44, as `michelin_pt_stars/README.md` expects; 52 new restaurant codes.

**Still open:** QA-398 (A Cozinha do Paço, Herdade do Esporão, Éon: Place ID / phone), QA-399 (four Key hotels' Place IDs and towns).

---

# 2026-11-01 — CH, AT and Nordics: Google Place IDs (QA-400–QA-403)

| | |
|---|---|
| Applied | 2026-11-01, same runbook and branch |
| Data file | `michelin_ch_at_nordics/prepared_ch_at_nordics_stars.sql`. Fill-only, one transaction, every check passed |
| Rows | From 256 staged rows: 250 Place IDs, 13 phones, 1 website, 1 `property_name`. No star changes |

**Checked after the apply** (restaurants with a Place ID / total): CH 132/134, AT 94/99, DK 41/41, NO 21/21, SE 24/24, FI 8/8, IS 3/3. The runbook expected AT 91/99: this file brings AT to 91, and `europe_gaps/prepared_at_gap_fill.sql` (run after it, fill-only, with its own uniqueness check) filled three Austrian restaurants this file didn't stage. Not an error; the expectation counted one file.

**Not decided in this apply** (product owner's call, reported only): QA-400 / QA-362 the Swiss two-stars that are offline now, including La Brezza Ascona — Switzerland's 2026 edition is announced on 2 November 2026; QA-401 / QA-363 Aloë (SE), likely out of 2026; QA-402 La Brezza Arosa's and Döllerer's stored Place IDs differ from the search result; QA-403 Vyn's stored point 2.4 km off, Gründler's record at the corrected location.

---

# 2026-11-01 — Europe gap fill and location corrections (QA-392–QA-397)

| | |
|---|---|
| Applied | 2026-11-01, same runbook and branch, after the files above |
| Data files | 27 `europe_gaps/prepared_<cc>_gap_fill.sql` (AD AT BE CH DE DK ES FI FR GB GR HR HU IE IS IT LU MC ME MT NL NO PL PT RS SE SI), then `europe_gaps/prepared_location_corrections.sql`. One transaction each, fill-only except the corrections; none aborted |
| Rows | Gap files, from 1,873 staged rows: 1,606 Place IDs, 347 phones, 831 websites. Corrections: 18 coordinates (each guarded on the old point within 5 m) and 12 Place IDs |

See `europe_gaps/README.md` for the per-country table.

**Still open:** QA-392 (six French restaurants likely closed), QA-393 (French hotel pins still off), QA-394 (French Place IDs not found), QA-395 (Google marks five BE/DE records closed permanently), QA-396 (pins outside France still off), QA-397 (two restaurants whose only Google record is their hotel's).

---

# 2026-10-31 — MICHELIN Key hotels 2026: Italy, Spain, Germany, Belgium, the Netherlands, Luxembourg (QA-383–QA-391)

| | |
|---|---|
| Applied | 2026-10-31, to production, at the product owner's request, from `claude/epic-lumiere-18d5b4` |
| Migration | `20261031150000_add_it_es_de_benelux_key_hotel_cities.sql` (27 towns). Plain `supabase db push --linked`; ledger 123 → 124, local and remote in agreement |
| Data file | `michelin_keys_it_es_de_benelux_2026/prepared_keys_it_es_de_benelux_2026.sql` (evidence: `match_report.csv`, `<cc>_key_hotels.csv`, `decisions.json`, `README.md`). One transaction, every check passed |
| Rows | 109 hotels added (`hotel_2701`–`hotel_2809`); 17 Key changes; 15 Key corrections; 18 Keys lost; 5 missing Key rows written. No restaurant, link or `property_name` touched |

Source: guide.michelin.com only — every Key card of the six country hotel listings (`data-distinction`), every Key hotel's own page (JSON-LD `award`, address, pin), and MICHELIN's Key articles for 2024, 2025 and 2026. Identity was MICHELIN's numeric hotel id in the stored `michelin_url`, never a name; all 424 stored hotels in these countries carry one. A re-export just before the apply was identical to the one the file was built from.

- **Key changes (QA-383, 17):** the stored Key equalled the hotel's entry in MICHELIN's own 2025 country article, so the launch row (labelled 2026) held 2025 — the QA-217 collision, for Keys. Relabelled 2025 and closed, 2026 row written (`announced_on` 2026-09-18). IT 6, ES 2, DE 8, BE 1.
- **Key import errors (QA-384, 15):** the stored Key matched no edition — MICHELIN's 2024 and 2025 articles and the 2026 page agree with each other and not with production (Hassler Roma and Le Sirenuse stored 2, MICHELIN 1 throughout; Borgo San Felice stored 1, MICHELIN 2; Torre del Marqués stored 2, MICHELIN 3; …). Corrected in place to 2026. IT 10, ES 5.
- **Keys lost (QA-387, 18):** live MICHELIN page, no award in 2026; each held its stored Key in 2025. By the product owner's decision of 2026-10-31 the hotels **stay**, as a restaurant that loses its stars does: launch row relabelled 2025 and closed, current 2026 row with NULL, `michelin_keys` NULL, links kept. IT 1, ES 5, DE 12 (Hotel de Rome, two Keys, among them). `CLAUDE.md` hotel-scope rule 1 revised the same day; this folder's `DATABASE_ARCHITECTURE.md` still carries the old wording.
- **New hotels (109, QA-385):** name = page `h1`; address, pin and URL = page JSON-LD. Website, phone and Place ID NULL. Towns as the page prints them (QA-386), except The Florentin → "Frankfurt am Main" and Weissenhaus → "Wangels", the rows production already uses there.
- **Missing Key rows (QA-390):** five Italian Key hotels (Bulgari Roma, Four Seasons Firenze, Hotel Cipriani, Passalacqua, Il Pellicano) had no `michelin_keys` row at all; their 2026 row was written.

**Checked after the apply** (read-only, against the staging files row by row): all 514 MICHELIN 2026 Key hotels present by id, each with its Key and exactly one current 2026 row; the 109 new rows' name, town, address and pin as staged; the 18 lost Keys each NULL with exactly a non-current 2025 row and a current 2026 NULL row and their links unchanged; the 17 changes each with a 2025 and a current 2026 row; the 406 untouched hotels byte-identical to the pre-apply export. Key hotels per country now equal MICHELIN 2026 exactly (3/2/1): IT 17/49/158, ES 5/17/100, DE 6/37/87, BE 0/4/14, NL 1/5/12, LU 0/1/1. The catalogue holds 1,939 hotels, 1,907 with a current Key. Snapshot: `_source/production_after_apply_20261031.json`.

**Still open:** QA-385 (contacts and Place IDs of the new hotels), QA-386 (town naming: island and area localities, South Tyrol names, two Frankfurt rows), QA-388 (seven stored hotel pins 0.6–4.5 km off MICHELIN's), no hotel links derived for the new hotels.

**Near-misses:** the shared `qa-ids.md` still said "next free QA-377" when the Gault&Millau Benelux session had used QA-377–QA-382 — caught by reading that session's note, so this pass took QA-383 on. MICHELIN's German 2025 article links two different hotels to id 7589, and its Spanish and Benelux Key articles were overwritten with the 2026 selection on 18 September 2026; the 2025 lists for those were read from the Internet Archive's raw captures of MICHELIN's own pages (QA-389, QA-391). The first build would have relabelled Cap Vermell to **2024** because no Spanish 2025 list had been found yet; the 2024 fallback was removed and the 2025 list found instead (it gives 1, so 2025).

---

# 2026-10-31 — Netherlands websites and phones (QA-375, QA-376)

| | |
|---|---|
| Applied | 2026-10-31, to production, at the product owner's request, from `claude/nl-venue-contacts` |
| Data file | `michelin_nl_contacts_2026/prepared_nl_contacts.sql` (evidence: `nl_contacts_research.csv`, `README.md`) |
| Rows | NL only: 93 `restaurants.website_url`, 8 `restaurants.phone`, 17 `hotels.phone` (every NL Key hotel) |

Prompted by Flore (`rest_0047`) having no website. A read-only export of every NL restaurant and hotel with an empty `website_url` or `phone` gave 120 rows; the two `permanently_closed` ones were skipped. Only empty fields were researched — existing values were recently added and, at the product owner's instruction, not re-checked. Every value was read on the venue's own site next to its own address. The websites found on 2026-10-28 (`michelin_nl_phones`) were fetched again on 2026-10-31 before use. Phones use the stored human-readable format (`+31 20 523 5235`). The SQL was guarded on code, `country_code = 'NL'` and the field still being empty, and was tested on a scratch PG17 first. Afterwards a read-only query matched 118 of 118 values; NL restaurants without a website went from 96 to 3, without a phone from 20 to 12, and NL hotels without a phone from 17 to 0.

Left blank on purpose (13 fields): five restaurants that publish only a hotel or estate switchboard (Harinxma, Karel 5, LIZZ, Vinkeles, Voltaire — a product decision whether a switchboard belongs on a restaurant row), CUE (its site prints a number one digit short), Vista (number only on MICHELIN), and Demain, Sense and Graphite. All three MICHELIN pages for those last three return 404, yet production has them `open` — logged as QA-376, not changed. Stored addresses that differ from the venues' own sites (Bolenius, Nami, Studio, Affect, Vista, Sense) belong to QA-206 and were not changed either.

**Near-misses:** the 2026-10-28 candidate for Restaurant Wolfslaar was the estate's page; the restaurant now has its own site and line (`restaurantwolfslaar.com`, `+31 76 201 4975`, not the estate's `076 560 8000`), which is what went in. The first apply attempt failed on the CLI's temporary login role (`password authentication failed for user "cli_login_postgres"`) before running anything. A read-only count confirmed production was unchanged before the retry, rather than assuming either way.

---

# 2026-10-31 — Gault&Millau Benelux applied: NL 2026, BE 2026, LU 2027 (QA-377–QA-382)

| | |
|---|---|
| Applied | 2026-10-31, to production, at the product owner's explicit go-ahead ("importeer alle 218 rijen nu in productie, met België als editie 2026"), from `claude/gault-millau-benelux` |
| Data file | `gault_millau_benelux_2026/prepared_gault_millau_benelux_import.sql` — one transaction, INSERT only, one guarded section per match tier; no migration |
| Rows | 218 inserted into `gault_millau_awards` (NL 95, BE 111, LU 12); 41 → 259. No restaurant created |

**QA-377.** The 41 existing rows were a research sample (the top ~15 per market, matched by name score in August). This batch reads every entry of the three official sites — gault-millau.nl (875), gaultmillau.be (1,332), gaultmillau.lu (90) — on 2026-10-31, and matches each profile page to the catalogue on website domain, phone and address (postcode + house number, plus street in BE/LU). A map pin within 150 m only corroborates. **Names never make a match**; they only veto a candidate whose name shares nothing with G&M's, which is what keeps a house's second venue (Goeie Louisa at Karel 5, Sazanka and Serre at the Okura) off the main restaurant. Score must agree between the page's score block, its schema.org rating and the listing; toques are counted on the page, never derived. Editions: NL 2026 (launched 9 Feb 2026), BE 2026 (23rd edition, 3 Nov 2025), LU 2027 (launched 26 Oct 2026, 90 restaurants — equal to the online list).

**Control before applying.** All 22 BE/NL rows already in production were re-found and agree with today's pages on score and toques, 22 of 22. A read-only dry run resolved all 218 codes on `restaurant_code` + `country_code`, none already holding a row for its year; the file was run on a scratch PostgreSQL 17 first (218 inserted; a second run aborts).

**Checked after the apply** (read-only, row by row against the staging CSV): 218 of 218 present with exactly the staged year, score, toques, URL and `recognition_type = 'scored'`; no restaurant has two rows for one year; `restaurants` count unchanged at 3,480.

| | 2026 | 2027 |
|---|---|---|
| NL | 108 | — |
| BE | 120 | — |
| LU | — | 12 |
| AT / CH / FR (unchanged) | 11 / 7 / 1 | — |

Opened alongside: **QA-378** — 62 NL launch rows whose address disagrees with G&M while website and phone agree; Zoldering and De Juwelier hold the wrong addresses (one has Lastage's, the other Zoldering's), confirmed against their stored Place IDs. Not fixed here. **QA-379** — 45 G&M entries held (siblings, ambiguous pairs, single-signal matches, a phone conflict). **QA-380** — unscored G&M pages, not imported. **QA-381** — the BE 2027 guide launches 9 Nov 2026; 2027 becomes a new batch. **QA-382** — 2,012 G&M restaurants not in the catalogue, not created.

**Near-miss:** the first scratch test connected to port 55432, already in use by another session's scratch PostgreSQL; the two test tables were created there, then dropped (they had not existed there before). The test was rerun on its own instance. Check `show data_directory` before testing on a local port.

---

# 2026-10-30 — Yi Long Court website and phone (QA-299)

| | |
|---|---|
| Applied | 2026-10-30, to production, at the product owner's request, from `release/1.5.0` (the change itself is commit `eaea651` on `claude/jolly-engelbart-47d9a4`) |
| Data file | `michelin_cn_2026/prepared_yi_long_court_correction.sql` |
| Row | `rest_2799` Yi Long Court (CN, Shanghai) |

The China import above was applied before this confirmation was made, so production kept the older website (a URL that now redirects to The Peninsula Shanghai's home page) and no phone. The hotel's own dining page lists the restaurant with its own page (2/F, One MICHELIN Star, +86 21 2327 6742), recorded in `_source/cn_restaurant_phone_confirmations.csv`. Website set to `https://www.peninsula.com/en/shanghai/hotel-fine-dining/yi-long-court`, phone to `+86 21 2327 6742`. The update was guarded on the row still holding the old website and no phone; checked afterwards with a read-only query. Stars, address and point are unchanged.

**Near-miss:** a correction committed to a data branch after that branch's import had been applied never reaches production by merging alone. It was found only because the release merge listed `claude/jolly-engelbart-47d9a4` as one commit ahead of main.

---

# 2026-10-30 — Catalogue data applied: China, Hong Kong/Macau/Taiwan, North America, Switzerland/Austria/Nordics, French and Monaco Key hotels (QA-289–QA-309, QA-350–QA-357, QA-360–QA-374)

| | |
|---|---|
| Applied | 2026-10-30, to production, from `claude/jolly-engelbart-47d9a4` (CN, HK/MO/TW), `claude/elated-knuth-3e077d` (US/CA/MX), `claude/modest-dirac-1bfb27` (CH/AT/Nordics) and `claude/priceless-wozniak-e16428` (FR, MC), carried on `data/batch-2026-10-30` |
| Migrations | `20261023150000` CN, `20261023160000` US/CA/MX (adds the **Canada** `countries` row), `20261023170000` HK/MO/TW, `20261023180000` CH/AT/Nordics (adds the **Iceland** `countries` row), `20261023190000` FR towns. One `db push`, in filename order. Ledger 109 → 114, local and remote in agreement |
| Data files | In the same order: `michelin_cn_2026/prepared_cn_stars_2026.sql`, `michelin_us_ca_mx_2026/prepared_us_ca_mx_stars_2026.sql`, `michelin_hk_mo_tw_2026/prepared_hk_mo_tw_stars_2026.sql`, `michelin_ch_at_nordic_2026/prepared_ch_at_nordic_stars_2026.sql`, `michelin_fr_keys_2026/prepared_fr_key_hotels.sql`, `michelin_fr_keys_2026/prepared_mc_key_hotels.sql`. Each is one transaction with its own guards and post-conditions; none aborted |

The product owner decided to wait for China and apply all five imports together, in migration order. Switzerland is applied on its **2025** edition (QA-360); the 2026 edition is announced on 2 November 2026 and becomes a set of changes then.

**Checked after the apply** (read-only). Stars and Keys are 3/2/1 per country, each as its README states:

| | Stars | Keys | Hotel links |
|---|---|---|---|
| China | 4/24/131 | 2/11/41 | 15 |
| Hong Kong | 7/13/57 | 1/4/5 | 15 |
| Macau | 2/6/13 | 1/4/4 | 7 |
| Taiwan | 3/9/49 | 0/1/7 | 2 |
| United States | 16/40/223 | 15/78/266 | 9 |
| Canada | 0/3/36 | 2/8/32 | 0 |
| Mexico | 0/2/27 | 3/21/73 | 1 |
| Switzerland (2025 edition) | 4/27/103 | 10/31/48 | 26 |
| Austria | 2/19/78 | 2/21/49 | 7 |
| Denmark | 3/6/32 | 0/1/8 | 1 |
| Sweden | 1/5/18 | 0/1/10 | 0 |
| Norway | 2/2/17 | 0/2/14 | 2 |
| Finland | 0/2/6 | 0/0/3 | 0 |
| Faroe Islands | 0/1/0 | — | 0 |
| Iceland | 0/0/3 | 0/1/4 | 0 |
| France (Keys added; stars unchanged) | 30/80/542 | 25/38/157 | 83 |
| Monaco (Hermitage Monte-Carlo added) | 1/3/5 | 1/1/1 | 4 |

- **Award rows:** in every country above, every starred restaurant and Key hotel has exactly one current award row agreeing with its column.
- **Cities:** no restaurant or hotel lacks a city.
- **Totals:** the catalogue now holds 3,439 starred restaurants, 1,830 hotels and 317 hotel links.

**Still open:**

- **Place IDs:** none of the new rows has a Google Place ID (QA-289, QA-300, QA-350, and the CH/AT/Nordic README).
- **QA-299:** about a third of the Chinese addresses can't be confirmed on the venue's own site, since many have no website.
- **QA-362:** IGNIV Bad Ragaz, Stucki and Skin's are kept at 2025 = 2; the 2 November pass settles them.
- **QA-363:** Aloë (Stockholm) is left at 2 stars, pending its 2025 value.
- **QA-368:** the new CH/AT/Nordic Key hotels have no website or phone yet.
- **QA-292 and QA-305:** China's 55th Key and Mexico's 98th, which MICHELIN's articles count but its live listing doesn't show.
- **QA rows:** QA-360–374, which the CH/AT/Nordic README cites, were added to `qa_issues.csv` from that branch (b566df8).

---

# 2026-10-29 — Catalogue data applied: MICHELIN United Kingdom and Ireland 2026 (QA-280–QA-288)

| | |
|---|---|
| Applied | 2026-10-29, to production, from branch `claude/stoic-austin-e5e924` (carried on `release/1.3.0-16`) |
| Migration | `20261023140000_add_gb_ie_2026_star_and_key_cities`: the `countries` row for Ireland (`IE`, `{Europe/Dublin}`), then 132 GB and 24 IE towns. Ledger 108 → 109, local and remote in agreement |
| Data file | `michelin_gb_ie_2026/prepared_gb_ie_stars_2026.sql`, one transaction with its own guards and post-conditions; it did not abort |

Applied after the Key hotel contact files below; the two touch different countries' rows. Ireland was added to scope by the product owner on 2026-10-29, and the new `countries` row was approved with it.

**Checked after the apply** (read-only):

- **UK stars:** 10 / 23 / 163, MICHELIN's live 2026 UK listing without the Channel Islands (QA-282).
- **Ireland stars:** 0 / 5 / 18, MICHELIN's live 2026 listing.
- **UK Keys:** 9 / 42 / 79. That is MICHELIN's 9 / 42 / 78 plus Estelle Manor (`hotel_763`), left at 1 Key with its optional loss block not run (QA-281).
- **Ireland Keys:** 2 / 5 / 12.
- **New rows:** 214 restaurants, `rest_2445`–`rest_2658` (191 GB, 23 IE), and 139 Key hotels, `hotel_818`–`hotel_956` (120 GB, 19 IE).
- **Hotel links:** 39 in GB and IE, none before. Gravetye Manor's hotel row takes the verified point; MICHELIN's hotel pin was 1.85 km off (QA-285).
- **Award rows:** every GB/IE starred restaurant and Key hotel (except Estelle Manor) has exactly one current award row agreeing with its column, and no new restaurant lacks a city.
- **Totals:** the catalogue now holds 2,611 starred restaurants and 950 hotels.

**Not done:**

- **Place IDs (QA-280):** no Google Place ID was looked up for the 353 new rows; they are NULL rather than guessed.
- **Phones (QA-283, QA-284):** held back or missing phones are listed in the README.

---

# 2026-10-29 — Contact fields applied: MICHELIN Key hotels in ten countries (QA-260–QA-279)

| | |
|---|---|
| Applied | 2026-10-29, to production, from branch `claude/kind-rubin-d65c44` (carried on `release/1.3.0-16`) |
| Data files | `michelin_key_hotel_contacts/prepared_{es,it,de,jp,at,ch,be,hu,pl,hr}_hotel_contacts.sql`, one guarded transaction per country, in that order; none aborted. No migration |

Fill-only: each file sets `phone`, `website_url` and `michelin_url` only where they were empty, keyed on `hotel_code` + country. Evidence per hotel is in `<cc>_hotels_all.csv`, and the method is in `ES_REPORT.md`.

**Checked after the apply.** The empty fields left per country match each report exactly:

| | Key hotels | No phone | No website | No MICHELIN link |
|---|---|---|---|---|
| Spain | 109 | 3 | 0 | 0 |
| Italy | 155 | 4 | 1 | 0 |
| Germany | 126 | 3 | 3 | 0 |
| Japan | 118 | 17 | 14 | 0 |
| Austria, Switzerland, Belgium, Hungary, Poland, Croatia | 138 | 2 | 2 | 0 |
| **Total** | **646** | **29** | **20** | **0** |

Before the apply these ten countries had 619 hotels without a phone, 609 without a website and 626 without a MICHELIN link.

**Still open:**

- **QA-268:** 12 German hotels show no Key on their live MICHELIN page. They keep their Key here, and the change is recorded for a decision.
- **Japan:** the seven Fufu hotels' sites were under maintenance, so they stay blank.
- **Other blanks:** the rest are listed in each country's report.

---

# 2026-10-29 — Catalogue data applied: MICHELIN Germany 2026 and Italy 2026 (QA-252–QA-259)

| | |
|---|---|
| Applied | 2026-10-29, to production, from branch `claude/lucid-rubin-us4we5` (carried on `data/de-it-2026`) |
| Migration | `20261023130000_add_de_it_2026_star_cities` (330 towns). Ledger 107 → 108, local and remote in agreement |
| Data files | `michelin_de_it/prepared_de_it_stars_2026.sql`, then `michelin_de_it/prepared_aqua_closure.sql`. Each is one transaction with its own guards; neither aborted |

**Before.** Read-only checks against production first, all matching what the file was built from:

- 60 German and 58 Italian restaurants, none of them updated since the export of 2026-10-29 06:31 UTC.
- Germany at 12/47/1 and Italy at 15/37/6 stars.
- Codes `rest_1842`–`2444` free; the highest code was `rest_1841`.
- Only the new migration pending.

**Germany** (MICHELIN Germany 2026, announced 23 June 2026).

- **QA-252, relabel:** the launch rows held 2025 values labelled 2026, the same case as the Netherlands. They are now 2025, which gives Germany 60 rows for 2025.
- **L.A. Jordan:** 2 → 3 stars.
- **Lost stars:** Aqua, bianc and Courtier each carry a current 2026 row with no star.
- **New restaurants:** 281 added.
- **Selection:** Germany is now exactly MICHELIN's live list, **12 / 48 / 278**.

**Italy** (MICHELIN Italia 2026).

- **QA-254:** Tre Olivi corrected 2 → 1.
- **New restaurants:** 322 added.
- **QA-255:** Quattro Passi (3), Santa Elisabetta (2) and Lido 84 (1) keep their stars. They are in the 2026 article but no longer on MICHELIN's site; recheck at Italy 2027 (12 November 2026).
- **Selection:** Italy is now **15 / 38 / 327**, MICHELIN's live list plus those three.

**Both countries.** Checked after the apply:

- **New rows:** 603 restaurants, `rest_1842`–`rest_2444`. 580 of them have a Place ID and 570 a phone.
- **Hotel links:** 66 across Germany and Italy.
- **Star rows:** every starred restaurant has exactly one current star row agreeing with `michelin_stars`, and none lacks a city.
- **Detail view:** all 341 German and 380 Italian restaurants appear in `restaurants_full`.
- **Total:** the catalogue now holds 2,397 starred restaurants.

**Aqua's closure (QA-253).** The product owner chose to enable the optional step that the generated file leaves commented out.

- **How it ran:** from its own file, `prepared_aqua_closure.sql`, guarded on the main file having run, so the generated file stays as reviewed.
- **Result:** `rest_0186` is `permanently_closed`, with the note "Closed after 25 years; last services March 2026 (exact date not confirmed)".
- **Closing date:** `status_since` stays NULL rather than a guessed date.
- **Courtier** stays open: the timing of its reported closure is unclear.

---

# 2026-10-29 — World's 50 Best 51–100 history, 2021–2024: 39 rank-years (QA-249)

| | |
|---|---|
| Applied | 2026-10-29, to production, from branch `data/w50b-history-older` |
| Data file | `worlds_50_best_history_51_100/apply_51_100_rank_years.sql`: one transaction; the identity, free-slot, free-year and exact-count guards all passed |
| Migrations | none |

**Proof, the strict rule (not name).** Each year's official 51–100
announcement story on the50.com (2021, 2023 and 2024) links every ranked
entry to its the50.com profile. A rank-year was applied only when that
linked profile is ours:

- **27:** it equals the `worlds_50_best_url` already proven by phone,
  website or address.
- **12:** the profile shows our phone, own website or street address.

Each rank also matches the official list for that year.

**Before.** A read-only dry run: 39/39 codes carried the expected name,
with no taken places or years. The table held 936 rows.

**After.** 975 rows (+39), and all 39 are present as `extended_51_100`.
2021–2024 now hold 74 / 70 / 88 / 86 of 100 places; the rest are
restaurants outside our catalogue, plus the open items below. Current
ranks are unchanged.

**Open, not changed (QA-249):**

- **2022 ×10:** that year's story has no profile links.
- **La Colombe 2021/2023:** the linked profile no longer exists.
- **Labyrinth 2024:** the link differs from our proven URL.
- **Mountain 2024:** not linked.

---

# 2026-10-29 — World's 50 Best history, 2002–2017: 51 Top 50 rank-years matched by name and city (QA-250)

| | |
|---|---|
| Applied | 2026-10-29, to production, from branch `data/w50b-history-older` |
| Data file | `worlds_50_best_history_older_name_match/apply_top_50_rank_years.sql`: one transaction; the identity, free-slot, free-year and exact-count guards all passed |
| Migrations | none |

**Rule exception, decided by the product owner on 2026-10-29.** For
2002–2017 the archive keeps the official lists (name and city) but no
entry pages, so no phone, website or address can prove identity. These
rows are matched by **name and city**. The exception covers this file
only. 51–100 for 2021–2024 (QA-249) still need more, and search, dedupe
and linking still key on code + country.

**Same restaurant, not just same name.** All 61 candidates were checked by
hand.

- **Applied: 51.** Each has the same name and city, or is the same
  restaurant at a new address: Troisgros, Guy Savoy, La Colombe and
  Astrance.
- **Excluded: 5.**
  - "Les Ambassadeurs" ×3 matched "ES" by accident.
  - "Alain Ducasse" 2005/06 is Ducasse au Plaza Athénée.
- **Held: 5.**
  - "Le Meurice" ×3 is Alléno's era, before Ducasse's restaurant there.
  - "Le Jardin des Sens" ×2: continuity with our row isn't confirmed.

**Before.** A read-only dry run: 51/51 codes carried the expected name,
with no taken places or years. The table held 885 rows.

**After.** 936 rows (+51), and all 51 are present as `top_50`. Current
ranks are unchanged.

---

# 2026-10-28 — World's 50 Best history, batch 2: 13 Top 50 rank-years, 2017–2019 and 2022 (QA-250)

| | |
|---|---|
| Applied | 2026-10-28, to production, from branch `data/w50b-history-gaps` |
| Data file | `worlds_50_best_history_batch_2/apply_top_50_rank_years.sql`: one transaction; the identity, free-slot, free-year and exact-count guards all passed |
| Migrations | none |

**Source.** The archived `theworlds50best.com/previous-list` page holds
every year from 2002 to 2019 in one timeline. Each year's block was
accepted only by its heading, its known No.1, and an exact match against
every row we already held for that year. 2016 is excluded: the official
block is mis-numbered (two No.22s, two No.23s, no No.18 or No.37).

**Proof per row.** Year-specific archived entry pages for 2017–2019
(`/The-List-<year>/…`) state the rank, and identity comes from our phone,
own website or street address on that page. Le Clarence 2022 matched by
address, checked by hand: "31 Av." vs our "31 Avenue".

**Rows added:**

- Mirazur 2017 No.4, 2018 No.3, 2019 No.1.
- The Clove Club 2017 No.26, 2018 No.33, 2019 No.27.
- Alléno Paris au Pavillon Ledoyen 2017 No.31, 2018 No.29, 2019 No.25.
- Nerua 2019 No.32, A Casa do Porco 2019 No.39 and Leo 2019 No.49.
- Le Clarence 2022 No.28.

**Before.** A read-only dry run: 13/13 codes carried the expected name,
and no place or restaurant-year was taken. The table held 872 rows.

**After.** 885 rows (+13), and all 13 are present as `top_50`. Current
ranks are unchanged.

**Open, not changed:**

- **Name-only matches:** 61 older Top 50 places
  (`top_50_name_city_review.csv`) and 53 places at 51–100 for 2021–2024
  (QA-249) match only by name and city. They wait for a rule decision.
- **Not covered:** 51–100 for 2013–2019.
- **QA-251:** Mirazur (No.1 in 2019) has no Hall of Fame row and reads
  `is_hall_of_fame = false`.

---

# 2026-10-28 — World's 50 Best history: 29 missing Top 50 rank-years, 2021–2024 (QA-246)

| | |
|---|---|
| Applied | 2026-10-28, to production, from branch `data/w50b-history-gaps` |
| Data file | `worlds_50_best_history_2021_2024/apply_top_50_rank_years.sql`: one transaction; the identity, free-slot, free-year and exact-count guards all passed |
| Migrations | none |

**Finding.** `worlds_50_best` was accurate but incomplete. For 2021–2024
every rank we held matched the official list, but only 56/60/68/65 of the
100 places were held. Restaurants often had only their latest appearance.

**Source.** Archived official lists (`theworlds50best.com/list/1-50`,
Wayback snapshots from 2021-11-09, 2022-09-04, 2023-09-05 and
2024-10-02). Each snapshot's No.1 fixes its year. The live the50.com
previous-list pages ignore the year, so they couldn't be used.

**Proof per row.** The official entry page states that exact year and
rank. Identity comes from that page's phone, own website or street
address, or, for 3 rows, from the restaurant's own verified the50.com
profile stating the same rank-year. Never from the name.

**Before.** A read-only dry run:

- 29/29 codes carried the expected name.
- No (year, rank) place and no restaurant-year was already taken.
- The table held 843 rows.

**After.** Checked directly:

- **Rows:** 872 (+29), and all 29 are present as `top_50`.
- **Places held** for 2021–2024: 63 / 69 / 75 / 71.
- **Current ranks unchanged:** `restaurants_full.worlds_50_best_rank` still
  reads the 2025 list. A Casa do Porco now reads 2021 No.17, 2022 No.7,
  2023 No.12, 2024 No.27 and 2025 No.83.

**Open, not changed:**

- **Le Clarence 2022:** its entry page shows none of our contact details.
- **QA-249:** 55 places at 51–100 can be matched only by name.
- **QA-250:** every year other than 2021–2024 is unchecked.
- **QA-247:** resolved, no change (Le Calandre 2023 is No.41, as stored).

---

# 2026-10-28 — Guide source links applied: World's 50 Best URLs, Gault&Millau URLs and toques (QA-244–QA-248)

| | |
|---|---|
| Applied | 2026-10-28, to production, from branch `feature/guide-sources` (main merged in first) |
| Migration | `20261021120000_add_worlds_50_best_urls`: `worlds_50_best_url` (nullable, UNIQUE) on `restaurants` and `hotels`, appended to `restaurants_full`/`hotels_full`. Ledger 104 → 105, local and remote in agreement |
| Data file | `guide_source_links/apply_guide_source_links.sql`: one transaction, every step guarded by its expected row count; none aborted |

**Before.** Read-only checks against production first:

- Only this migration was pending.
- Every code in the data still named the venue it was researched for (113 + 123 + 7 + 22, none changed or missing).
- Each step's `WHERE` clause matched exactly the expected rows (8 / 7 / 21 / 113 / 123).

**World's 50 Best.** Source: the official site, now **the50.com** (`theworlds50best.com` redirects there), via its own sitemap. Method in `guide_source_links/README.md`.

- **Proof:** a page was accepted only with the right type (Restaurant or Hotel) and country, plus a match that doesn't depend on the name: one of our own ranks, our phone, our own website, or our street and house number.
- **Applied:** 113 of 143 restaurants and 123 of 134 hotels now carry `worlds_50_best_url`.
- **Open:** 30 restaurants and 11 hotels are left NULL (QA-248).

**Gault&Millau.**

- **QA-244:** the 8 Austrian `"not found"` placeholders are NULL. Then 7 real gaultmillau.at pages were filled, each verified on title (city, Hauben, score) and on street and postcode; Obauer stays NULL. `gault_millau_url` now holds 40 real URLs and no placeholders.
- **QA-245:** 21 Belgian and Dutch toque counts were filled from each restaurant's own page, only where the page score equals ours. `toque_count` went from 13 to 34 rows.

**After.** Checked directly:

- **Columns:** 113 / 123 URLs, and `restaurants_full` serves all 113.
- **De Librije:** reads 19.5, 5 toques, with all three guide links.
- **Views:** both keep `security_invoker`, and `anon` can read the new column, as with every catalogue column.

**Open, not changed:**
- **QA-246:** 9 World's 50 Best rank-years on verified profiles are missing from `worlds_50_best`, so Award History lacks them. They need confirming against each year's official list first.
- **QA-247:** profile rank lines contradict the official lists in three places, and our data matches the lists. Le Calandre 2023 is unchecked.

**Near-miss.** QA ids: this branch first numbered its issues QA-232 to QA-236, which main had already used for the Spanish and Belgian work. The clash was caught at the merge and renumbered to QA-244 to QA-248 before anything was applied.

---

# 2026-10-28 — Catalogue data applied: MICHELIN Spain 2026 and Belgium & Luxembourg 2026 (QA-232–QA-243)

| | |
|---|---|
| Applied | 2026-10-28, to production, from branch `claude/lucid-rubin-us4we5` (Spain, with the Belgian work merged in) |
| Migrations | `20261019140000_add_es_2026_star_cities` (123 ES towns), `20261019150000_add_be_2026_star_cities` (7 BE cities), in one `db push`. Ledger 102 → 104, local and remote in agreement |
| Data files | `michelin_es_stars/prepared_es_stars_2026.sql`, then `michelin_be_lu_stars_2026/prepared_be_lu_stars_2026.sql`, then `place_id_backfill/prepared_place_id_backfill_be_stars_2026.sql`. Each is one transaction with its own guards; none aborted |

**Before.** Read-only checks against production first:

- Only the two migrations were pending.
- Codes `rest_1588`–`1839` were free; the highest code was `rest_1587`.
- Spain held 57 restaurants (16/36/5), Belgium 120 (2/22/96) and Luxembourg 12 (2/10), as both files expect.

**MICHELIN Spain 2026.** Source: MICHELIN's live listing and every restaurant's own page (296 read), reconciled with the 2026 full-list article (25 November 2025). See `ES_STARS_2026_REPORT.md`.

- **Selection:** Spain now matches MICHELIN's live listing exactly, **16 / 37 / 243** (296 restaurants).
- **Star rows:** every starred ES restaurant has exactly one current star row agreeing with `michelin_stars`. None lacks a city, and all 296 appear in `restaurants_full`.
- **New restaurants:** 239 added, `rest_1588`–`rest_1826`, each with a MICHELIN URL. 235 of them have a confirmed Place ID and 232 a confirmed phone.
- **Existing rows:** every ES restaurant now has a `michelin_url` (35 filled); the file also filled 46 empty phones.
- **Hotel links:** Spain now has 23 hotel links, 13 of them new.
- **Open:**
  - **QA-232:** DiverXO and ABaC coordinates.
  - **QA-233:** two pins more than 500 m from Google's record.
  - **QA-234:** 10 one-stars MICHELIN has since removed from its site.
  - **QA-235:** Cap Vermell's Key level.
  - **QA-236:** Aponiente's phone.
  - **QA-237:** phones still missing.
  - **QA-238:** eight restaurants Google shows as temporarily closed.
  - **QA-239:** two restaurants without their own Google record.

**MICHELIN Belgium & Luxembourg 2026.** See `BE_LU_STARS_2026_REPORT.md`.

- **Lost stars:** six restaurants starred in 2025 and absent from 2026: La Durée, Ralf Berendsen, Bar Bulot Zedelgem, Mémoire, Table d'Amis and Aurum by Gary Kirchens. Each now carries a closed 2025 row with its old value and a current 2026 row with `award_value` NULL; `michelin_stars` is NULL. Re-read for all six.
- **QA-241:** Le Lys (`rest_1368`) has its missing current 2026 one-star row.
- **MICHELIN URLs:** 16 filled.
- **New restaurants:** 13 added, `rest_1827`–`rest_1839`, each with a 2026 row. All 13 got their confirmed Place ID from the second file.
- **Selection:** Belgium is now **2 / 20 / 105** (133 restaurants) and Luxembourg **2 / 10**, MICHELIN's 2026 full list. Each starred restaurant has one matching current row.
- **Open:**
  - **QA-240:** La Paix, Kommilfoo and La Table de Manon keep their stars.
  - **QA-242:** Philippe Fauchet's phone.
  - **QA-243:** Héliport Brasserie is shown as temporarily closed on Google.

**Near-miss.** This was caught and fixed before anything was applied.

- **The collision:** the Belgian work had first picked `rest_1405`–`1417`, which France 2026 took on production. Its Place ID file checked only that each code existed, so it would have put Belgian Google records on 13 French restaurants.
- **The fix:** Belgium was renumbered, and every prepared Place ID file now checks each code's MICHELIN page before writing.
- **After the apply:** `rest_1405`–`1417` are still the same 13 French rows.

---

# 2026-10-28 — QA follow-ups applied: Kjolle, Plaza Athénée, Monaco, Peru hotel phones (QA-222, QA-224, QA-227, QA-230)

| | |
|---|---|
| Applied | 2026-10-28, to production, following `supabase/data/enrichment/APPLY_QA_2026-10-28.md` |
| Migrations | None. Ledger unchanged at 102 |
| Data files | Four prepared files, each one transaction with its own guards; none aborted |

All four files' guards were checked read-only against production before anything was written. Afterwards each effect was re-read from production.

**Kjolle** (`kjolle_location/prepared_kjolle_location.sql`, **QA-227**). `rest_0135`'s point moves from the rounded (-12.145, -77.0211), 856 m away, to (-12.1525709, -77.0225397). That is its building, Av. Pedro de Osma 301 in Barranco: OSM node 6228532187, the point Central (`rest_1578`) already uses. Its `google_place_id` is unchanged and still unchecked, since there is no Places API key.

**Plaza Athénée** (`michelin_fr_stars_2026/prepared_plaza_athenee_rename.sql`, **QA-222**). The product owner decided this is a rename, not a closure. `rest_0972` "Jean Imbert au Plaza Athénée" becomes "La Grande Table du Plaza Athénée", and `michelin_url` moves to MICHELIN's current page. Its one star, its single current star row and its link to `hotel_713` are unchanged, as re-checked.

**Monaco** (`michelin_mc_2026/prepared_mc_stars_2026.sql`, **QA-224**). The product owner brought Monaco into scope.
- **Restaurants:** 9 added, `rest_1579`–`rest_1587`, from MICHELIN's 2026 selection, with `inclusion_reason` `michelin_star`. MICHELIN's live Monaco listing ("1-9 of 9") and each restaurant page agree on **1 / 3 / 5**.
- **Star rows:** each restaurant has exactly one current 2026 star row agreeing with `michelin_stars`, as re-checked.
- **City:** all nine use the existing MC city "Monte Carlo"; no city was added. All nine appear in `restaurants_full`.
- **Hotel links:** three `exact` links where MICHELIN's address names the Key hotel. Le Louis XV and Le Grill link to the Hôtel de Paris (`hotel_193`), and Les Ambassadeurs to the Métropole (`hotel_194`).
- **Phones:** 7 of 9 are confirmed on the restaurant's own site. Le Louis XV and Robuchon Monaco stay empty.
- **Elsa** (`rest_1583`) is at Monte-Carlo Beach, which is in Roquebrune-Cap-Martin, France. MICHELIN files it under Monaco, so it is stored as MC. Logged with the two empty phones as **QA-231**, which stays open.

**Peru hotel phones** (`michelin_pe_2026/prepared_pe_hotel_phones.sql`, **QA-230**). The product owner's rule: the hotel's own local line, otherwise the group line its own site shows. Only empty values were filled.
- **Own local line:** Las Casitas, Monasterio, Miraflores Park and Rio Sagrado.
- **Andean group line:** Titilaka, CIRQA, Atemporal and Fausto.
- **Inkaterra group line:** Inkaterra Hacienda Urubamba and La Casona.
- **Still empty:** Antigua Casona San Blas (`hotel_815`) and Tambo del Inka (`hotel_817`). Neither has an own site that could be reached.

The 15 Peruvian Key hotels now hold 13 phones.

---

# 2026-10-28 — Catalogue data applied: MICHELIN France 2026 and Peru (QA-220–QA-225)

| | |
|---|---|
| Applied | 2026-10-28, to production, following `supabase/data/enrichment/APPLY_FR_PE_2026.md` |
| Migrations | `20261019120000_add_fr_2026_star_cities` (82 FR cities), `20261019130000_add_pe_key_hotel_cities` (5 PE cities). Ledger 100 → 102, local and remote in agreement |
| Data files | Three prepared files, each one transaction with its own guards, run in the guide's order; none aborted |

Before anything was written, every pre-write check in the three files was rerun read-only against production with the files' own data, and all passed (recorded in the apply guide). Each file's effect was then measured as before/after counts against production.

**Cities.** FR 329 → 411, PE 2 → 7. Peru's new rows follow MICHELIN's destinations, so "Arequipa" and "City of Arequipa" are separate cities.

**MICHELIN France 2026** (`michelin_fr_stars_2026/prepared_fr_stars_2026.sql`). Source: MICHELIN's 2026 full list (16 March 2026) and the live listing, matched one-to-one.

- No relabel: the August import already held the 2026 edition.
- **QA-220:** 14 star counts corrected in place, each old value asserted first. Spot check: Maison Lameloise, Le Coquillage and L'Oustau de Baumanière are now three-star; Le Suquet is one-star.
- **QA-223:** 410 `michelin_url` values set to MICHELIN's canonical page.
- 173 restaurants added, `rest_1405`–`rest_1577`, each with a current 2026 star row; 148 of them with a confirmed phone.
- The file's closing checks passed, and were re-checked afterwards: exactly **652** starred, **30 / 80 / 542**. Every starred FR restaurant has exactly one current star row agreeing with `michelin_stars`, none lacks a city, and all 652 appear in `restaurants_full`.
- Not changed, logged: **QA-221** (13 withdrawn since March; the six in production keep their 2026 stars), **QA-222** (`rest_0972` rename waits for a decision), **QA-224** (Monaco out of scope).

**France phones** (`prepared_fr_phone_backfill.sql`): 385 existing restaurants, filling only empty values. FR restaurants with a phone: 151 → 536 (148 of the 151 came from the stars file). **QA-225:** numbers left empty on purpose, with the reason per row.

**Peru** (`michelin_pe_2026/prepared_pe_keys_and_w50b.sql`):

- 14 MICHELIN Key hotels added, `hotel_804`–`hotel_817`. Peru now has 15 Key hotels: **1 three-Key, 4 two-Key, 10 one-Key**, each with exactly one current Key row (guide year 2026) agreeing with the hotel row.
- Palacio Nazarenas (`hotel_745`): its missing Key row added, and `michelin_url` moved to MICHELIN's current page.
- Central added as `rest_1578` (`hall_of_fame`), with 11 World's 50 Best rows: ten ranked years (2013–2023, no 2020 list) and its 2024 hall-of-fame row. Hall-of-fame rows: 6 → 7.
- Mil (`rest_1381`): its 2024 rank added (No. 73).
- Phones: two new hotels (Hotel B, explora Valle Sagrado). The rest stay empty under the confirmed-on-own-site rule; the three Belmond hotels wait for a decision on using their own local line.

Not done here: Google Place IDs for the 173 French restaurants and 14 Peruvian hotels (no Places API key), and the `qa_issues.csv` statuses of QA-220–QA-225, which are unchanged.

---

# 2026-10-28 — Country timezones applied (QA-226)

| | |
|---|---|
| Status | **Applied** 2026-10-28, to production (ledger 98 → 100 with `20261018130000`, local and remote in agreement) |
| Migration | `20261018120000_add_country_timezones` |
| Source | IANA time zone database, tzdata 2025b, `zone.tab`, read from `/usr/share/zoneinfo/zone.tab` on 2026-10-28 |
| Reason | Venue events (phase 3) need a timezone for every event, but no venue and no country stored one. |

**What it adds.** `countries.timezones text[]`, holding every zone `zone.tab` lists for each of the 58 countries in `public.countries`. The values were generated from the file, not typed.

- 44 countries have one zone. The event form uses it as the default.
- 14 have several: AR, AU, BR, CL, CN, DE, EC, ES, ID, MX, MY, NZ, PT and US. The form asks for these instead of assuming one. Spain, for example, lists Europe/Madrid, Africa/Ceuta and Atlantic/Canary.
- France has only Europe/Paris, because IANA gives its overseas regions their own country codes.

**Checks.**

- All 149 distinct zones exist in production's `pg_timezone_names` (read-only, 2026-10-28). The migration also refuses, by itself, any zone its Postgres doesn't know.
- Verified on a full local replay from empty: every country got its zones, and the column became NOT NULL with at least one entry.
- Any later migration that adds a country must give it its zones.

The venue event RPCs (`20261018130000`) refuse a timezone that isn't in the event country's list.

**After applying** (read-only):

- All 58 countries have zones: 44 with one, 14 with several.
- The zones are identical to a fresh local replay's (one md5 over every country's list).

Not done here: QA-226's status in `qa_issues.csv` is still Open.

---

# 2026-10-28 — Catalogue data applied: MICHELIN Netherlands 2026, World's 50 Best completion, phones, Place IDs (QA-209, QA-216, QA-218)

| | |
|---|---|
| Applied | 2026-10-28, to production, following `supabase/data/enrichment/APPLY_2026-10-28.md` |
| Migrations | `20261016120000_add_worlds_50_best_countries_and_cities`, `20261016130000_add_hotel_phone`, `20261016140000_add_nl_2026_star_cities` — ledger 94 → 97, local and remote in agreement |
| Data files | Seven prepared files, each one transaction with its own guards, run in the guide's order; none aborted |

Each file's effect was measured as before/after counts against production, not taken from the file's own description.

**Reference data.** 3 countries (EC, PA, VN) and 16 cities for the World's 50 Best venues; 5 NL cities (Mierlo, Veeningen, Kortgene, Schin op Geul, Hoog Soeren) for the new Dutch stars. `hotels.phone` added (nullable text, no format constraint), appended to `hotels_full`; the view's grants are unchanged.

**World's 50 Best completion** (`worlds_50_best_2025_2026/prepared_w50b_new_venues_import.sql`). 26 restaurants and 22 hotels added, with 49 ranking rows (26 restaurant, 23 hotel) and 32 `award_history` rows. The ranked lists are now complete: restaurants 2025 at 99, hotels 2025 and 2026 at 100 each. Scope per the same day's 1–100 rule (entry below).

**MICHELIN Netherlands 2026** (`michelin_nl_stars_2026/prepared_nl_stars_2026.sql`), the first application of the QA-217 rule:

- The NL launch rows were relabelled `guide_year` 2026 → 2025 with values unchanged: 118 rows. The file checked first that exactly 120 Dutch 2026 star rows existed and no 2025 ones did.
- 8 restaurants lost their star: their 2025 row became non-current, a 2026 row with `award_value` NULL was written as current, and `michelin_stars` was set to NULL.
- **QA-216:** Graphite by Peter Gast (`rest_0781`) and Zheng (`rest_0782`) appear in neither MICHELIN's 2025 nor 2026 full list. Their 2026 row is now NULL and current, and `michelin_stars` NULL. Before this, Zheng's `michelin_stars` was already NULL with no row recording why, and Graphite still showed one star.
- 18 MICHELIN URLs updated.
- 9 new starred restaurants, `rest_1396`–`rest_1404`, each with a 2026 star row.
- The file's closing checks passed: exactly **1 / 20 / 98** starred (119), and every NL restaurant has exactly one current star row, agreeing with `michelin_stars`. Spot check: De Librije's history reads 1993:1, 1999:2, 2004:3, 2025:3.

**QA-218**, new restaurants left incomplete on purpose: SUIS (`rest_1403`) has its phone left NULL, because its own site and MICHELIN disagree between a Belgian and a Dutch mobile; MICHELIN's postcode 6305 AH is kept. Rozewied (`rest_1402`) stays at Hoofdstraat 35 until it moves in March/April 2027. Both remain open.

**Phones.**

| File | Rows filled |
|---|---|
| `worlds_50_best_2025_2026/prepared_w50b_phone_backfill.sql` | 69 restaurants, 82 hotels |
| `michelin_nl_phones/prepared_nl_phone_backfill.sql` | 100 restaurants |
| `michelin_be_lu_phones/prepared_be_lu_phone_backfill.sql` | 115 restaurants |

The BE/LU file lists 117 numbers but only fills empty fields; 2 of its restaurants already held the identical number from the W50B file run just before. Checked afterwards: all 117 now carry exactly the file's number. The 15 BE/LU restaurants left out stay open under QA-215. Totals after all files: 318 restaurants and 103 hotels with a phone (before: 1 and 0).

**Place IDs** (`place_id_backfill/`). The main file: 74 hotels (73 plus Singita – Kruger National Park, which only exists after the W50B import) and 14 NL restaurants. The nine new NL restaurants: 9 more. Totals: 914 restaurants, 787 hotels. No duplicate Place ID within either table, and no duplicate code.

**QA-209**, Amangalla (`hotel_748`, Galle): the coordinates moved from (6.03306, 80.21667), a wine shop outside the fort, to (6.02861, 80.21700) — OpenStreetMap's building outline at 10 Church Street, within Galle Fort's ramparts, agreeing with Google's pin.

Not done here: the `qa_issues.csv` statuses of QA-209, QA-216 and QA-218 are unchanged.

---

# 2026-10-28 — `guide_year` launch label (QA-217)

| | |
|---|---|
| Files | `DATABASE_ARCHITECTURE.md` (award_history, `guide_year`); `DATA_UPDATE_PROCESS.md` (same paragraph) |
| Reason | MICHELIN labels the Netherlands selection of 5 October 2026 as the 2026 edition. The Dutch rows seeded at launch also carry `guide_year = 2026`, but hold the 2025 edition's values (verified against MICHELIN's 2025 full list). The unique key left no room for real 2026 rows. |

Both documents now say the launch label can be wrong for a country, and give the rule decided by the user. Before a country's next update, check MICHELIN's own edition label. If it collides, relabel that country's launch rows to the edition they actually reflect, with values unchanged. Then write the new edition's rows on change only. Never overwrite a launch value to make room.

The Netherlands data that applies this is prepared in `supabase/data/enrichment/michelin_nl_stars_2026/` and has **not been applied yet**. The data entry (QA-216, QA-218) is written here when it is. *(Applied the same day; see the entry above.)*

Same day, `DATABASE_ARCHITECTURE.md` scope rule: condition 2 ("on the current World's 50 Best list") now says it means the full 1–100 ranking, the extended 51–100 included. This was the user's decision when completing the 2025 restaurant list (`supabase/data/enrichment/worlds_50_best_2025_2026/`). Hotels were widened the same day in `CLAUDE.md`: ranked hotels are in scope with or without a Key.

---

# Pass 2 — maintainability audit

## P1 — Profile bootstrap documented

| | |
|---|---|
| Files | `DATABASE_ARCHITECTURE.md` §4.1 (new) and §4; `DATABASE_IMPORT_GUIDE.md` §2; `START_HERE.md` |
| Reason | `profiles.id` referenced `auth.users` and nothing said how the row was created. Every user-table read policy calls `profile_is_visible(user_id)`, which returns false with no profile row, so a signed-up user could read none of their own data — presenting as an empty application rather than an error. |

New §4.1 gives the `handle_new_user()` trigger in full, with `SECURITY DEFINER` and `SET search_path` and why each is required. It settles the three open questions:

- **Username unknown at signup.** `username` is nullable and `raw_user_meta_data ->> 'username'` returns NULL for an absent key, so one trigger serves both flows without branching. A profile with a NULL username is fully functional; every policy keys on `id`.
- **UNIQUE handling.** Enforced at update, not at signup. `text UNIQUE` permits multiple NULLs — the one place PostgreSQL treating NULLs as distinct is wanted rather than worked around, in contrast to §2.2.
- **Do not pre-check availability.** The read policy hides other users' private rows, so a lookup reports a taken name as available and the `UPDATE` fails anyway. Attempt the write and catch SQLSTATE `23505`. Never put username selection in the trigger: a `23505` there aborts the `auth.users` insert and no account is created.

Both implementation orders now name the trigger as part of step 10.

## P2 — Backup and recovery defined

| | |
|---|---|
| Files | `DEPLOYMENT.md` §9 (new); `DATABASE_ARCHITECTURE.md` §4; `DATA_UPDATE_PROCESS.md` §8; `START_HERE.md` |
| Reason | Two documents instructed the reader to restore from backup. Neither defined one. |

Placed in `DEPLOYMENT.md` alone, with the others referencing §9.3 — the instruction was to avoid duplicated operational documentation.

§9 states PITR as a **hard requirement** rather than a precaution, with the reason stated plainly: the accepted mitigation for the polymorphic-reference risk is *detect, then restore*, so without PITR the second half does not exist and the documented protection is fictional. Detection also lags — orphans surface on the next regression run — which sets the minimum recovery window at seven days.

The recovery procedure ends where the external codes earn their place: a restored catalogue row carries a new UUID, so `visits.entity_id` is remapped through `restaurant_code`.

## P3 — `DEPLOYMENT.md` created

| | |
|---|---|
| File | `DEPLOYMENT.md` (new, 11 sections) |
| Reason | Environment variables, secrets, migration tooling, storage configuration, monitoring and local seeding were absent from all nine documents, and none belongs in the schema reference or the import guide. |

Covers environments, project creation, extensions, secrets inventory, `service_role` handling, migrations, local development, storage, scheduled jobs, backup, monitoring and a deployment checklist. It restates no schema and points at the existing documents by section.

Three operational hazards are named because each fails silently: a signed URL is a bearer token and survives a later privacy change, so expiry is short; deleting a `photos` row does not delete the object, and Storage is billed by volume; a cron job is not part of the migration set and does not survive a project rebuild.

## C1 — NULL semantics unified

| | |
|---|---|
| Files | `DATABASE_ARCHITECTURE.md` §3.3 and its column table; `START_HERE.md`; `VALIDATION_REPORT.md` |
| Reason | The column comment and `START_HERE.md` said NULL meant MICHELIN had not assessed the venue. Two paragraphs below, the same document said Wing is in a covered guide and unstarred — and Wing carries NULL. The short definition was wrong for one of the seven rows it defined, and it was the version a developer reads. |

One sentence now appears identically in all three documents:

> A NULL `michelin_stars` means the venue does not currently hold a MICHELIN star. It covers two situations: venues in countries where MICHELIN awards no stars, and venues inside a covered guide that are currently unstarred. `inclusion_reason` records why the row exists and is what distinguishes the two.

The banned phrasing appears nowhere except `MAINTAINABILITY_AUDIT.md`, which quotes it as the defect it found.

## C2 — Google ratings decision recorded

| | |
|---|---|
| File | `DATABASE_ARCHITECTURE.md` §14 |
| Reason | A pinned decision that appeared in no document. Eight of the nine accepted decisions were written down; this one was not, and storing a Google rating is a natural-looking addition for anyone wiring up the Places API. |

Four reasons recorded: volatile with no refresh trigger, third-party licensed with retention restrictions, already reachable through the Places API via `google_place_id`, and the product reason — `visits.rating` is what every statistic is built from, so a Google rating on the same screen would compete with the user's own.

## C3 — Settled architectural decisions

| | |
|---|---|
| File | `START_HERE.md` (new section) |
| Reason | The immutable decisions existed only inside two review documents, which a newcomer reasonably reads as historical artifacts rather than binding constraints. |

Nine decisions, one line each, pointing at `ARCHITECTURE_REVIEW.md` for the argument. Framed so a change can be recognised as a reversal rather than an improvement.

## C4 — Document ownership clarified

| | |
|---|---|
| Files | `START_HERE.md`; headers of `DATABASE_ARCHITECTURE.md`, `VALIDATION_REPORT.md`, `DATABASE_IMPORT_GUIDE.md` |
| Reason | The tie-breaker deferred to `DATABASE_ARCHITECTURE.md` for every disputed fact, but the facts that actually conflict are dataset counts, which that document barely mentions. |

Three subjects, three owners: schema and security to `DATABASE_ARCHITECTURE.md`, dataset statistics and row counts to `VALIDATION_REPORT.md`, orientation to `START_HERE.md`. `ARCHITECTURE_REVIEW.md` and `ENGINEERING_REVIEW.md` are labelled decision records — read for *why*, never implement from.

## T1 — Dated instructions replaced with a permanent rule

| | |
|---|---|
| Files | `DATA_UPDATE_PROCESS.md` §1 and §4; `DATABASE_IMPORT_GUIDE.md` §9.2; `VALIDATION_REPORT.md`; `ARCHITECTURE_REVIEW.md` §4 |
| Reason | Four documents carried live instructions keyed to a single date, which would read as current guidance indefinitely after passing. |

Replaced with the rule the date was an instance of: *the restaurant ranked No.1 in a given year is elevated into the Hall of Fame when the following year's list publishes, and leaves the ranking permanently at that moment.* Stated once in `DATA_UPDATE_PROCESS.md` §4 and referenced elsewhere. The update calendar no longer names a month.

The date survives in `ARCHITECTURE_REVIEW.md` §4 as a historical problem statement, which the audit permitted; that item is now marked **RESOLVED**, as is item 5.

## T2 — Volatile counts concentrated

| | |
|---|---|
| Files | `DATABASE_ARCHITECTURE.md` §2.1, §3.4, §5, §6, §9, §11, §13; `DATA_UPDATE_PROCESS.md` §11; `START_HERE.md` |
| Reason | Counts that change on the first guide update were repeated across up to five documents. A maintainer updates the ones they remember; the consistency audits compare documents to each other and pass when all are equally stale. |

Incidental counts replaced with timeless wording — "every catalogue row" rather than a total, "a small table" rather than 68, "the QA log" rather than an entry count.

**Retained deliberately:** every expected value in `DATABASE_IMPORT_GUIDE.md` §10, because assertions require numbers; everything in `VALIDATION_REPORT.md`, which owns them; the orientation table in `START_HERE.md`, now carrying a line stating the figures describe the launch dataset and naming the authoritative source; and structural counts that change only when a documented decision changes — ten shared Place IDs, seven null-star rows, eleven Hall of Fame members.

## T3 — Validation report versioned

| | |
|---|---|
| File | `VALIDATION_REPORT.md` |
| Reason | An inherently point-in-time artifact, listed as current documentation with no indication of what it described or when. |

Header carries dataset version `2026.07`, generation date, source data revision, validation version and a supersedes field. It states the report is not amended when the catalogue changes: a guide update produces a new run, a new dataset version and a new report, and a report whose version does not match the database is a historical record.

## Not implemented

**T4** (§14 completeness) and **T5** (review-document shelf-life headers) were excluded by instruction. T4 would have documented MICHELIN Selected, media and social features, which the project's YAGNI position excludes. The substance of T5 was absorbed into C4, which labels both reviews as decision records.

---

# Pass 1 — engineering review

## Blocking findings

### B1 — Row Level Security specified

| | |
|---|---|
| File | `DATABASE_ARCHITECTURE.md` |
| Section | **§15 Security and access control** (new, ~200 lines) |
| Reason | RLS was named in two implementation orders and defined nowhere. On Supabase, PostgREST exposes every `public` table over HTTP and the `anon` key ships inside the Flutter binary, so following the documentation exactly produced a database in which any user could read, edit and delete any other user's data. |

Covers all thirteen tables. Roles and what each may do; the eight catalogue tables as public-read with no write policy; a single `profile_is_visible()` function implementing the visibility rule once; per-table read, insert, update and delete policies for `profiles`, `visits`, `wishlist`, `photos` and `follows`; `service_role` behaviour and where its key may live; storage bucket policies; and verification queries.

Three implementation details are called out because each produces a working-looking but wrong result: `SECURITY DEFINER` is required to avoid `infinite recursion detected in policy`; `SET search_path = public` is required or a caller can substitute their own `profiles` table; and `WITH CHECK` is required alongside `USING` on `UPDATE` or a user can reassign their own row to another user.

Two interactions were decided rather than left open:

- **`photos.is_public` is subordinate to `profiles.is_public`.** A public photo on a private profile stays private. The reverse composition would leak the existence, timing and location of a private user's visit through a single image.
- **`follows` grants no read access.** `follows` has no approval column and a row is created unilaterally by the follower, so granting access would make `is_public = false` meaningless. Recorded as an open product decision in `ACTION_TRIAGE.md` §5a rather than solved by inventing a column.

**Supporting changes:** `DATABASE_IMPORT_GUIDE.md` §2 makes RLS step 11 of twelve and states it is not optional; §12 adds it to common mistakes. `DATA_UPDATE_PROCESS.md` §1a specifies maintenance-process authentication. `START_HERE.md` adds both to the must-know list.

### B2 — Polymorphic references: mitigation, not foreign keys

| | |
|---|---|
| Files | `DATABASE_ARCHITECTURE.md` §4, `DATA_UPDATE_PROCESS.md` §8, `START_HERE.md` |
| Reason | The architecture relied on a process promise — "the maintenance process never deletes a catalogue row" — to protect four tables PostgreSQL cannot protect. |

**The review recommended real foreign keys on `visits`, `wishlist` and `photos`. That recommendation was declined**, because polymorphic user tables are a pinned architectural decision and the instruction is to prefer documentation over schema change.

What replaced it:

1. §4 now states plainly what the database does *not* enforce and what happens when the promise fails: a `DELETE` succeeds, orphans every dependent row, raises no error, and the data cannot be reconstructed.
2. Three named mitigations, all mandatory: the catalogue is append-and-amend only; only `service_role` can write to it, so an accidental delete cannot originate from the application; the regression suite scans for orphans.
3. `DATA_UPDATE_PROCESS.md` §8 adds check 10 — four orphan queries across `visits`, `wishlist`, `photos` and `award_history` — with a note that this check is the enforcement, and that a row returned means the loss has already occurred and the response is a restore, not a cleanup.

**Residual risk, stated for the record.** These mitigations detect the failure; they do not prevent it. A developer with `service_role` access who deletes a catalogue row still destroys user data, and the regression suite reports it only on the next run. The foreign key would have made the `DELETE` fail. That trade is now documented rather than implicit, which was the actual defect.

### B3 — Import guide made executable

| | |
|---|---|
| File | `DATABASE_IMPORT_GUIDE.md` |
| Section | **§5 Staging schema** (new); §7.1, §7.2, §7.3, §8, §9.2, §10.2 rewritten; §6–§12 renumbered |
| Reason | Four objects appeared in SQL and were defined nowhere, so the guide could not be followed end to end despite claiming to allow a build from scratch. |

`staging_hotels`, `staging_restaurants`, `staging_links` and `country_bounds` now have full `CREATE TABLE` definitions in a dedicated `staging` schema, with load statements and a note on which columns are discarded. `city_text` and `country_text` are defined as staging columns and the §7.3 resolution query is rewritten to join through staging, which it previously could not do — the earlier version referenced `r.city_text` on the production table, where no such column exists.

`country_bounds` gets two population routes — Natural Earth shapefile, or `ST_MakeEnvelope` rows — plus a coverage assertion, because an unpopulated country is silently unchecked. This matters more than its size: §10.2 is the only test that catches a reversed `ST_MakePoint`, the most damaging silent error in the build.

Three problems were found while making the examples executable, and fixed:

- **`COPY` reads an empty CSV field as `''`, not `NULL`.** On a `UNIQUE` column the second empty `google_place_id` raises a duplicate key error that reads like a real collision. Every nullable text column is now wrapped in `nullif(col,'')`.
- The old §6.2 added temporary `lat`/`lng` columns to the production tables. Coordinates now come from staging and the production tables are never altered.
- §9.2 read `staging_restaurants` after §6 implied it was gone. The lifecycle is now explicit: staging is dropped in §11, after validation.

---

## Cheap fixes

### D1 — Filenames and cross-references

| | |
|---|---|
| Files | all |
| Reason | Every document referenced `DATABASE_ARCHITECTURE.md` while the file was named `DATABASE_ARCHITECTURE_v2_0.md`. No cross-reference resolved. |

Four files renamed to drop the `_v2_0` suffix. All superseded `_v1_1` copies deleted. Version now lives in git history, not in filenames — which also removes the contradiction of a document set that had scrubbed every internal version reference while announcing its version seven times in the file listing.

### D2 — Denormalised `country_code`

| | |
|---|---|
| Files | `DATABASE_IMPORT_GUIDE.md` §10.6 (new), `DATA_UPDATE_PROCESS.md` §8 check 9 |
| Reason | `country_code` on both catalogue tables is derivable through `city_id`, and nothing enforced agreement. |

No constraint added, as instructed. Two regression queries assert `hotels.country_code = cities.country_code` and the same for `restaurants`. The denormalisation stays because it buys the `(country_code, michelin_keys)` index that a join could not.

### D3 — `guide_year` given one meaning

| | |
|---|---|
| Files | `DATABASE_ARCHITECTURE.md` §3.5, `DATA_UPDATE_PROCESS.md` §3 |
| Reason | The architecture implied a guide edition; the update process said rows are written on change. Both could not hold. |

Four paragraphs now appear **verbatim in both documents**: the definition, the consequence that an unchanged venue carries one row indefinitely, and the statement that seeded 2026 rows are a launch limitation rather than historical truth, so a "held since" feature is only meaningful for post-launch changes.

### D4 — `venue_status` enum retained

| | |
|---|---|
| File | `DATABASE_ARCHITECTURE.md` §3.1 |
| Reason | The review flagged it as the schema's only enum among seven constrained vocabularies and recommended conversion to `text` with a `CHECK`. |

**Not converted, and the review's own argument was overstated.** It claimed `ALTER TYPE … ADD VALUE` has transactional restrictions; that was true before PostgreSQL 12 and the target is 15 or later. With the migration objection removed, the enum's advantages stand: `status` is read on nearly every catalogue query and is the one such column that benefits from a fixed-width representation.

§3.1 now documents why it is the exception and gives the statement for adding a value, with the caveat that a value cannot be removed once added.

---

## Maintenance risks

### M1 — `inclusion_reason` gained `hall_of_fame`

| | |
|---|---|
| File | `DATABASE_ARCHITECTURE.md` §3.3 |
| Reason | The scope rule has three qualifying conditions; the constraint offered values for two. |

**This is the one schema change in this pass.** It is one value in a `CHECK` on a table that does not yet exist, and it fixes a correctness defect rather than a preference: without it, a hall-of-fame restaurant is stored as `worlds_50_best` while being — by definition, since members are ineligible — absent from that list. Central would be recorded as something it demonstrably is not.

The column is also now documented as recording the **primary** reason a row exists, with the explicit warning that filtering it does not enumerate World's 50 Best restaurants; query the `worlds_50_best` table for that.

### M2 — `hotels_full` specified

| | |
|---|---|
| File | `DATABASE_ARCHITECTURE.md` §5 |
| Reason | The application reads the views rather than the tables, and one of the two views was a single sentence naming two columns without defining them. |

`has_michelin_restaurant`, `restaurant_count` and the four resolved reference fields now have definitions, to the same standard as `restaurants_full`.

### M3 — Scheduled refresh documented

| | |
|---|---|
| Files | `DATA_UPDATE_PROCESS.md` §13 (new), `DATABASE_ARCHITECTURE.md` §5, `DATABASE_IMPORT_GUIDE.md` §1 |
| Reason | "Refreshed nightly" named no mechanism, and `pg_cron` was absent from the extensions list. |

New §13 covers the required unique index, `REFRESH MATERIALIZED VIEW CONCURRENTLY` and what happens without it, the `cron.schedule` call with a concrete cadence, the instruction to stagger views and to avoid catalogue update windows, and verification against `cron.job_run_details`.

The failure mode is called out because it is invisible from the application: a failed refresh leaves the view serving stale contents, so the symptom is statistics that stop moving rather than an error.

### M4 — Code formats reconciled with the naming convention

| | |
|---|---|
| File | `DATABASE_ARCHITECTURE.md` §11 |
| Reason | `hotel_001` and `rest_0001` disagree in prefix style and digit width, in a section stating "never abbreviate". |

The codes are frozen — 193 QA entries and 38 manual actions reference them. §11 now states that they predate the convention, that the convention governs schema identifiers only, and gives the exact widths (`hotel_%03d`, `rest_%04d`) so a formatting script cannot generate a code that matches nothing.

---

## Correction made during this pass

While writing §7.3 of the import guide I justified joining `cities` on `country_code` by asserting that fourteen city names occur in more than one country. **That figure was fabricated.** Checked against the data: **zero** city names occur in more than one country.

The advice is still correct and the justification is now the accurate one — `cities` is unique on `(country_code, name, region)`, not on `name`, so a name-only join happens to succeed today and would break silently on the first city added to a second country. Corrected in both places it appeared.

---

## Files changed

| File | Change |
|---|---|
| `DATABASE_ARCHITECTURE.md` | §15 added; §3.1, §3.3, §3.5, §4, §5, §11 revised. Renamed. |
| `DATABASE_IMPORT_GUIDE.md` | §5 added; §1, §2, §7, §8, §9.2, §10, §11, §12 revised; §6–§12 renumbered |
| `DATA_UPDATE_PROCESS.md` | §1a and §13 added; §3 and §8 revised |
| `START_HERE.md` | Implementation order; three must-know entries. Renamed. |
| `ACTION_TRIAGE.md` | §5a added. Renamed. |
| `VALIDATION_REPORT.md` | Release note on the widened constraint. Renamed. |
| `ARCHITECTURE_REVIEW.md` | Unchanged in substance |
| `ENGINEERING_REVIEW.md` | Status banner |
| `CHANGELOG.md` | New |


---

## Current document set

| File | Role |
|---|---|
| `START_HERE.md` | Orientation, settled decisions, document ownership |
| `DATABASE_ARCHITECTURE.md` | Schema, conventions, security model |
| `DATABASE_IMPORT_GUIDE.md` | Building the catalogue |
| `DATA_UPDATE_PROCESS.md` | Guide updates, closures, regression suite |
| `DEPLOYMENT.md` | Environments, secrets, storage, backup, monitoring |
| `VALIDATION_REPORT.md` | Dataset `2026.07` validation |
| `ACTION_TRIAGE.md` | Open data work |
| `ARCHITECTURE_REVIEW.md` | Decision record — schema |
| `ENGINEERING_REVIEW.md` | Decision record — implementation readiness |
| `MAINTAINABILITY_AUDIT.md` | Decision record — maintainability |
| `CHANGELOG.md` | This file |
