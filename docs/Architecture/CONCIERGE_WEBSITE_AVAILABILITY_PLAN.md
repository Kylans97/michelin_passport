# The concierge on the website, then availability

Status: **plan, nothing built.** Written 2026-12-09. Builds on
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

Each suggestion shows that day's service as we know it ("Dinner from
19:00") and one button: book on the venue's own page. Not "available",
not "tables free": we do not know that yet, and the screen must not
suggest it.

### Signed in or not

`get_concierge_suggestions` is granted to `authenticated` only and needs a
caller: its friends and fit signals read the member's own circle. The
website already has member sign-in (`site-next/src/pages/account/`).

- **Signed in:** the full algorithm, exactly as in the app.
- **Signed out:** two options, a decision for the product owner.
  1. Ask to sign in before the suggestions. Simple, no new function, and
     the concierge becomes a reason to join.
  2. A public variant that ranks on guides, the Selection, members' totals
     (never below 3) and "ready to go" only, without friends or fit. This
     needs its own function, granted to `anon`, returning only what the
     public site already shows. A new migration; its own review.

  Recommendation: option 1 first. It needs no new backend, and the
  personal signals are what makes the concierge different from a guide.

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
| Zenchef | A "Become a partner" route on its integrations page. **No public statement found** that it gives availability to a discovery platform; to be asked. | zenchef.com/integrations |
| SevenRooms, Guestonline, aleno, Tebi, Frank, Guestplan | Not checked yet. | |

None of these is open to anyone. Each needs an application and a
contract, and each platform decides who it takes on.

### Order and pitch

1. **Zenchef** (236 of our links). French, strong in Paris, Amsterdam and
   Berlin, and our largest group by far. Ask about availability for a
   discovery partner, and about venue-authorised access.
2. **TheFork** (145). The API is documented and built for exactly this.
   Mind that TheFork is a marketplace of its own; its terms may restrict
   how its availability is shown next to other systems'.
3. **OpenTable** (52, mostly Germany). Open application, sandbox.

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

1. Signed-out visitors: sign in first, or a public variant?
2. Start the Zenchef conversation now, alongside phase 1?
3. Where the website concierge lives: its own page (`/concierge`), or a
   block on the home page leading there.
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
