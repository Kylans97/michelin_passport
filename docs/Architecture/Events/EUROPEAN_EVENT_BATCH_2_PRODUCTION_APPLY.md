# European event batch 2: production apply

Added to production on 2026-12-04, after the product owner approved the recommended rows ("Apply recommended rows"). Research and checks: `supabase/data/enrichment/events/EUROPEAN_EVENT_CANDIDATES_BATCH_2_20261204.md`. Candidate rows: `european_event_candidates_batch_2_20261204.csv`. SQL as run: `european_event_batch_2_apply.sql`.

## 1. What was approved

- The 14 rows marked "include" in the candidate file: E2-01 to E2-08 except E2-09, plus E2-10, E2-11, E2-12, E2-14, E2-15 and E2-16.
- **Not applied:** E2-09 Le Mezo and E2-17 Ischgl (recommended to drop), and E2-13 Lörrach and E2-19 Budapest (left to the product owner, not decided yet). Sol over Gudhjem was held back before this step.

## 2. Just before writing

- I reopened the pages for E2-01, E2-02, E2-03, E2-12 and E2-14 with no cache, since they had only been read during research. Date, time and price all matched. The Excelsior ticket page gives "Sonntag, 11.07.2027 17:00 Uhr" and EUR 212. Hambledon gives 18:30 arrival and a 23:00 finish. The other rows had been reopened earlier the same day.
- The host venues (Northcote, The Yeatman, Le Gabriel, L'Oustau de Baumanière, Schloss Elmau, Excelsior Hotel Ernst) had 0 followers, so the publish trigger had no one to notify.
- **Local test:** a full replay of every migration (`supabase start` on a scratch copy without `.temp/`) with 30 restaurants, 5 hotels and 1 vineyard loaded as fixtures. The first run wrote 14 events, 31, 5 and 1 links and 23 tags. The second run stopped at the guard ("16 event(s) already present"; the two Caudalie rows share a URL and date, so each matches twice). Times converted correctly in every zone, and date-only events kept empty times.

## 3. Counts

| Table | Before | After | Change |
|---|---:|---:|---:|
| events | 98 | 112 | +14 |
| event_restaurants | 112 | 143 | +31 |
| event_hotels | 12 | 17 | +5 |
| event_vineyards | 0 | 1 | +1 |
| event_tag_assignments | 159 | 182 | +23 |
| notifications (followed_venue_event) | 0 | 0 | +0 |

No catalogue row, chef link, attendance, photo or migration was created, and no existing event was touched. `event_vineyards` gets its first row: Château Cos d'Estournel on the Le Gabriel x Odette dinner.

## 4. After writing

Every new row was read back from production with its links and tags, and all of it matches the plan. Times are stored only where the page states them: seven events have a start time, and only Hambledon has an end time. The JRE party's "around 7 pm" end stays out of `end_time` and is kept in the admission note.

**Not tested:** how these events look in the app. None of them has a photo.

## 5. The events

| Row | Event | Date | Time | Links (H host, V venue) or external host | Tags |
|---|---|---|---|---|---|
| E2-04 | Sogrape Wine Dinner | 2026-12-10 | 19:30 | hotel_2859 (H, V), rest_3806 | wine |
| E2-05 | Partitions Etoilées \| Le Gabriel x Odette | 2027-01-15 to 01-16 | – | rest_0060 (H, V), hotel_711 (V), rest_0125, vine_0220 | four_hands, guest_chef, wine |
| E2-06 | Four hands dinner Caudalie x Ma Langue Sourit (lunch) | 2027-01-18 | 12:00 | rest_0285; external: Caudalie | four_hands, guest_chef |
| E2-07 | Four hands dinner Caudalie x Ma Langue Sourit (dinner) | 2027-01-18 | 19:00 | rest_0285; external: Caudalie | four_hands, guest_chef |
| E2-08 | Pas de mains… Que des copains | 2027-01-18 | – | rest_1261 (H, V), hotel_2003 (V), rest_1248, rest_1326, rest_0974, rest_1321, rest_0980, rest_1342 | guest_chef |
| E2-02 | Obsession27 | 2027-01-22 to 02-07 | – | rest_2548 (H, V) | guest_chef |
| E2-10 | Gourmet-Gala 2027 | 2027-01-24 | 18:00 | rest_1862, rest_1901, rest_2070, rest_2069, rest_1944, rest_2080, rest_1965; external: 12 Monate 12 Sterne | guest_chef |
| E2-01 | Phil Howard x Hambledon | 2027-02-05 | 18:30 to 23:00 | rest_2491; external: Hambledon Vineyard | four_hands, guest_chef, wine |
| E2-11 | HERitage of Taste | 2027-02-07 | – | hotel_25 (H, V), rest_0207, rest_2083, rest_0246 | guest_chef, wine, winemaker |
| E2-15 | Charity Gala Dinner 2027 | 2027-02-09 | – | rest_0398, rest_2335, rest_2137; external: Fondazione ATLAS Italia ETS | charity, guest_chef |
| E2-03 | Essência do Vinho Porto 2027 | 2027-02-18 to 02-21 | – | external: Essência Company (Revista de Vinhos) | wine |
| E2-16 | Identità Milano 2027 | 2027-03-07 to 03-09 | – | external: Identità Golose | – |
| E2-12 | JRE and Friends Charity Kitchen Party 2027 | 2027-04-18 | 15:00 | rest_2115, rest_2096, rest_0213, rest_1900; external: JRE-Germany | charity, guest_chef |
| E2-14 | Excelsior Kitchenparty | 2027-07-11 | 17:00 | hotel_162 (H, V) | guest_chef |

## 6. Follow-ups found on the way

- Aubergine (rest_1862) has an empty `property_name` although it is the restaurant of Hotel Vier Jahreszeiten Starnberg (scope rule 3). This is a catalogue fix for a separate pass, logged in the Michelin_Database changelog when it is made.
- E2-13 Lörrach and E2-19 Budapest still wait for the product owner's decision.
- The Sogrape dinner is on 10 December, so it is only in the app for six days.
