# New openings: restaurants that opened in the last year

Status: **built 2026-12-02, not applied** (migration `20261102350000_add_restaurant_opened_on.sql`, data `supabase/data/enrichment/new_openings/`, the mark on the restaurant page). Written 2026-12-02 at the product owner's
request: "een stap voor Michelin en andere lijsten zijn, een soort newest
finds waar alleen maar restaurants in staan die in het afgelopen jaar
geopend zijn. Hier zouden we ook op de website mooie lijsten kunnen maken
met Mantelier specials. Hoe we het in de app willen laten zien moet ik nog
over nadenken." Nothing has been created or applied. Open decisions at
the end.

## The idea

The guides look back: a star or a rank arrives a year or more after a
restaurant opens. We look forward. A list of restaurants that opened in
the last twelve months, chosen by us, is something no guide has, and it
gives members a reason to come back.

Two things make it work. The **opening date** is a fact we record with
its source, like an address. Being **on the list** is derived from that
date and today, so a restaurant leaves the list by itself when it turns
one. Nobody maintains the list by hand.

## Name

**"Fresh find"**, decided by the product owner on 2026-12-02 ("je zou in
de app iets van een fresh find keurmerk ofzo kunnen zetten op de pagina
van de venue"). The existing code has a selector called "Fresh Finds"
(`selectFreshFinds`: venues added because a member reported them
missing), but members never see that name: its row reads "New at
Mantelier". So "Fresh find" is free as the visible name. In code the new
concept is called **new openings** (`restaurants_new_openings`,
`opened_on`), so the two never get mixed up there.

## Data

One fact per restaurant, on `restaurants` (it is verified, factual data,
like the address):

| Column | Meaning |
|---|---|
| `opened_on` | The first day the restaurant served guests, as precise as the source allows |
| `opened_on_precision` | `day`, `month` or `year`. A source often says only "opened in March 2026" |
| `opened_on_source_url` | Where the date comes from |
| `opened_on_verified_on` | When we checked it |

The source URL is readable with the rest of the restaurant row (the
catalogue is world-readable at table level); it is a public page, so that
is harmless. Never a guess: a blank date is correct, and a
restaurant without one is simply not on the list.

**Which date counts.** The first service for guests (a soft opening
counts if the venue calls it its opening; a preview dinner for press does
not). For a restaurant that moved or was renamed, see decision 3.

**Sources, in this order:** the restaurant's own announcement (site,
newsletter, its own Instagram post), then the chef's or group's own, then
established press that states the date (a city paper's food pages, a
trade title). Never Google's "opened in", never the date of the first
review, never the date an article was published as if it were the
opening date. MICHELIN's "new" label is not a source: it lags by design,
which is the point of this list.

**On the list** (a view, computed at read time):
- `day` or `month` precision, and the opening falls within the last 12
  months (for a month, the whole month counts as "within" only if its
  first day is within the window, so a restaurant leaves the list on time,
  not late);
- `year` precision never qualifies on its own: "2026" cannot tell whether
  it opened eleven or thirteen months ago;
- open now (`status = open`).

## Who can be on it

The catalogue's own rules still decide what enters the catalogue: a new
opening usually has no star yet, so it comes in through the **Mantelier
Selection** (`editorial_selection`), chosen and verified individually like
every Selection restaurant. A new opening that already holds a star or a
regional rank qualifies too. Being new is never a reason on its own to
enter: the list is "new and chosen by us", not "everything that opened".

## Finding them (the "step ahead")

This is research work, the same shape as event sourcing:
1. Watch the sources where openings are announced first: chefs and
   groups the catalogue already holds (a starred chef's second place),
   city food pages, trade press, the venues' own Instagram.
2. Candidates land in a staging file with the date, its precision and its
   source, never straight into Supabase (CLAUDE.md: Cowork output and
   staging never enter without human review).
3. The product owner picks which become Selection restaurants; the
   import adds them with their opening date, verified like any row.

A first pass can backfill the catalogue itself: the 62 Selection
restaurants and the restaurants added in the last months get their
opening date checked; some will turn out to be under a year old already.

## Showing it

**Website (Astro, `site-next/`):** the guides page builds from one list
of guides (`src/lib/guides.ts`). "New openings" becomes one more guide
there, ordered newest first, each row with "Opened March 2026". On top of
it, **Mantelier specials**: hand-made editorial lists ("Ten openings worth
the trip this winter", "New in Antwerp"), each a short intro we write and
a chosen set of restaurants from the list. Those are our own editorial
words, like the Selection, so they are ours to publish; they never borrow
a guide's language or imply an award.

**App: a Fresh find mark on the venue page** (product owner,
2026-12-02). While a restaurant is on the list, its page carries a quiet
mark near the name and awards: "Fresh find · Opened March 2026". Not
gold (gold stays for stars and Keys) and not a badge graphic: a line in
the page's own type, terracotta at most, like the Selection's own mark.
It disappears by itself when the restaurant turns one. Other places it
could appear later, in rising order of weight:
- a card in Guides beside the Mantelier Selection ("New openings");
- a row in Explore's feed, merged into "New at Mantelier" or beside it;
- "Opened March 2026" as a quiet line on the restaurant's page while it is
  on the list;
- a "New" option in Explore's Filters sheet.
None of them needs the data model to change, so the app can wait for the
decision while the data is collected.

## Order of work

1. Decide the open points below.
2. Migration: the four columns and the view (`restaurants_new_openings`),
   no client write; `revoke` on any new function as usual. Small.
3. Backfill pass on the Selection and recent additions (staging file,
   review, import).
4. Website: the "New openings" guide page, then the first Mantelier
   special.
5. A recurring sourcing pass for new candidates (monthly, Benelux first).
6. App, once its shape is decided.

## Decisions

Product owner, 2026-12-02 ("Ja", with the Fresh find mark): the name is
Fresh find, the app shows it as a mark on the venue page, and the
recommendations below were taken.

1. **Name:** Fresh find (see Name).
2. **Window:** the last 12 months, rolling (recommended), or a calendar
   year ("Opened in 2026")?
3. **Moves and renames:** does a restaurant that moved to a new address,
   or reopened under a new name with the same chef, count as new?
   Recommended: a new concept counts, a move of the same restaurant does
   not.
4. **Scope to start:** Benelux first (recommended), then the cities
   members travel to most?
5. **App:** the Fresh find mark on the venue page first; any list or
   row in Explore later.
