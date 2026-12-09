# The concierge on the website, then availability

Status: **phase 1 live since 2026-12-09** (migration applied, page on
mantelier.app/concierge, a block on the home page). Written 2026-12-09; the public
variant decided the same day; migration `20261102460000` and the page
`site-next/src/pages/concierge.astro` prepared and tested locally the
same day (`docs/Plannnig/CHANGELOG.md`). The migration is on production, so
the page can be merged whenever it should go live. Builds on
`docs/Architecture/CONCIERGE_PLAN.md` (the algorithm and its foundation,
on production since 2026-12-04) and does not change it.

Product owner, 2026-12-09, after asking whether the booking platforms'
connections are public: "ja opzich zouden samenwerkingen wel top zijn,
stel ik zou mijn idee van die concierge eerst op de website alleen doen.
Dat je dus van al die restaurants de beschikbaarheid en dat in combinatie
met ons algoritme aangeraden restaurants krijgt."

## The short version

The website is a good place to start the concierge: no app release, quick
to change, and the questions and suggestions can be tried on real members
before the app screen is final. It does not make availability easier to
get. A booking platform treats a website and an app the same way: real
availability comes only through a partnership with that platform, or
through a venue that authorises the connection. So the plan runs in three
phases, and each one is useful on its own:

1. **The concierge on the website, without availability.** Our algorithm
   and the facts we already hold (opening hours, arrival times, closures,
   party size) decide what is likely open; the member books on the venue's
   own booking page.
2. **Partnerships**, in order of how many of our restaurants each covers:
   Zenchef first, then TheFork, then OpenTable.
3. **Availability in the suggestions** for the venues a partnership covers,
   checked only for the algorithm's shortlist.

## Where our booking links point (read 2026-12-09)

Read-only query on production, grouped by the host of
`restaurants.booking_url`. Of 3,840 restaurants, **1,134 have a booking
link**, almost all in France (543 of 654), Germany (288 of 341), the
Netherlands (158 of 171) and Belgium (122 of 137). Italy, the US, Japan,
the UK, China, Switzerland and Austria have none yet.

| System | Links | Countries |
|---|---|---|
| Zenchef | 236 | BE, DE, FR, LU, NL, PT |
| TheFork (also as LaFourchette) | 145 | BE, DE, ES, FR, NL |
| OpenTable | 52 | mostly DE, some FR |
| Guestonline | 21 | BE, FR |
| SevenRooms | 19 | BE, DE, FR, NL |
| aleno | 15 | DE |
| Tebi | 13 | NL, DE |
| Frank | 12 | NL |
| Overfull | 11 | FR |
| Guestplan | 9 | BE, DE, NL |
| CoverManager | 7 | ES, FR |
| Smaller systems and the venue's own site | the rest | |

Zenchef and TheFork together sit behind about a third of all links.
Dutch restaurants spread over more systems (Tebi, Frank, Guestplan) and
over their own sites, so no single partner covers the Netherlands well.

The count is by host, so it misses a system embedded on the venue's own
domain (two German links are OpenTable widgets on the restaurant's site).
The real share of the big systems is slightly higher than shown.

### Benelux, by the widget on the page (checked 2026-12-09)

To get past that limit for the Benelux, each of the 320 restaurants'
booking link (or, failing that, website) was fetched once and its HTML
searched for the booking system's name. Grouped by owner, since Zenchef
now owns Formitable, Resengo and Tablebooker:

| System | Restaurants | Where |
|---|---|---|
| Zenchef group (Zenchef, Resengo, Formitable, Tablebooker) | about 100 | BE 57, NL 32, LU 9 |
| Guestplan | about 55 | almost all NL |
| Frank | about 24 | NL |
| Tebi | about 22 | NL |
| TheFork | 10 | BE, NL |
| tbls | 7 | BE |
| SevenRooms, Tock | 4 each | |
| WeReserve, TableCheck, OpenTable, others | 1 to 3 each | |
| Two systems named on one page, unclear which books | 9 | |
| Nothing found, page failed or no link | 74 | 51 of them BE |

Zenchef, Guestplan and Frank together cover about 180 of the 320, more
than half. Limits: the check reads raw HTML, so a widget loaded only by
script is missed (likely much of the 74), and a page naming a system
(an old Formitable link, an OpenTable review badge) counts as using it.
The per-restaurant result is not stored; it can be rerun.

## Phase 1: the concierge on the website

### What a visitor does

The same questions as the app (`CONCIERGE_PLAN.md`): the evening's mood,
the cuisine, where. Plus **when and for how many**, because the website
version is about booking: a day, lunch or dinner, and the party size.
`get_concierge_suggestions` already takes all three (`p_date`, `p_slot`,
`p_party_size`, since `20261102430000`):

- a restaurant whose own hours or arrival times show no service that day
  and moment is left out;
- a closure on that day leaves it out;
- a party larger than the venue's stated largest table leaves it out;
- a restaurant with no known hours stays in and is marked `unknown`,
  **never guessed open**.

Each suggestion shows that day's service as we know it ("Open Friday
19:00–22:00") and the menu price, like the app's cards since
2026-12-04 (no reason line: the ranking stays in the background), and
one button: book on the venue's own page. Not "available",
not "tables free": we do not know that yet, and the screen must not
suggest it.

### Signed in or not

**Decided 2026-12-09 by the product owner: a public variant** ("Publieke
variant"), so a visitor who is not signed in gets suggestions too.

- **Signed in:** `get_concierge_suggestions`, the full algorithm, exactly
  as in the app.
- **Signed out:** a new function, `get_concierge_suggestions_public`,
  specified below. Not built yet: it needs a migration, tested on a local
  replay, and its own yes before production.

### The public variant

**In:** the same questions as the full function, minus everything that
needs a caller: mood, cuisine families, place (city, country or a point
with a radius), vegetarian or vegan when asked (no stored preference
exists for a visitor), day, lunch or dinner, party size, limit (at most
10).

**Filters:** identical to the full function: open status, closures on
the chosen day, service on that day and moment, the largest table,
mood, cuisine, place, vegetarian and vegan routes. A restaurant with no
known hours stays in as `unknown`, never guessed open.

So the two cannot drift apart, the filters move into one internal
function (`_concierge_candidates`, granted to nobody) that both public
functions call. That means redefining `get_concierge_suggestions` too:
read production's definition back with `pg_get_functiondef` first and
change only the candidate step; its results must stay identical, checked
by running old and new side by side on the replay.

**Ranking:** only what is not personal. Friends (0.30) and fit (0.20)
drop out; the rest is scaled up to a whole:

| Signal | Full function | Public variant (start) |
|---|---|---|
| Guides and editors | 0.15 | 0.40 |
| Members | 0.20 | 0.30 |
| Ready to go | 0.10 | 0.20 |
| Fresh | 0.05 | 0.10 |

Guides weigh more than members here because members' ratings are still
thin for most places; the shrunk mean already pulls a place with few
visits towards the average. Tune once there is usage.

**Members' ratings stay inside the ranking.** They come from visits
members share with their friends, not with the world, and the public
restaurant pages show no member ratings today. So the public function
uses them for ranking only (three or more, as everywhere), and returns
no counts, no averages and no "Members rate it" reason line. Showing
them publicly would be a separate decision.

**Out:** venue type and id, a reason from the public signals only (the
mood, stars, The World's 50 Best, the Selection, recently opened), and
the day's service (`open_state`, `times_kind`, `times_from`,
`times_until`). No score, no friend or member columns.

**Access:** `SECURITY DEFINER`, because the members' totals read
`visits` rows a visitor cannot. In the same migration: `revoke execute
... from public, anon`, then a deliberate `grant execute ... to anon,
authenticated`, so the grant is explicit rather than the instance's
default. Checked afterwards with `has_function_privilege('anon', ...)`.
The internal `_concierge_candidates` gets the revoke and no grant.

**Load:** anyone can call it, so it must stay cheap. The limit is capped
at 10, the radius at 100 km, and the query timed on production data as
`anon` (read-only, in a transaction that is never committed) before it
ships. If it turns out slow, the website can call it through a cached
function instead of directly.

**Signing in from the suggestions:** beside the button a quiet line
says that signed-in members also get what their friends loved. The
concierge stays useful without an account and becomes a reason to join.

### How the website runs it

`site-next` is static (Astro, rebuilt every three hours). The concierge is
a client-side part of one page that calls Supabase with the member's own
session, the way the account pages already do. No server is needed in
phase 1.

### Prefilled booking links

Many booking pages accept the date, time and party size in the link, so
the member lands on the right day instead of starting over. **Not
verified yet for any system.** Before using it, test each system's link
format by hand on two or three of our venues, record the format and the
test in this file, and only then build the link. A link format we have
not tested is never built; the plain `booking_url` is the fallback.

### What to measure

How often a suggestion's booking button is used, per booking system and
per country, counted in aggregate only (no per-member trail on the venue
side). This tells which partnership matters most, and it is the evidence
for the partnership conversation: "we sent your restaurants this many
diners last month". It is the same kind of click the events click-fee
plan counts; keep the two counts apart, since concierge clicks are not
billed.

## Phase 2: partnerships

### What the big systems offer (checked 2026-12-09)

| System | What exists | Source |
|---|---|---|
| TheFork | A B2B API for partners under contract: "access real-time availabilities" and build your own booking funnel. Rate limits set per contract. Separate Partners API terms of use. | docs.thefork.io/B2B-API/introduction; docs.thefork.io/pdf/LaFourchette-Partners-API-Licence-2.pdf |
| OpenTable | An API partner programme with a request form and a sandbox. Its Booking API lets "third-party platforms" book "tapping into current availability". Partners shown include Eater and ChatGPT. | opentable.com/restaurant-solutions/api-partners/; docs.opentable.com |
| Zenchef | Owns Formitable, Resengo and Tablebooker, and merged with CoverManager (July 2025). Its API lists "check availability"; partners apply at zenchef.com/integrations. Live partners of our kind already read availability and book: AUMEALS (a hotel concierge service), Dinestar, Heerlijk.nl. The restaurant switches a partner on under Settings > Partners. Deep link takes party size and day, no time: `bookings.zenchef.com/results?rid=…&pax=…&day=YYYY-MM-DD`. | zenchef.com/integrations |
| Mozrest | A middleman: one Booking Channel API with live availability across 40+ systems, including Zenchef, Formitable, SevenRooms and CoverManager. The MICHELIN Guide's booking partner. Wants channels "with an established product and a clear route to market". | mozrest.com |
| Guestplan | An "Occupancy API" for partners that checks availability per time slot, a booking API, "no connection fees". Partners include Dinestar and My Lucky Table. No documented deep-link prefill. | guestplan.com |
| Frank | Rotterdam, founder-led (also founded Heerlijk.nl). No public API or partner form, but it already takes bookings from Heerlijk.nl and Dinestar and is on Reserve with Google. Contact frank@meetfrank.app. | meetfrank.app |
| SevenRooms | API documentation only for approved partners; no public application route found. Reachable through Mozrest. | |
| Tebi, WeReserve, tbls | No API or booking channels found (Tebi only Google). | |
| Tock | Its own FAQ says slots cannot be pulled. Not viable. | |

Fees or commission for partner-sent bookings were found for none of the
Benelux systems. Full findings, with a source per claim, are in
`CONCIERGE_BOOKING_PARTNERS_RESEARCH.md` (2026-12-09).

None of these is open to anyone. Each needs an application and a
contract, and each platform decides who it takes on.

### Order and pitch

Revised 2026-12-09 after the Benelux check above.

1. **Zenchef** (about 100 Benelux restaurants, 236 links overall). One
   deal covers four systems; the API and the venue switch already exist,
   and AUMEALS proves they take a concierge-type partner. Ask for the
   same access. Expect a strict security review: in December 2026 NOS
   reported a deposit-fraud wave via WhatsApp linked to Formitable.
2. **Frank** (about 24, many starred). Small and built for outside
   channels, so a conversation, not a form. Ask for what Heerlijk.nl and
   Dinestar have, plus deep-link parameters.
3. **Guestplan** (about 55, nearly all Dutch). Partner availability API
   and no connection fees. Ask them to document prefill links.
4. **Mozrest** once the concierge has numbers to show: one contract for
   SevenRooms, CoverManager and more, mainly outside the Benelux.
5. **OpenTable** (52 links, mostly Germany): the cleanest API and an
   open application, for later international coverage. **TheFork** sends
   guests to book on thefork.com, which conflicts with sending them to the
   venue's own flow; lowest priority.

The pitch: a small, high-end audience that already knows where it wants
to go, sent to the venue's own booking flow, with no paid ranking on our
side.

### The venue route

Some systems let a restaurant connect a tool to its own account. Where
that is possible, a venue that has claimed its page on Mantelier
(`venue_managers_restaurants`) could authorise the connection itself, from
its management screen. This does not need the platform's blessing for
each venue in the same way, and it fits how venue managers already work.
Which systems allow it is **not checked**; ask in each conversation.

### What we do not do

- **No scraping** of booking pages or of their hidden endpoints, and no
  third-party service that does so for us. It breaks the platforms'
  terms, it breaks without warning, and a wrong "table free" is worse
  than no answer.
- No paid placement: an availability partner never ranks higher for
  being a partner.

## Phase 3: availability in the suggestions

Once a partnership is live, for the venues it covers:

- **Server side only.** The partner's keys sit in a Supabase Edge
  Function (or a Cloudflare function next to the site), never in the
  website or the app.
- **Shortlist first.** The algorithm returns its usual ranked candidates
  (say twelve); availability is asked only for those, for the member's
  day and party size. Asking for every restaurant in a city on every
  search would be hundreds of calls, and no partner accepts that.
- **Short cache**: one answer per venue, day, moment and party size,
  kept a few minutes.
- **The venue's own time zone**, as everywhere in this project.
- **Honest when it fails.** If a lookup fails or the venue is not
  covered, the suggestion still shows, without times, with the plain
  booking button. A time is shown only when the partner returned it;
  times are never made up.
- In the algorithm, the **Availability** signal and filter that
  `CONCIERGE_PLAN.md` already reserves (weight 0 today) switch on for
  covered venues. Whether a venue with no free table that evening is left
  out or moved down is a decision for then.

Booking on the member's behalf (in our own screen, through a Booking API)
stays a later decision, as the product owner said on 2026-12-04. Phase 3
shows the times and links to the venue's own flow, ideally prefilled with
the time the member picked.

## Hotels

Not in this plan. Hotel availability runs through channel managers and
booking engines (and Booking.com and Expedia affiliate programmes, which
are built to sell rooms and sit uneasily with no paid visibility). A
separate plan when the concierge grows to hotels.

## Decisions for the product owner

1. ~~Signed-out visitors: sign in first, or a public variant?~~ Public
   variant (2026-12-09).
2. Start the Zenchef conversation now, alongside phase 1?
3. ~~Where the website concierge lives?~~ Its own page, `/concierge`,
   reached from a block on the home page (2026-12-09).
4. Whether concierge booking clicks are shown to venues in their
   insights (aggregate only).

## Not verified

- Prefilled link formats, for every system.
- Whether Zenchef, SevenRooms or the Dutch systems offer availability to
  discovery partners, or venue-authorised access.
- TheFork's and OpenTable's commercial terms and costs for a partner like
  us; only the existence of the programmes is checked.
- The booking-link count by host undercounts systems embedded on venues'
  own domains.
