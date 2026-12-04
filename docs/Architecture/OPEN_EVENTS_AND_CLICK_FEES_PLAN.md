# Open events, hospitality venues and click fees — plan

**Status:** on the backlog, 2026-12-04 (product owner: not to be built yet). Nothing here is built. The research behind
it is `reports/Kliktarief voor venue events.md` (sources in
`research_notes/Kliktarief voor venue events/`). It extends, and does not
replace, `VENUE_INSIGHTS_AND_SUBSCRIPTIONS_PLAN.md`.

**The idea, in the product owner's words (2026-12-04):** "Mantelier
exclusive events, dat is eigenlijk alles wat er nu instaat. Maar ik wil ook
normale events, dingen die toegankelijker zijn", from wine bars and the rest
of hospitality, "en dan worden we echt het event platform". Venues pay for
the clicks the app sends them: "wanneer er wordt doorgeklikt van de app naar
een bepaalde event van een venue dan tellen we die en betaalt de venue aan
het eind van de maand het aantal doorclicks x een paar eurocent". No paid
visibility. The first venues to claim get a year of free events ("founding
venues"), every venue's first two events are free. Later, with many users,
the same per-click model for click-throughs to every venue, not only events.

---

## 1. What is decided, and what it touches

Decided by the product owner on 2026-12-04:

1. **Two tiers of events.** *Mantelier Exclusive*: what is in the app now,
   chosen by us, at catalogue venues, free for the venue. *Open events*:
   submitted by venues themselves, reviewed in the app before they go live.
2. **No paid visibility.** Payment never changes order, placement or what a
   member sees. This is VISION.md's Monetisation Principle 1 and the trust
   line of the insights plan ("a subscription buys insight, never
   visibility"), kept.
3. **Pay per click-through** from the app or website to the venue's own
   booking or ticket page, billed monthly.
4. **Founding venues**: the first ~20 venues to claim get a year of free
   events. **Every venue's first two events are free.**

What this touches in the settled decisions (CLAUDE.md, DESIGN.md), to be
recorded there with the date before anything ships, as earlier revisions
were:

- **"Not a restaurant directory and not a booking marketplace."** Still
  true: we link out, we do not sell tickets. But venues outside the
  catalogue (wine bars) become hosts of events, which widens what a venue
  is.
- **Venue types.** Today `restaurant`, `hotel`, `private_chef`. Hospitality
  venues need a fourth type, with its own claims and managers tables and
  `is_active_venue_manager()` extended to it (still the single source of
  edit permission).
- **Discovery ranking (Step 8A)** is untouched: trip relevance → friend
  Going → followed host → friend Interested → popularity → chronology.
  Open and Exclusive are ranked by the same rules; Exclusive may sit in its
  own section, never above by money.
- **DESIGN.md "never a promotion"** holds, since nothing is paid for. An
  open event carries a quiet label that the venue submitted it.

## 2. What already exists

| Piece | Where | Use here |
|---|---|---|
| Venue event submission and in-app review | `20261018130000_add_venue_event_submission.sql`, `is_admin()` RPCs | open events go through it unchanged |
| Ticket and website taps on events | `app_usage_events` `ticket_link_opened` (20261101250000), logged-in members only | the start of click measurement, not billable as is |
| Website and booking taps on venues | `venue_link_clicks` | later phase (all venues) |
| Studio dashboard, Stripe plan, VAT via Stripe Tax | `VENUE_INSIGHTS_AND_SUBSCRIPTIONS_PLAN.md` §3 | statements and billing live there, on the website |
| Suppression below 5 people | `studio_suppress` and the `*_shareable` views | click reports follow the same rule |

## 3. The model

From the research; each line says how well it is supported.

| Part | Proposal | Support |
|---|---|---|
| Price per valid click (events) | **€0.25** excl. VAT, range €0.15 to €0.35. "A few cents" is below what collecting it costs (SEPA €0.25 to €0.35 per payment). Test with 5 to 10 venue conversations and the first months of own data | inference from sources |
| What counts | A tap that goes through our own server-side redirect to the venue's page, after the event was opened in the same session | IAB click guidelines, own choices |
| Duplicates | At most 1 billable click per person per event per 24 h; at most 3 per person per venue per day | mechanism IAB, numbers our choice |
| Never billed | Bots and link previews, Mantelier staff and admins, the venue's own managers, clicks after the venue marks the event sold out | IAB/MRC plus inference |
| Monthly cap | Set by the venue, default €50. Above it everything stays visible and live; clicks are simply not billed (a cap that hid the event would make money buy the feed) | inference, Tripadvisor pattern |
| Transparency | Monthly statement per event per day, valid and filtered clicks with the reason; the counting method public | IAB, Google |
| Disputes | 30 days to dispute; corrections as a credit on the next invoice | Google pattern |
| Billing | Statement every month; collect only from €25 outstanding, otherwise carry forward, at the latest each quarter or on leaving | Stripe/Mollie fees sourced, threshold inference |
| VAT | NL venues 21%; EU venues with a valid VAT number "btw verlegd" plus ICP, checked in VIES | Belastingdienst |
| Free | Exclusive always free; each venue's first 2 events free; founding year free for the first 20, then **€0.15 fixed for 2 years** before list price | inference |
| Founding end | End date and the price after it in the terms from day one; messages at 60 and 30 days; a year summary of clicks delivered | P2B notice periods sourced, the rest inference |
| Data | No raw IP, a rotating pseudonymous id, raw rows deleted after the dispute window, monthly totals kept; venues see totals only, never who | AP/EDPB plus inference |
| For members | A page "How events are ordered", and one line that venues pay a small fee per click which never affects order; open events labelled | UCPD plus inference |

**What it earns:** little at first. At 20,000 monthly active members and
€0.25 a click, the research's middle case is about €900 a month in total
(own volume model, no published benchmark). The model is mainly a contract
about trust; the price can move later without losing it.

**Clicks to every venue, later:** a different product. Billing a venue
for clicks only once it has claimed would make claiming a cost for
something unclaimed venues get free, and would choke the flow of
venue-supplied content. So: around €0.10 a click, only inside a voluntary
partner package with value of its own (insights, events), and a venue that
does not take it is shown exactly as now.

## 4. Architecture

### 4.1 Counting: one redirect

- **`go.mantelier.app/e/<event-token>`** (an Edge Function, or a
  Cloudflare Worker in front of it): every ticket or booking link on an
  event, in the app and on the website, goes through it. It records the
  click, then answers `302` to the venue's URL. No cookie, nothing personal
  added to the venue's URL.
- **`event_link_clicks`** (new table, service role only): `event_id`,
  `venue_type`, `venue_id`, `clicked_at`, `actor` (a daily-rotating
  pseudonymous id: the member id hashed with a rotating secret, or for the
  website a hash of a short-lived first-party value), `surface` (app,
  website), `billable` (bool), `excluded_reason`. RLS on, no client policy.
- **Validity is decided at write time** by one function (dedup windows,
  managers and admins, sold out, bot rules), so the statement and the bill
  read the same flag. Raw rows are deleted after the dispute window;
  `event_click_months` keeps the totals per event per month.
- The existing `ticket_link_opened` stays as the analytics event; the
  redirect is the billing record. They are compared in phase 1.

### 4.2 Event tier and labels

- `events.tier` (`exclusive` | `open`), default `exclusive` for every
  existing row; venue submissions become `open`. Only an admin RPC can make
  an event `exclusive`.
- The app: a quiet line "Shared by the venue" on open events; no colour
  change, no badge (DESIGN.md).

### 4.3 Venue side

- **Terms acceptance:** `venue_terms_acceptances` (venue, manager, terms
  version, accepted_at). Required before the first event that could be
  billed, i.e. the third, or the first after the founding year. Accepting
  happens in the app's venue management; **paying is set up on the
  website** (studio), never in the app, so no in-app purchase rules apply
  (re-check App Review Guidelines 3.1 before launch).
- **Programme:** `venue_programme` (venue, `founding` with start and end
  dates, free events used, cap). Written only by admin RPCs and the billing
  job, never by a client (CLAUDE.md: every moderation column through
  `SECURITY DEFINER`, each with `revoke execute ... from public, anon`).
- **Statements** in studio: clicks per event per day, filtered clicks with
  the reason, what is free, what is billed, the cap.

### 4.4 Billing

- **Stripe Billing**, as the insights plan already chose: a metered price
  fed by the monthly billable totals, Stripe Tax for VAT and reverse
  charge, SEPA Direct Debit mandates, invoices Stripe numbers and sends.
  Our own threshold (€25) decides when an invoice is created; below it the
  balance carries forward.
- Mollie is cheaper per collection but has no usage metering; we would
  compute and invoice ourselves. Stripe is less work and already planned.

### 4.5 Hospitality venues (wine bars and the like)

- A new venue type with lighter verification than the catalogue: an own
  website, the address and the pin checked against official registers (the
  way the address work does), no awards, never gold, never in the guides
  or the Selection. Its events are always `open`.
- Its own tables (`hospitality_venues` or narrower, decided then), claims,
  managers, photos, exactly mirroring the existing venue tables.

## 5. Phases

0. **Decisions and checks.** The product owner's choices in §6; the lawyer
   and tax adviser list in §7; venue terms of sale drafted. No code.
1. **Measure, do not bill.** The redirect and `event_link_clicks` for every
   event link, app and website; studio shows the counts to the product
   owner. One app release. One to two months of real numbers replace the
   assumed volumes before a price is fixed.
2. **Open events.** `events.tier`, the label, "How events are ordered",
   terms acceptance in venue management, `venue_programme` with the
   founding venues and the free-event count. Still nothing billed.
3. **Billing.** Statements in studio, caps, Stripe metered billing, VAT,
   the €25 threshold, disputes. The founding year runs from the date in the
   terms, not from this phase.
4. **Hospitality venues.** The new venue type, its claim flow and its open
   events.
5. **Later: clicks to all venues,** only as a voluntary partner package,
   once member numbers make it worth a venue's while.

Phases 1 and 2 can ship together; 3 waits on §7.

## 6. Decisions for the product owner

1. The price per click: €0.25 list (research), or another figure in the
   €0.15 to €0.35 range, after phase 1's numbers.
2. The default monthly cap (proposal €50) and the collection threshold
   (proposal €25).
3. Founding: how many venues (20), how long (a year), and the step after
   it (proposal €0.15 fixed for 2 years).
4. Whether the first two free events count per venue for life or per year.
5. Stripe (planned, less work) or Mollie (cheaper per payment).
6. Which hospitality venues are in: wine bars only first, or also cocktail
   bars, wine shops with tastings, producers.

## 7. For a lawyer and a tax adviser, before phase 3

- Whether Mantelier falls under the P2B Regulation (EU 2019/1150), or
  outside it as an advertising tool; ACM supervises it in the Netherlands.
  If it applies: 15 days' notice of term changes, 30 days before ending a
  venue's access, reasons for refusing an event, ranking parameters
  published. The Digital Omnibus proposes repealing P2B; its status now is
  unverified.
- How Exclusive and founding status are described as different treatment.
- Whether an organic listing with a click fee needs an advertising label.
- The GDPR basis and retention of the click log, and whether server-side
  counting without consent is fine on the website (AP, EDPB 2/2023).
- Clickwrap acceptance of the terms in the app.
- Alcohol advertising rules for wine events (not researched).
- VAT: that the service falls under the general B2B rule, that OSS stays
  out of scope, VAT on any prepaid credit, and the retention period for
  the records.

## 8. Risks

- **Trust.** A member who suspects paying venues are shown more. Guard:
  decision 2, the ordering page, and a cap that never hides anything.
- **A bill a venue cannot check.** Guard: the statement with filtered
  clicks and reasons, the public method, disputes.
- **Small volumes.** Many statements will be a few euros for a long time.
  Guard: the threshold, and measuring before pricing.
- **Quality of open events.** More review work for the admins; published
  review criteria and a reason with every refusal (also a P2B and DSA
  duty).
- **The end of the founding year.** Guard: the date and the price after it
  are in the terms from day one, with a step instead of a wall.
