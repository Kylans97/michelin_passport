# For you: a ranking that stays within reach

Status: built and applied 2 December 2026 (`20261102360000_for_you_within_reach.sql`), with the three choices below at their defaults: 40 / 120 / 300 km, no "Worth the journey" card yet, unchanged copy. One change from this plan after testing on the product owner's account: a visit abroad counts toward reach only in a country the member returns to, since a one-off visit is a past trip.

## Why

The product owner, 2 December 2026: "bij mij zie je nu Caprice een 3 sterren
restaurant omdat ik Tacite loved. Maar Tacite heeft helemaal geen ster en
zit in Amsterdam. Caprice in Hong Kong, dus ik zie die link niet. Net zoals
Evvai uit Sao Paulo".

What production does today (`get_explore_for_you_restaurants`, last
redefined in `20261102290000`):

- **Loved** gives +15 to every open restaurant in the world that shares a
  cuisine **family** with any restaurant the member rated 8.5 or more.
  Tacite is French and seasonal-farm, so every French restaurant on earth
  qualifies; Caprice (Hong Kong, French, 3 stars) is one of them.
- **Cuisine**, **favourite cuisine** and **interest** work the same way:
  worldwide, by family. Modern-creative alone covers 2,575 of 5,093
  cuisine rows, and 121 of them are 3-star.
- **Quality** (stars × 3, or × 5 with the fine-dining interest, +4 for
  World's 50 Best) is then added to that, so among the thousands of
  equal taste matches the 3-stars float to the top, wherever they are.
- **Where** only counts as a bonus (home +20, return country +12, trips),
  never as a condition. A taste match on another continent still
  counts in full.
- **Level** is never compared: an unstarred neighbourhood place and a
  3-star tasting room count as alike.

So the reason line ("You loved Tacite") is true, but the link it implies
is not, and that is what the member notices.

## The idea in one line

Recommend places that are **within reach** and **alike** in the ways the
member can feel (cuisine, level, price), and let fame decide only
between places that already qualify.

## Signals

**1. Reach (a gate, not a bonus).** Each candidate gets a reach factor
between 0 and 1. Taste only counts as far as reach allows.

| Where the place is | Reach |
|---|---|
| A city on an upcoming trip | 1.0 |
| Within 40 km of one of the member's own places | 1.0 |
| 40 to 120 km | 0.6 |
| 120 to 300 km | 0.3 |
| A country on an upcoming trip, further away | 0.5 |
| A country they went back to (2+ visits) | 0.4 |
| The stated home country, for a member with under 3 visits | 0.5 |
| Anywhere else | 0 |

"The member's own places" are the locations of their visits, saved places
and followed venues, plus the destination cities of their trips.
`restaurants.location` and `hotels.location` (PostGIS `geography`) are
filled for every open restaurant, so distance is a real measure, not a
guess from the city name.

**2. Likeness to a place they loved or saved**, scored per pair and only
counted when reach is above 0:

- cuisine: the same cuisine 1.0; the same family only 0.5;
- level: the same tier (Selection or unstarred, 1 star, 2 or 3 stars)
  1.0, one tier apart 0.5, two tiers apart 0.1. Tacite and Caprice are
  two tiers apart;
- price band, when both have one: the same band or one apart counts,
  further apart does not. Only 101 restaurants have a band so far (all
  Dutch), so price is a bonus and never required.

"You loved Tacite" is shown only for a pair that clears a threshold on
both cuisine and level, inside reach.

**3. The member's usual level.** This is the median tier of their visits,
raised one step by the fine-dining interest. It replaces today's flat
"stars × 3" with "close to the level you choose". A member who mostly
eats at Selection bistros is no longer flooded with 3-stars.

**4. Favourite cuisines and interests.** These keep their weights, but
they are multiplied by reach like everything else.

**5. Quality** (stars, Keys, World's 50 Best, Selection) is a small
tie-break, capped, and multiplied by reach. It decides among good
matches and never creates one.

**6. Variety.** In each rail, no more than two places in a row from the
same cuisine family, and no more than three from one city unless the
member is travelling there. This is done by re-ranking in SQL after
scoring.

**7. Unchanged:**
- a friend's tip for a trip, and trip cities, stay first;
- visited and saved places are never recommended;
- closed places never appear.

## One honest exception: "Worth the journey"

A member who travels a lot and has the fine-dining interest may want a
great place they can't reach yet. That becomes at most **one** card per
rail, a 3-star or a World's 50 Best top-50 restaurant, with the reason
"Worth the journey". It is never shown as "You loved …". It is optional;
the first version can leave it out.

## Hotels

`get_explore_for_you_hotels` has no taste signal, so this problem is
milder there. Keys × 4 still lifts Key hotels worldwide among equal
matches, though. The same reach factor and capped quality apply.

## How it ships

- One migration replaces both functions. The signature, columns and
  reason kinds stay the same, so shipped builds keep working and show
  the same copy.
- The app changes only if we want new copy ("Like Tacite, which you
  loved"); that would ship with the next build.
- Testing is on a full local replay with fixture members:
  - an Amsterdam member who loved Tacite sees Amsterdam and nearby
    French and seasonal places at about Tacite's level, and nothing in
    Hong Kong or São Paulo;
  - a member with a trip to Hong Kong does see Caprice, for the trip;
  - a member with no signals still gets the editorial rail;
  - before and after timings, since 20261101970000 was a speed fix.
- Every SECURITY DEFINER helper revokes execute from public and anon
  (CLAUDE.md). The ranking functions stay SECURITY INVOKER.

## Decisions for the product owner

1. Reach distances: 40 / 120 / 300 km as above, or tighter?
2. "Worth the journey": now, later, or never?
3. New reason copy in the next build ("Like Tacite, which you loved"), or
   keep "You loved Tacite"?
