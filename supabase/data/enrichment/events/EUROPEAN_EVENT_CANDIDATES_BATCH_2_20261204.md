# European event candidates, batch 2 (4 December 2026)

Staging file: `european_event_candidates_batch_2_20261204.csv` (18 rows, 17 events).
Nothing was written to Supabase. Production only gets these after the product owner reviews them and says "apply".

## How this was done

Before searching I read the live `events` table (read only, everything from 1 December 2026 on), `world_event_overview_20261105.csv` (batches 1 and 2, plus the "decide" and "later" rows) and `european_event_candidates_2026_2027.csv`. Together they list 239 known events, and nothing in the new file is among them.

Research ran in four regions through Firecrawl: Benelux and France; Italy, Switzerland, Austria and Germany; Spain, Portugal, UK and Ireland; the Nordics plus central, eastern and southern Europe. A row is only staged when its date is on the venue's or organiser's own page, or on the ticket page they link to. Instagram, Facebook and Google reviews were not used. On a second pass the same day I reopened the page behind every unclear row and every open decision myself. Where the first pass and the page disagreed, the page won.

Columns follow the events schema: type is one of the `events.event_type` values, tags come from the six V1 tags, and the timezone is the venue's IANA zone. A clock time appears only where the page gives one. Links are written as `restaurant:rest_xxxx/CC`, `hotel:hotel_xxx/CC` or `vineyard:vine_xxxx/CC`, and each was checked on code plus country in production. A chef is linked to a restaurant only when a source names the chef there (the event page or the restaurant's MICHELIN Guide page), or when the restaurant carries the chef's name and the star count on the event page matches. The `recommendation` column gives my advice per row; the decision is the product owner's.

## What was found

| Certainty | Rows |
|---|---|
| confirmed | 13 |
| unclear | 5 |

The strongest finds are the chef dinners at starred venues:

- Le Gabriel x Odette at La Réserve Paris, 15 and 16 January 2027: four hands by two three-star chefs, in partnership with Château Cos d'Estournel.
- Pas de mains… Que des copains at L'Oustau de Baumanière, 18 January 2027: ten chefs, EUR 650. Six guest restaurants are now linked.
- Caudalie (Liège) x Ma Langue Sourit, 18 January 2027: lunch at 12:00 and dinner at 19:00, so two rows (one would also work).
- Phil Howard x Hambledon, 5 February 2027, 18:30 to 23:00.
- HERitage of Taste at Schloss Elmau, 7 February 2027, with IKIGAI, Storstad, Mammertsberg and Weingut Dr. Heger.
- Gourmet-Gala 2027 in Starnberg, 24 January 2027: twelve starred chefs.
- JRE and Friends Charity Kitchen Party in Bonn, 18 April 2027.
- Northcote Obsession27, 22 January to 7 February 2027.
- Excelsior Kitchenparty in Cologne, 11 July 2027.

Festivals and galas: Identità Milano 2027 (7 to 9 March), Essência do Vinho Porto 2027 (18 to 21 February), and the Fondazione ATLAS charity gala in Turin (9 February), with its three starred chefs now linked.

## The four open decisions, checked

**1. Caudalie is not a catalogue gap.** Its MICHELIN Guide page lists it without a star, and Gault&Millau Belgium lists it too (I did not read the score). Neither gets a restaurant into the catalogue, so Caudalie stays an external host. Only a Mantelier Selection addition would change that.

**2. Hotel Vier Jahreszeiten Starnberg can never be a hotel row.** Its own site calls it a four-star superior business hotel, and it holds no Key, so scope rule 1 keeps it out. The event row carries the hotel as text. Aubergine (rest_1862) is the hotel's restaurant and is linked as a participant through its chef, Maximilian Moser. The 2025 gala was held in Aubergine, but the 2027 page names only the hotel, so there is no venue link. The check turned up a catalogue gap: Aubergine's `property_name` is empty, although rule 3 says it should name the hotel. That is a data fix for a separate pass; I have not made it.

**3. Baumanière and Turin chefs are now linked, with one trap avoided.**

| Chef | Restaurant | Basis |
|---|---|---|
| Christophe Bacquié | La Table des Amis, Bonnieux (rest_1248) | MICHELIN Guide page names him; 2 stars, as on the event page |
| Stéphanie Le Quellec | La Scène, Paris (rest_0974) | MICHELIN Guide page names her |
| Gérald Passédat | Le Petit Nice, Marseille (rest_1321) | MICHELIN Guide page names him |
| Alexandre Mazzia | AM par Alexandre Mazzia (rest_1326) | named after him, 3 stars match |
| David Toutain | David Toutain (rest_0980) | named after him, 2 stars match |
| Franck Putelat | La Table de Franck Putelat (rest_1342) | named after him, 2 stars match |
| Gian Piero Vivalda | Antica Corona Reale (rest_0398) | MICHELIN Guide page names the Vivalda family |
| Davide Palluda | All'Enoteca, Canale (rest_2137) | MICHELIN Guide page names him |
| Massimo Camia | Massimo Camia (rest_2335) | named after him |

The trap: Bacquié's old three-star restaurant at Le Castellet is still in the catalogue as La Table du Castellet (rest_1407), but Fabien Ferré runs it now. Linking it would have been wrong, and the two stars on the event page are what gave it away. Christophe Michalak (pastry) has no restaurant and stays unlinked. A similar name trap on the Elmau row: Jordans Untermühle is not in the catalogue, and L.A. Jordan in Deidesheim (rest_0194) is a different restaurant.

**4. Cos d'Estournel is confirmed.** The booking page says "En partenariat avec Cos d'Estournel" in both languages. vine_0220/FR is now a participant and the row is tagged Wine. No winemaker is named, so it has no Winemaker tag.

## Unclear rows, checked

| Row | What the page says now | Recommendation |
|---|---|---|
| E2-04 Sogrape Wine Dinner, The Yeatman, 10 Dec | 19:30 cocktail, 20:00 dinner; menu by two-star chef Ricardo Costa; the only wine dinner in December, each in the series with its own producer and date | Include if reviewed before 10 December; same call as the Principal Wine Dinner |
| E2-09 Dîner des Chefs, Le Mezo, 26 Feb | Confirmed as a house-team dinner, no guest chef; venue outside the catalogue | Drop |
| E2-13 Benefiz-Gala, Lörrach, 30 Jan 19:30 | Confirmed: three MICHELIN-starred chefs (Café GUPI, Eckert, Zeik) plus four regional chefs, tombola and party band in a civic hall | Product owner decides |
| E2-17 Summer Opening Ischgl, 2 Jul 19:00 | Confirmed date and time; it opens a mountain-hut dish series, no 2027 chefs, price to follow | Drop for now; revisit when the line-up is out |
| E2-19 Budapest Wine Festival, 15 to 18 Sep | Confirmed dates; open-air festival with tens of thousands of visitors | Product owner decides, same call as Gourmet Fesztivál 2027 |

HERitage of Taste (E2-11) is now confirmed. The page lists its events in date order from Tuesday 8 December, the next ones fall on Sundays that only fit 2027, 7 February is a Sunday only in 2027, and the booking link carries 2027-02-07.

Sol over Gudhjem has left the file. Its page now calls it a "2-dages" (two-day) festival and does not show the 24 to 26 June 2027 date the first pass reported. A date I cannot see on the page does not go in.

## Held back

| Lead | Source | Reason |
|---|---|---|
| Sol over Gudhjem 2027 | solovergudhjem.com | Page text says two days; the reported three-day date is not visible on the page |
| Dîner rhum et caviar, Jardin des Plumes, 4 and 5 Dec 2026 | davidgallienne.fr | Starts before today and will be over before review |
| Da Terra residency, Mandarin Oriental Mayfair, from 18 Jan 2027 | press.mandarinoriental.com | Four-week residency: belongs in the planned pop-up section (decision of 5 Nov), not events. No end date stated |
| Who's Cooking Dinner? 2027, 13 Sep 2027 | leukaemiauk.org.uk | Venue and city not stated |
| Os Melhores do Ano 2026 (Revista de Vinhos), 5 Feb 2027 | essenciadovinho.com | Wine-industry awards gala; ticket page not read |
| Chef's Revolution 2027, Zwolle, 5 and 6 Sep 2027 | dekookclub.nl | Third-party listing only; the official domain does not resolve |
| Taste of Amsterdam 2027 | canalsofamsterdam.com | Secondary sources disagree on the dates; official domain is for sale |
| Taste of London 2027 | london.tastefestivals.com | "Back in 2027", no dates |
| Karels x Olde Marckt four hands, 31 Jan | restaurantkarels.nl/agenda26 | Year not stated, and probably the same event as the staged "decide" row at Olde Marckt on 2027-01-31 (lunch at Karels or dinner at Olde Marckt?) |
| Four hands sterrendiner, 't Schippershuis, 28 Feb 2027 | Instagram only | Needs the venue's own page |
| La Chabotterie x Yann Maget, 30 Jan 2027 | Facebook and Instagram only | Needs the venue's own page |
| Kulinarischer G7-Gipfel, Schloss Elmau, 20 June | schloss-elmau.de | Year not stated, and unlike HERitage of Taste the order of the page does not settle it |
| Festival della Cucina Italiana in Svizzera, 1 to 10 Nov 2027 | ticinowelcome.ch | Press article only; the organiser's site still shows 2026 |
| Battle of Bottles, Oslo, Jan 2027 | gaiagruppen.hoopla.no | Ticket page contradicts itself on the date; an importer's wine fair |
| Gastromasa 2027, Istanbul | listing sites | Trade conference; 2027 date not on the organiser's site |
| Ikarus Hangar-7 guest chefs 2027 | hangar-7.com | Only the 2026 list is published |
| Champagner & Seafood, Excelsior Hotel Ernst, 29 May 2027 | excelsiorhotelernst.com | In-house chef, no guest or winemaker |
| Ketschauer Hof 2027 calendar | ketschauer-hof.com (PDF) | 128-page PDF not read; a good lead for the next pass |
| Hiša Franko 2027 dinners | hisafranko.com | Site blocks scraping behind a bot check |

## Where venues announce events

Most top venues have not published their 2027 one-off dinners yet. What exists for January to March is mostly on Instagram, which this pass did not use. Venues with their own events page (Baumanière, Caudalie, Schloss Elmau, Excelsior Hotel Ernst, The Yeatman, Hambledon) were the productive sources. Organiser sites (12 Monate 12 Sterne, JRE, Identità Golose) gave whole line-ups at once. Spain, Ireland and the Nordics gave almost nothing confirmable. A second pass in February or March 2027 should do better: spring and summer programmes will be out by then, and the Ketschauer Hof PDF and the guest-chef pages of the Spanish and London hotels are still unread.
