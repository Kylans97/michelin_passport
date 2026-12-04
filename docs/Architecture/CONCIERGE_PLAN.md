# The concierge: plan and groundwork

Status: **database foundation applied to production 2026-12-04**
(`20261102390000`); facts staged for review, nothing imported; no screen
yet. Written 2026-12-04.

Product owner, 2026-12-04: "Merge it and start working on it. I think for
now we don't want to book for people but that could be something in the
future. I want to do all the prep work for the concierge service. As when
it's done I might want a full screen discover just asking a few questions
with tappable options with different moods they can press, like different
kitchens they can select + location and that we give a few restaurant
options. In the future we should combine it with availability of those
places but for now we obviously can't yet." And: "then we have to make an
algorithm, use reviews of people in the app, what their friends
recommended, and more."

Builds on `docs/Vision/CONCIERGE_JOURNEY.md` (the research) and
`docs/Architecture/MOOD_SEARCH_PLAN.md` (moods from checkable features).

## What the concierge is, in the app

A full-screen moment in Discover that asks a few questions, each answered
with a tap, and then offers **three to five** places with a short reason
each:

1. **What is the evening for?** The eight moods: Celebrate, Date night,
   Cosy night, Wine first, Something new, Easy weeknight, Worth the
   journey, Cocktails & dance. One, or "Surprise me".
2. **What would you like to eat?** Cuisine families, as many as wanted, or
   "Anything". A vegetarian or vegan menu as one quiet extra.
3. **Where?** Near me, a city, or the city of an upcoming trip.

Then the suggestions. Each has what a guest checks before going (today's
hours, the price band and "Menus from", the guides) and a way to book on
the venue's own site.

**Not now:** booking on the member's behalf, and availability. Both come
later; the ranking has a place for availability, so adding it later
changes no screen.

## The groundwork, in order

1. **Verified facts for every suggested place** (the research's largest
   gap): opening hours, menu prices, a booking link, an opening date. For
   the 65 Selection restaurants first, researched 2026-12-04 into
   `supabase/data/enrichment/concierge/staging/`; then the 317 Benelux
   restaurants. Imports follow the existing price and hours procedures, each
   applied only on a yes. A booking link is only ever one the venue's own
   site gives; `restaurants.booking_url` already exists and is empty.
2. **Features and moods** (`venue_features`, `venue_mood_overrides`, the
   view `restaurant_moods`), from the mood plan, with the Selection's
   researched features as the first import after review.
3. **The suggestions function**, `get_concierge_suggestions`, described
   below.
4. **The editorial pass** for what no website states (candlelit, warm
   interior, noise, worth the journey), by a named person.
5. **The screen**, once 1 to 4 give enough venues per mood and city to
   answer honestly. Until then a mood with too few places says so rather
   than padding the list.

## The algorithm

Two steps, the way discovery already works here (filters first, ranking
after, never instead): the member's answers **filter**, the signals
**rank**.

### Filters (hard)

- Open (`status` open, not a future opening), not closed today when "this
  evening" is the question (closures).
- Fits the chosen mood (`restaurant_moods`), when a mood is chosen.
- In the chosen cuisine families, when chosen.
- In the chosen place: a city, within a radius of a point (40 km by
  default), or a country.
- A vegetarian or vegan menu: when asked, and otherwise from the
  member's own dietary preference (see below). A vegetarian route is a
  vegetarian menu, a fully vegetarian or vegan restaurant, MICHELIN's
  vegetarian or vegan label, or a venue that states it adapts for
  vegetarians (`vegetarian_on_request`); a vegan route needs a vegan menu,
  a fully vegan restaurant or the vegan label. The screen can still ask
  for everything with an explicit "no".
- Never a place the member blocked or reported (none of these exists yet;
  the function leaves room).

### Ranking (soft), each signal 0 to 1, then weighted

| Signal | What it reads | Weight (start) |
|---|---|---|
| **Friends** | A friend recommended it (`venue_recommendations`, readable to friends by name); a friend visited it with 8.5 or more and shared the visit with friends; a friend saved it | 0.30 |
| **Members** | The members' rating of the place: the average of visits shared with friends (never private ones), pulled towards the overall average until there are enough (a shrunk mean, 5 visits to count fully); recommendation count (3 or more, as today); saved by 3 or more members | 0.20 |
| **Fit** | Where the member already dined: their usual level (the median of their visits, one step up with the fine dining interest) and the cuisines of places they rated 8.5 or more (the same cuisine counts most, the same family less); their cuisine families from the profile; their interests (wine and pairings, natural wine, cocktails, private dining, a chef's table, farm to table, stars for fine dining) | 0.20 |
| **Guides and editors** | Stars, Keys, The World's 50 Best, Gault&Millau, the Selection, an editor's note; capped, as in For you | 0.15 |
| **Ready to go** | Hours known, a price band, a booking link: the concierge prefers places it can fully answer for | 0.10 |
| **Fresh** | Opened in the last twelve months, an upcoming event | 0.05 |
| **Availability** | Later. Weight 0 until a source exists | 0 |

Then: places the member visited in the last twelve months drop (a
concierge suggests, it does not repeat), and no more than two of the same
cuisine family, so three suggestions are three different evenings.

The weights are a starting point, kept in one place in the function so
they can be tuned against what members open and save (usage tracking
already records Discover).

### The member's dietary preference

Product owner, 2026-12-04: "it should also use where the user already
dined and what interest they have in cuisines and the dietary restrictions
they have". No profile field for this existed. A new table,
`member_dietary_preferences`, holds vegetarian or vegan, the two the
catalogue can honour today; it is readable and writable only by the member
themselves (RLS on their own row), not on the profile, which friends can
read. Allergies, gluten free and pescatarian are left out on purpose until
venues carry matching facts; allergies are health data and need their own
decision.

### Why this place

Each suggestion carries one short reason, from its strongest signal:
"Recommended by Sophie", "Sophie and Daan loved it", "Members rate it 9.1",
"Like Tacite, which you loved",
"Candlelit and intimate", "Two MICHELIN stars", "Opened in May". For you
dropped its reason lines (2026-12-02, "For you betekent eigenlijk al dat er
een link is"); here, with three to five answers to a question the member
asked, saying why is the concierge's job. One line, never more.

### Privacy

- A friend appears by name only where the friend already shows it to
  friends: a recommendation, a visit shared with friends, a saved place
  (friends can read the wishlist today).
- Everyone else appears only as a number, never below 3, so a number never
  points at one person.
- **Private visits are never read**, not even for an average.
- The function is `SECURITY DEFINER` only because members' totals span
  rows the caller cannot read; it returns places, scores and a reason,
  never another member's rows. Execute is revoked from public and anon in
  the same migration, granted to authenticated.

## How it grows

- **Other venues**: the same shape for hotels (Keys, rates later), events
  (the trip and the evening are already the trigger), wine estates and
  private chefs. The function returns a venue type with each row from the
  start.
- **Availability**: a weight and a filter that switch on once a source is
  connected. Booking for members stays a later decision.
- **Learning**: member mood votes after a visit ("What was the evening
  like?"), and the signals from what members open, save and visit after a
  suggestion.

## Open decisions

- The weights above, or a different balance between friends, members and
  guides?
- Should a suggestion ever be a place the member already visited, for
  example in a "favourites again" mode?
- Is the reason line welcome here, given For you dropped it?
