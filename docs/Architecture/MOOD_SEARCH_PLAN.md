# Searching by mood: plan

Status: **proposal, nothing built.** Written 2026-12-04 from the product
owner's question "what we have to do if we want people to search for
restaurants based on their mood", then "based on this we should see what
venue information we need to define which mood(s) they fit", and "Yes,
write it up". No migration exists; this document says what one would need
to do.

## The idea in one paragraph

A member picks a mood in Explore search ("In the mood for… Date night") and
gets restaurants that fit it, ordered by the For you ranking they already
have. We never tag a mood directly by feel. We collect **checkable features**
of a venue (a fireplace, a sommelier on the floor, a bar open after dinner)
with a source and a date for each, and a mood follows from those features by
a written rule. The editors can add or remove a mood by hand, with a reason.
That keeps search by mood inside the never-guess rule: every mood on a venue
can be traced to a fact, a venue's own word, or a named editor's judgement.

## The eight moods

Agreed with the product owner on 2026-12-04 ("The long table I don't really
like, but maybe add a cosy night, date night, Cocktails & dance ... I like
the other moods"). Eight is the most that fits one quiet row; a new mood
replaces one rather than being added.

| Mood | What it means |
|---|---|
| Celebrate | A big night out: a birthday, an anniversary, a promotion |
| Date night | Intimate, quiet tables, a room you can talk in |
| Cosy night | Warm and unhurried: candles, comfort, winter evenings |
| Wine first | A serious wine list or pairing, a sommelier who matters |
| Something new | Opened in the last twelve months |
| Easy weeknight | Relaxed, shorter menu, no planning weeks ahead |
| Worth the journey | A destination you would travel for |
| Cocktails & dance | A bar, music, an evening that carries on after dinner |

## What we already store

Counted in production, read only, on 2026-12-04, for open restaurants
(3,834; 317 in the Benelux; 65 in the Selection):

| Information | All open | Selection (65) | Feeds |
|---|---|---|---|
| MICHELIN stars | 3,613 (162 three stars) | none: all 65 are unstarred | Celebrate, Worth the journey |
| Cuisine | 3,574 | all | Every mood, as a filter beside it |
| Our about text (starting value) | 637 | 59 | Reading only, not a signal |
| Inside a hotel | 518 | 2 | Date night, Celebrate |
| Hosts events | 88 | | Celebrate |
| Menu prices | 137 (56 with a pairing) | 28 (4 with a pairing) | Easy weeknight, Wine first, Celebrate |
| Opening hours | 51 | 26 | Easy weeknight, Cocktails & dance |
| Opening date | 30 (6 in the past year) | 30 | Something new |
| Booking window | table exists (`20261101400000`); research staged, see `supabase/data/enrichment/booking_windows/` | | Easy weeknight |
| Visits with an atmosphere rating | 82 of 111 restaurant visits | | Member signal, later |
| Venue-supplied photos | 0 | 0 | Nothing yet |
| Editor's notes | 1 in total | | Nothing yet |

Hours, prices and opening dates are thin outside the Selection, so a mood
built only on what we have would be empty for most of the catalogue. The
pilot fills them in for the 65 at the same time as the new features.

## The features to collect

Each feature has one allowed set of values, a source, a source URL where
there is one, the date it was checked and who checked it. Blank means
unknown, never "no".

### The room
| Feature | Values | Usual source |
|---|---|---|
| `room_size` | intimate (about 30 covers or fewer), medium, large | Site when it states covers; otherwise editorial |
| `candlelit` | yes, no | Editorial; the venue |
| `fireplace` | yes, no | Site, editorial, the venue |
| `warm_interior` | yes, no | Editorial |
| `terrace` | yes, no | Site |
| `noise` | quiet, lively | Editorial; members later |

### Seating
| Feature | Values | Usual source |
|---|---|---|
| `bar_seating` | yes, no | Site |
| `chefs_table` | yes, no | Site |
| `private_room` | yes, no | Site |
| `max_group` | a number of guests | Site (group booking page) |

### Wine and drinks
| Feature | Values | Usual source |
|---|---|---|
| `sommelier` | yes, no | Site (team page), MICHELIN text |
| `wine_list_size` | small (under 100), medium, large (over 500 references) | Site when the list is published |
| `natural_wine_focus` | yes, no | Site |
| `cocktail_bar` | yes, no | Site |

### The evening
| Feature | Values | Usual source |
|---|---|---|
| `bar_after_dinner` | yes, no | Site |
| `music_nights` | days, e.g. `Fri,Sat` | Site, Instagram, the venue |
| `dj` | yes, no | Site, Instagram, the venue |
| Kitchen hours | existing `restaurant_opening_hours` | Site |

### Booking and menu
| Feature | Values | Usual source |
|---|---|---|
| `a_la_carte` | yes, no | Menu |
| `short_menu` | yes, no (a menu of four courses or fewer) | Menu; or from `restaurant_prices.courses` |
| `walk_ins` | yes, no | Site |
| Booking window | existing table | Booking windows research |

### Occasions
| Feature | Values | Usual source |
|---|---|---|
| `celebrations_welcome` | yes, no (the site says so) | Site |
| `celebration_touch` | short text, e.g. "cake on request" | Site |

### Vegetarian and vegan
Added 2026-12-04 (product owner: "can we do something with restaurants
that specialise in vegan and or vegetarian food? That could help with a
part of our users", then "Yes, add them"). Two different needs: restaurants
that serve only vegetarian or vegan food, and restaurants with a real
vegetarian or vegan menu, which is what most vegetarian guests at fine
dining restaurants look for.

| Feature | Values | Usual source |
|---|---|---|
| `fully_vegetarian` | yes, no | MICHELIN's own cuisine label (23 open restaurants on 2026-12-04), the site |
| `fully_vegan` | yes, no | MICHELIN's own cuisine label (12), the site |
| `vegetarian_menu` | yes, no (a full vegetarian menu or tasting menu, not a single dish) | Menu; `restaurant_prices.menu_name` (22 restaurants have a named vegetarian or vegan menu) |
| `vegan_menu` | yes, no (as above, fully vegan) | Menu |

"Can be adapted on request" is not a vegetarian menu: it is noted, not
counted. A mention in our own about text is not a source either (74 of
them mention vegetarian or vegan food without saying what is offered).
These feed a "Vegetarian menu" and "Vegan menu" option in the Filters
sheet, a quiet line on the venue page, a private dietary preference in the
profile that For you can respect, and a Guides collection. The MICHELIN
Green Star stays out (settled: no Green Star in award history).

Several features are worth showing on the venue page on their own, quietly
("Chef's table · Private room · Sommelier"), which pays back the research
even before mood search exists.

## From features to moods (draft rules, for review)

A venue fits a mood when its rule holds. Unknown features never count as
a match. The editors can override in either direction, with a reason.

| Mood | Fits when |
|---|---|
| Celebrate | A tasting menu (a dinner menu of six courses or more) **and** (stars, or Selection) **and** (`private_room` or `celebrations_welcome` or price band €€€ or €€€€) |
| Date night | (`room_size` intimate **or** `noise` quiet) **and** (`candlelit` **or** inside a hotel) **and** not (`room_size` large **and** `noise` lively) |
| Cosy night | `warm_interior` **and** (`fireplace` **or** `candlelit`) **and** `room_size` not large |
| Wine first | `sommelier` **and** (a pairing price **or** `wine_list_size` large **or** `natural_wine_focus`) |
| Something new | `opened_on` within twelve months, at day or month precision |
| Easy weeknight | Open on at least two evenings from Monday to Thursday **and** (`a_la_carte` **or** `short_menu`) **and** (`walk_ins` **or** a booking window of fourteen days or less) **and** price band € to €€€ |
| Worth the journey | Three stars, **or** on The World's 50 Best (1 to 100), **or** an editorial flag |
| Cocktails & dance | `cocktail_bar` **and** (`bar_after_dinner` **or** `music_nights` **or** `dj`) |

## Where the information comes from

1. **The venue's own site and menus**, fetched with Firecrawl and checked
   like the price imports: chef's table, private room, sommelier, cocktail
   bar, à la carte, terrace, walk-ins, group size.
2. **Editorial judgement**, by a named person, recorded like a Selection
   pick: room size when not stated, candlelit, warm interior, noise. It is
   judgement, so it is labelled as ours and the venue may correct it.
3. **The venue itself**, in its management screen: every feature, reviewed
   before it goes live, like about text.
4. **Members**, later: after a visit, one optional question, "What was the
   evening like?", with the mood words as answers. Counted only once enough
   members agree (five, to start); whether it is ever shown is still open.

Not a source: AI reading reviews or descriptive text and deciding a mood.
At most it may suggest values for a person to check, the way bios are
starting values.

## What a migration would need (not written)

- `venue_features`: venue type and id, feature, value, source (`site`,
  `editorial`, `venue`, `member`), source URL, checked on, set by; one row
  per venue and feature. World readable, written only by `service_role`
  and, for a venue's own submissions, through a reviewed path.
- `venue_mood_overrides`: venue, mood, add or remove, reason, set by, set
  on.
- A view `venue_moods` that applies the rules above plus the overrides, so
  the rules can change without touching data.
- Later, `visit_moods`: visit, mood, chosen by the member; RLS like visits.
- Every new `SECURITY DEFINER` function with its own revoke from public and
  anon, per CLAUDE.md.

## The pilot

1. **Agree** the vocabulary, the features and the rules (product owner).
2. **Research the 65 Selection restaurants** into
   `supabase/data/enrichment/moods/venue_features_selection_20261204.csv`:
   features from their own sites, plus the missing hours (39), prices (37)
   and opening dates (35) in the same pass, per the standing rule that
   additions arrive complete.
3. **Editorial pass** on the judgement columns, by the product owner or
   Joelle, with their name in `checked_by`.
4. **Review**, then the migration and import, applied only on a yes.
5. **A mood row in Explore search** for TestFlight, Selection only, with
   usage tracking on which moods are tapped and what members do next.
6. Then the 317 Benelux restaurants, then outward.

## Open decisions

- Should member moods ever show publicly, or only feed the ranking?
- Who does the editorial pass, and how often is it rechecked?
- Should the features appear on venue pages before mood search ships?
