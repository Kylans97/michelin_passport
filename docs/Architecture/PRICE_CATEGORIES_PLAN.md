# Price categories for restaurants and hotels

Status: **restaurants live in production since 2026-12-02** (migration and Dutch prices); the app part ships with the next build. Hotels wait for the pilot. Written 2026-12-02 at the product owner's
request ("Kan je een plan maken voor de prijs categorieen?"), after
"Kunnen we de prijzen pakken van de website van de venues? We zouden dat
straks ook voor hotels kunnen doen natuurlijk. Dat zijn andere prijs range
categorieen dan voor restaurants." Nothing has been created or applied.
The decisions taken on 2026-12-02 are at the end.

## The idea in one paragraph

We store the prices a venue publishes itself, as it publishes them, and
derive the category from them. The category is never typed in by hand,
so it cannot drift from its evidence, and the page can always show the
real figure beside it ("Menus from €105"). Restaurants and hotels get
separate scales because they price different things: a menu per person,
a room per night.

## What we already have

The opening-hours session collected menu prices for all 168 Dutch
restaurants on 2026-12-02, from each venue's own site or its own booking
page only (`supabase/data/enrichment/opening_hours/nl_menu_prices_20261202.csv`
on branch `claude/opening-hours-nl-selection`, not in production):

| | Restaurants |
|---|---|
| At least one confirmed menu price | 94 |
| Only unclear prices (dated PDF, a range, unclear basis) | 31 |
| No price published at all | 36 |
| Closed or skipped | 7 |

Measured on the 94, taking each restaurant's **lowest full dinner menu**
(lunch only when there is no dinner menu; pairings, supplements and
children's menus left out):

| | n | lowest | median | highest |
|---|---|---|---|---|
| No star | 18 | €50 | €70 | €145 |
| One star | 61 | €55 | €105 | €160 |
| Two stars | 14 | €72 | €202 | €265 |
| Three stars | 1 | €299 | | |

One weakness shows up straight away: 85 of 722 price rows say "per person
not stated". Nearly all are tasting menus that are per person in
practice. Even so, the site doesn't say it, so the data has to carry that
gap rather than assume it.

## Restaurants

### Basis

**The lowest full dinner menu per person, drinks excluded**, as the venue
publishes it. That is what an evening at the table costs at the least,
which is what someone choosing a restaurant wants to know. The highest
menu is often a once-a-year showpiece and would push every restaurant a
band up. A la carte only: the band follows a published "three courses
from", or stays empty.

### The four bands (euro, proposed)

| Band | Lowest dinner menu | NL now | Who sits there |
|---|---|---|---|
| € | under €75 | 17 | bistros, the Selection, some one-stars |
| €€ | €75 to €124 | 41 | most one-stars |
| €€€ | €125 to €199 | 27 | upper one-stars, a few two-stars |
| €€€€ | €200 and above | 9 | two and three stars |

The boundaries sit where the Dutch medians fall: no-star restaurants
around €70, one-stars around €105, two-stars around €200. Then a band
says something the stars don't. A €95 one-star and a €160 one-star are
different evenings.

### How it shows

In keeping with the calm UI principle:

- **Detail page:** one quiet line in Location & contact or beside the
  menus: "Menus from €105 · €€". The figure is the fact and the band
  merely summarises it. The date checked is in small type ("as published,
  December 2026").
- **Filters:** one "Price" row inside the existing Filters sheet, four
  options, several allowed. Filtering runs before the Step 8A ranking,
  never replacing or reordering it (settled). Price is never a ranking
  signal.
- **Cards:** nothing at first. Cards already carry stars and the photo.
  A band on every card is the database look we avoid.
- Never gold. The euro signs are in the text colour; the unused ones are
  not shown greyed out.
- No band shown when the newest confirmed price is older than 12 months.
  A stale price is worse than none (the same reasoning as the three-step
  rule for old builds).

### Currencies

Prices stay in the currency the venue publishes. **Never converted**,
because a conversion is a computed number, not the venue's. A band needs
thresholds per currency, so the scale is a small table (currency, band,
from, to) that we fill one currency at a time: EUR first (Benelux and the
rest of the eurozone), then GBP, CHF, USD, JPY and so on as their data
arrives. A restaurant priced in a currency without a scale shows its
figure and no band.

## Hotels

Rooms are priced differently: per night, per room, changing by date and
by demand. A hotel's own site seldom publishes a fixed figure, and a
booking engine's price for a given night is a quote, not a fact about the
hotel.

### Basis

**The lowest standard room per night, as the hotel itself publishes it
as a "from" rate**, with the season when it states one. Booking-engine
quotes, OTAs and Google prices never count. Where the hotel publishes no
"from" rate, the band stays empty. That is the honest answer and may be
the common one.

### Bands (euro, proposed, to check against data)

| Band | Room per night from |
|---|---|
| € | under €300 |
| €€ | €300 to €599 |
| €€€ | €600 to €999 |
| €€€€ | €1,000 and above |

The hotel thresholds are a guess until measured. **First step: a pilot on
20 Key hotels across the Benelux, France and Italy** to learn how many
publish a "from" rate at all. If fewer than half do, hotels get no band
and the plan stops there.

## Data model (one migration, after the decisions)

- `venue_prices`: one row per published price. Columns: venue (restaurant
  or hotel, the way `guide_awards` does it), `kind` (`dinner_menu`,
  `lunch_menu`, `a_la_carte_from`, `room_from`), `menu_name` as written,
  `amount`, `currency`, `per_person` (true, false or null when not
  stated), `includes_drinks`, `courses`, `source_url`, `checked_on`,
  `certainty`, `set_by` and `set_at`. Pairings get a row of their own, so
  the menu price is never mixed with wine.
- `price_band_scales`: currency, venue kind, band, from and to.
- `venue_price_band`: a view taking each venue's lowest current confirmed
  basis price, matching it to its scale and returning the band, the
  figure and its date. `restaurants_full` and `hotels_full` read that
  view; nothing stores the band itself.
- RLS: world-readable, like the catalogue. No client writes.
- **Venues keep their own prices**, the way they keep their opening hours
  (decided 2026-11-02 for hours): through a `set_venue_prices` RPC that
  checks `is_active_venue_manager()`, records who and when, and goes live
  at once. A price is a practical fact the venue changes often, not
  descriptive copy. Every new SECURITY DEFINER function gets its own
  `revoke execute ... from public, anon`. Our collected prices are a
  starting value; the venue's own entry replaces them.

## Order of work

1. Owner decides the open points below.
2. Migration and import of the 94 confirmed NL restaurants (the unclear
   31 stay out until rechecked).
3. Detail page line and the Price filter, in one build.
4. Venue Management: a Prices section beside Opening hours.
5. Collect: the Selection, Belgium and Luxembourg, then country by
   country, with the brief already used (own site only, never guess,
   never convert).
6. Hotel pilot (20 Key hotels); hotel bands only if it shows enough
   published rates.
7. A yearly recheck, because bands disappear after 12 months by design.

## Decided by the product owner, 2026-12-02 ("Yes, recommended")

1. **Basis:** the lowest full dinner menu per person, drinks excluded.
2. **Thresholds:** €75 / €125 / €200 for restaurants; the hotel scale
   stays provisional until the pilot.
3. **Show the figure** beside the band: "Menus from €105 · €€".
4. **"Per person not stated":** first taken as "kept out until the venue
   confirms it"; **revised the same day** ("Count as per person"), after
   the recheck found per-person wording on 1 Dutch page in 71: a menu
   price counts as per person unless the venue says otherwise. The row
   still stores `per_person` null where the venue is silent; the reading
   lives in the view. 83 Dutch restaurants get a band, not 20.
5. **Hotels:** the 20-hotel pilot first; no hotel band before it.
6. **Cards:** no band on cards for now.

7. **Bare amounts** (added 2026-12-02, "Yes, count as euros"): a Dutch
   venue's own menu that prints amounts without a currency sign is read as
   euros. The row keeps a note saying the page showed no sign. Only for
   venues in the Netherlands, where no other currency is possible; anywhere
   else a missing sign still leaves the row out. **Extended to Belgium**
   the same day (product owner, "Yes, count as euros", asked about Album in
   Antwerp): Belgium has no other currency either. Every other country still
   leaves a row without a sign out.

## The questions as they were put

1. **Basis:** lowest full dinner menu (recommended), or the main / signature
   menu?
2. **Thresholds:** €75 / €125 / €200 for restaurants as above?
3. **Show the figure** ("Menus from €105") beside the band, or the band
   alone?
4. **"Per person not stated":** count those prices as per person when
   the menu is clearly a tasting menu, or keep them out until the venue
   confirms? (Keeping them out drops about a tenth of the rows.)
5. **Hotels:** run the 20-hotel pilot first (recommended), or skip hotels
   for now?
6. **Cards:** no band on cards for now (recommended), or a small one?

## Built 2026-12-02 (applied the same day)

- Migration `20261102340000_add_restaurant_prices.sql`: `restaurant_prices`
  (restaurants only; hotels wait for the pilot, so the plan's
  `venue_prices` became restaurant-only), `price_band_scales` with EUR,
  the derived view `restaurant_price_bands`, and `set_restaurant_prices`
  (manager only, live at once, revoked from public and anon).
  `restaurants_full` is left alone: shipped builds read it, and the band
  is read from its own view.
- Import: `supabase/data/enrichment/prices/` (builder, input, the per-person
  recheck, the prepared SQL): 570 prices for 109 Dutch restaurants. 152
  price rows are left out because the venue's page shows no currency.
- App: the PRICE line under the opening hours on a restaurant's page, and
  a Price control beside Country and Cuisine in Explore's restaurant
  search. No Venue Management section yet (step 4).

**What decision 4 does to the Dutch data.** A second read of the 71 pages
without per-person wording (2026-12-02) found it on exactly one (Umeno).
Dutch restaurants simply don't write "p.p." beside a tasting menu. Under
the decision as taken, 20 restaurants get a band from today's data
(29 have a per-person row; drinks-inclusive menus and
other kinds account for the rest). Read as per person wherever the venue
doesn't say otherwise, 83 would (13 / 38 / 27 / 5 across the bands). Whether a menu price may be read as per
person when the venue doesn't say so is the product owner's call; the
data keeps `per_person` null either way, so the rule can change in the
view without touching a row.
