# Reservation system partner access: Benelux research

Researched 2026-12-09. Goal: live availability (date, time, party size) plus a deep link into the venue's own booking flow, through official channels only. No scraping.

Legend: **[V]** verified on an official page of the company (or its documentation) at the URL given. **[S]** secondary source (press, trade media, aggregator). **[I]** my inference, not stated anywhere. **[?]** looked for and not found.

---

## 0. Two facts that change the picture

### 0.1 One group now owns most of the Benelux market: Zenchef
- Zenchef merged with Formitable (NL) in 2023, acquired Resengo (BE) in 2023 and Tablebooker (BE) in Feb 2024. **[V]** "After Resengo and Formitable, Tablebooker joins Zenchef". The release says the merger brings Zenchef to 6,000 restaurants in Belgium and 19,000 in Europe, and Tablebooker's CEO became VP Revenue Belgium & Luxembourg. https://www.zenchef.com/tablebooker-joins-zenchef
- Formitable's own site: Formitable, Resengo and Zenchef came together under the Zenchef name in early 2024. **[V]** https://formitable.com/en/formitable-becomes-zenchef
- Resengo's old partner API sign-in (partner.resengo.com/signin) now redirects to zenchef.com/integrations. **[V]** (observed redirect on 2026-12-09)
- Zenchef merged with CoverManager (Spain) on 15 July 2025: "over 36,000 restaurants across 20 countries". **[V]** (investor press releases) https://psgequity.com/news/covermanager-and-zenchef-join-forces-to-create-a-leading-european-restaurant-revenue-management-platform , https://bullhoundcapital.com/articles/covermanager-merges-with-zenchef/
- **Consequence:** one Zenchef partnership covers Zenchef, Formitable, Resengo and Tablebooker venues. Four of the systems on the list are one deal. **[V for ownership; I for "one API covers all"; see §1 for evidence that legacy Formitable venues still run partly on Formitable code]**

### 0.2 An aggregator already connects to Zenchef and SevenRooms: Mozrest
- Mozrest (Wembley, UK) sells a **Booking Channel API**: "Search real-time availability, create bookings, and process payments across 40+ reservation systems with one integration". Steps: venues, areas, **availability**, bookings, payments, webhooks; sandbox, then accreditation before go-live. **[V]** https://doc.mozrest.com/bc/
- Its booking-channel FAQ names SevenRooms and Zenchef among 60+ connected systems. **[V]** https://mozrest.com/en-gb/solutions-for-booking-channels/
- Its partner directory lists Zenchef, "Formitable by Zenchef", SevenRooms and CoverManager. It does **not** list FRANK, Tebi, Guestplan, TheFork, OpenTable, TableCheck, WeReserve or TBLS. **[V]** https://mozrest.com/partners/
- Mozrest is the MICHELIN Guide's booking technology partner. **[V]** https://mozrest.com/en-gb/press-releases/mozrest-partners-up-with-the-michelin-guide/
- Caveat, in its own words: Mozrest "is designed for booking channels with an established product and a clear route to market". A pre-scale startup may be turned away or asked to wait. **[V]** (same FAQ page). Pricing is not published. **[?]**
- Zenchef's own help centre confirms the route: Quandoo "is connected to the Zenchef API via the partner Mozrest". **[V]** https://help.zenchef.com/hc/en-gb/articles/27116604564765-Quandoo

### 0.3 Reserve with Google as a signal
Google's own partner list (https://www.google.com/maps/reserve/partners, read 2026-12-09) includes: **ZenChef, Formitable, Resengo, Tablebooker, Meet Frank, Tebi, Guestplan, SevenRooms, TheFork, OpenTable, TableCheck, Tock, Resy, CoverManager, Libro, MozRest**. **Not** listed: WeReserve, TBLS. **[V]**
So every system on the list except WeReserve and TBLS already exposes real-time availability to at least one third party (Google).

---

## 1. Zenchef (incl. Formitable, Resengo, Tablebooker)

**API / availability**
- Public description of the Zenchef API. The supported list includes "Check availability and opening hours of the restaurant", create and modify reservations, and booking webhooks. **[V]** https://help.zenchef.com/hc/en-gb/articles/27690768125597-Zenchef-API
- Two routes in that article: (a) a single restaurant or group asks help@zenchef.com for docs; restaurant needs the **Grow subscription** or a special agreement; (b) "If you want to create an official partnership and integration with Zenchef: register via https://www.zenchef.com/integrations". **[V]**
- Rate limits are published: 100 calls/min for fast calls, sequential for slower ones. **[V]** (same article)
- Legacy Formitable REST API is still documented publicly, with an Availability endpoint, app-store style "Expose your integration as an APP" model, and a downloadable Swagger file. **[V]** https://formitable.com/en/developers/rest/ . Whether new partners are still onboarded on it, versus the Zenchef API, is **[?]**. A third-party crawl says 379 of 4,342 Zenchef domains still load Formitable widget code **[S]** https://technologychecker.io/technology/zenchef

**Channel partners (third parties that send guests)**
Each of these has a Zenchef help article stating it "is connected to the Zenchef API" and can retrieve availability and create bookings, activated by the restaurant in Settings > Partners > "Reservation services": **[V]**
- AUMEALS (hotel concierge booking): https://help.zenchef.com/hc/en-gb/articles/23496462641693-AUMEALS
- Dinestar (DiningCity): https://help.zenchef.com/hc/en-gb/articles/17932367735709-Dinestar-DiningCity
- Heerlijk.nl: https://help.zenchef.com/hc/en-gb/articles/25436880843293-Heerlijk-nl
- Quandoo via Mozrest: https://help.zenchef.com/hc/en-gb/articles/27116604564765-Quandoo
- Bonnie, Assistent.ai (AI phone): https://help.zenchef.com/hc/en-gb/articles/26141070508701-Bonnie , https://help.zenchef.com/hc/en-gb/articles/17866645446301-Assistent-ai
- Reserve with Google: https://help.zenchef.com/hc/en-gb/articles/16644935066397-Reserve-with-Google
- A third party (Best Byte) states Zenchef takes bookings from Google, Tripadvisor and the MICHELIN Guide but not TheFork. **[S]** https://www.bestbyte.nl/industrie/hospitality/thefork-zenchef-koppeling

The AUMEALS model is the closest precedent to this app: a third-party discovery product reading availability per connected restaurant, restaurant opts in with one click, bookings tagged with the partner as source. **[V]**

**How to apply / cost**: partner form at https://www.zenchef.com/integrations (category options include "Booking" and "Content (blog, guide, paid advertising, etc.)"). **[V]** No partner fee or per-cover commission for channel partners published. **[?]** Zenchef brands itself "commission-free" for restaurants **[V]** (Tablebooker release). Whether the *restaurant* must be on Grow for a *partner* integration is unclear; the Grow requirement is stated for the restaurant-initiated route. **[?]**

**Deep link** **[V]** https://sdk.zenchef.com/configure.html?restaurant=378183
`https://bookings.zenchef.com/results?rid=<RID>&pax=<n>&day=YYYY-MM-DD` plus optional `firstname`, `lastname`, `phone`. **No documented time parameter.** **[V for absence in that table]**

**Market / company**: HQ Paris, Belgian and Dutch presence via acquisitions; 6,000 BE restaurants (own claim, Feb 2024). **[V]** Not small: PSG-backed, 36,000 restaurants after CoverManager. **[V]**

**Note (current event):** On 2 Dec 2026 NOS reported a fraud wave of fake WhatsApp deposit requests to restaurant guests; a Zenchef spokesperson pointed to the Formitable system. **[S]** https://nos.nl/artikel/2641965-hack-reserveringssysteem-treft-horeca-verzoek-om-aanbetaling-via-whatsapp . Expect Zenchef partner security review to be stricter right now. **[I]**

---

## 2. FRANK (meetfrank.app)

**API / availability**: no public API or developer documentation found. **[?]** (api.meetfrank.com is a different company, MeetFrank OÜ, an Estonian jobs app. Do not confuse.) **[V]**
**Channel partners** (FRANK's own integrations page): Reserve with Google, Dinestar, Heerlijk.nl, Bonnie, HeyLuna, Mollie, Nappkin, Lightspeed (upcoming), Annoncer, Feedelity. **[V]** https://www.meetfrank.app/integraties
- Heerlijk.nl and Dinestar are inbound booking channels; on the Heerlijk page the restaurant controls in FRANK "when guests can book via HEERLIJK.nl", i.e. FRANK already exposes availability to an outside channel. **[V]** https://www.meetfrank.app/integraties/heerlijk , https://www.meetfrank.app/integraties/dinestar
- On Google's Reserve partner list as "Meet Frank". **[V]**
**How to apply**: no partner form found. Contact frank@meetfrank.app, +31 10 360 2999. **[V]** https://www.meetfrank.app/en/contact
**Deep link params** for widget.workspace.meetfrank.app: not documented anywhere public. **[?]**
**Market / company**: Rotterdam (all job openings based in Rotterdam). **[V]** https://www.meetfrank.app/en/careers . Founded by Arthur Bassant, founder of HEERLIJK.nl; launched in January, expanding to Belgium; goal 5,000 restaurants in five years; used by starred restaurants. **[S]** https://www.entreemagazine.nl/ondernemen/van-sterrenzaak-tot-strandtent-iedereen-wil-ineens-frank . LinkedIn data says founded 2025. **[S]** Customer story with two-star De Kromme Watergang. **[V]** https://www.meetfrank.app/en/customer-stories-de-kromme-watergang
**Read**: small, young, founder-led, already built for inbound channels, focused on high-end Dutch restaurants. Most approachable of the large Dutch systems. **[I]**

---

## 3. Tebi

**API**: Tebi's integrations page lists bookkeeping, staff and HR tools, and Google bookings; no partner booking channel and no developer API. **[V]** https://www.tebi.com/integrations . APIs.io also says Tebi "does not currently offer an API". **[S]** https://apis.io/providers/tebi/
**Channel partners**: Reserve with Google only (since release 1.78, availability 90 days ahead; "Tebi doesn't charge commission on reservations from Google"). **[V]** https://help.tebi.com/en/articles/674799-set-up-reserve-with-google
**Deep link**: a share link and per-service direct links exist; no documented date, time or party-size parameters. **[V for links; ? for params]** https://help.tebi.com/en/articles/482821-implement-the-tebi-widget-on-your-website , https://help.tebi.com/fi/articles/777171-create-a-reservation-service
**Company**: Amsterdam, founded 2021 by Adyen co-founder Arnout Schuijff; €30M raise led by CapitalG in June 2025. **[S]** https://www.bloomberg.com/news/articles/2025-06-10/alphabet-s-capitalg-backs-adyen-co-founder-s-latest-startup-tebi , **[V]** https://capitalg.com/portfolio/tebi/
**Read**: POS first; reservations are a free add-on. No evidence of any third-party booking channel besides Google. Hard. **[I]**

---

## 4. Guestplan

**API**: three APIs, stated in its docs: **[V]** https://docs.guestplan.com/#/api_reference
- Booking API: Guestplan Ultimate customers or Guestplan partners.
- **Occupancy API: "available to Guestplan partners. Check availability for specific time slots at a restaurant."**
- Export API: Ultimate.
Request via support; "A separate API key is created for approved integrations."
**Channel partners**: Reserve with Google (incl. Services), Dinestar, Nappkin, My Lucky Table, Breeze.Social, HeyLuna, Nostradamus. **[V]** https://www.guestplan.com/integrations/ , https://www.guestplan.com/product-update/new-integrations/
**Cost**: "Integrations without Connection Fees"; "Zero per cover fees across all booking channels" (restaurant side). **[V]** https://www.guestplan.com/integrations/ , https://www.guestplan.com/compare/ . Partner-side fees **[?]**.
**Deep link**: hosted booking link per account and per service; JS/anchor commands `#gstpln_openBookingWidget?serviceCode=…&account=…`. **No date, time or party-size prefill documented.** **[V]** https://docs.guestplan.com/#/direct_link , https://docs.guestplan.com/#/websitedevelopers
**Company**: since 2006 (originally eTender), "thousands of restaurants". **[V]** https://docs.guestplan.com/ . HQ not confirmed on an official page. **[?]** De Librije (3 stars, Zwolle) moved from Formitable to Guestplan. **[S]** (NOS, above)
**Read**: the only system besides Zenchef and OpenTable with a documented, named **availability API for partners**. Mid-sized, Dutch-origin. Good candidate. **[I]**

---

## 5. SevenRooms

**API**: real API with availability search and booking, but documentation is gated behind individually provisioned accounts for approved venue operators and integration partners. **[S]** https://apis.io/providers/sevenrooms/ , https://supergood.ai/api-report-card/sevenrooms . Official page: "100+ integrations and a flexible API". **[V]** https://sevenrooms.com/platform/integrations-apis/
**Channel partners**: Google, Facebook, Instagram, TikTok and "leading reservation partners globally". **[V]** https://sevenrooms.com/platform/booking-channels/ . Connected to Mozrest **[V]** (§0.2).
**How to apply**: no public partner form found on sevenrooms.com for booking channels. **[?]** Practical route: Mozrest. **[I]**
**Deep link**: no official documentation of date or party-size URL parameters found. **[?]**
**Market**: global (NY HQ). Benelux share **[?]**. Large company; low priority for a small startup approaching directly. **[I]**
Note: Firecrawl's catalogue includes a SevenRooms availability provider that reads public widget data. That is widget scraping and is out of scope by the brief.

---

## 6. TheFork / TheFork Manager

**API**: TheFork Developers Portal has a B2B API ("Create your very own booking funnel… Access real-time availabilities") for **restaurants, groups and CRM**, and a POS API; "partner resources are forthcoming". **[V]** https://docs.thefork.io/B2B-API/introduction , https://docs.thefork.io/
**Affiliate**: TheFork Partners API Terms of Use (2021) grant affiliates restaurant and availability data so users "then book TheFork Restaurants on the TheFork Site". **[V]** https://docs.thefork.io/pdf/LaFourchette-Partners-API-Licence-2.pdf . A current affiliate sign-up page on thefork.com was **not found** [?]; a third-party affiliate directory lists a programme **[S]** https://affi.io/m/thefork
**Channel partners**: TheFork + Tripadvisor + MICHELIN Guide "privileged partnership". **[V]** https://guide.michelin.com/en/take-advantage-of-the-privileged-partnership-between-the-michelin-guide-thefork-and-tripadvisor
**Fees**: restaurants pay a per-booking commission for TheFork-marketplace bookings; widget bookings are commission-free. **[V]** https://support.theforkmanager.com/s/article/How-can-I-check-the-fees-applied-to-TheFork-bookings?language=en_US , https://www.theforkmanager.com/en/restaurant-software-price . Amount for affiliate-sent bookings **[?]**.
**Read**: Any deep link would land on thefork.com, not the venue's own flow, which conflicts with the product brief. Tripadvisor-owned. **[I]**

---

## 7. OpenTable

**API**: best-documented. Online Booking (Consumer) API v2 with a Single Search availability endpoint (`/v2/availability/{rid}`, date-time window, `party_size`). **[V]** https://docs.opentable.com/
**Apply**: partnership form → Developer Portal → choose Booking Partner API, including an **"Availability only"** tier with monthly pricing shown in the portal. **[V]** https://docs.opentable.com/ , https://www.opentable.com/restaurant-solutions/api-partners/become-a-partner/
**Deep link**: the availability response returns `booking_url` (opentable.com/book/validate?rid=…&d=…&p=…&ref=…), for affiliate partners who add their referral id to `ref`, and `booking_restref_url` (opentable.com/restref/client?rid=…&dateTime=…&partySize=…&restref=…), restricted to restaurant groups. **[V]** (docs, Availability section)
**Channel partners**: MICHELIN Guide booking partnership. **[V]** https://guide.michelin.com/en/booking-partnership-between-the-michelin-guide-and-open-table
**Market**: low Benelux presence **[I]**; Booking Holdings; strict platform policy (no scraping, credentials per partner). **[V]**

---

## 8. Tock

**API**: Data Exports, Guest Profile Ingest, reservation and guest webhooks only. Their FAQ: "Is it possible to pull available bookings for a restaurant? **Not at this time**." API keys are requested by a venue's Account Owner. Contact addresses are @resy.com. **[V]** https://tock.zendesk.com/hc/en-us/articles/25447494175508-API-FAQ
**Read**: no availability API for anyone. Tock is folding into Resy (American Express) **[S]** https://hackceleration.com/labs/best/restaurant-reservation-software . Not viable. **[V/I]**

---

## 9. TableCheck

**API**: components include Directory, Availability, Web Booking, Booking. Access by email to api@tablecheck.com; portal approval; "Booking v1 is only accessible to 1st party users (venue operators themselves or their integration partners)"; "We reserve the right to deny requests without reason"; "Fees may vary." **[V]** https://tablecheck.atlassian.net/wiki/spaces/API/overview
**Web Booking v1**: lets "your diner users book reservations via the TableCheck website". **[V]** https://tablecheck.atlassian.net/wiki/spaces/API/pages/48595292/Web+Booking+v1
**Market**: Tokyo-based, strong in Asia and luxury hotels; Benelux share **[?]**. Clear process, few Benelux venues. **[I]**

---

## 10. WeReserve (app.wereserve.nl)

Integrations: Mollie, Social Deal, Annoncer, Pasy, Leat, MICE, Scanfie. No booking channels, no API mentioned. **[V]** https://www.wereserve.nl/koppelingen
Not on Google's Reserve partner list. **[V]**
€75/month, no commission, 15 years in business; team of three named people (product, commercial, development), Eindhoven and Amsterdam. **[V]** https://www.wereserve.nl/functies , https://www.wereserve.nl/overons
**Read**: tiny and approachable, but nothing to plug into today; it would be a custom build on their side. **[I]**

---

## 11. TBLS (tbls.app)

90 restaurants, 162,000+ reservations (own homepage). **[V]** https://tbls.app . Terms governed by Belgian law. **[V]** https://tbls.app/terms-of-service . No API, no channel partners and no Google Reserve listing found. **[?]/[V]**
**Read**: very small Belgian start-up; same position as WeReserve. **[I]**

---

## 12. Others
- **Libro**: on Google's Reserve partner list **[V]**; no Benelux presence found **[?]**.
- **CoverManager**: now part of Zenchef (§0.1); on Mozrest **[V]**.
- **Resy**: MICHELIN Guide booking partner (US) **[V]** https://guide.michelin.com/us/en/booking-partnership-between-the-michelin-guide-and-resy ; Tock is folding into it **[S]**.
- **Dinestar / DiningCity, Heerlijk.nl**: not reservation systems but Dutch *channels* already plugged into Zenchef, FRANK and Guestplan. Their contracts are the model for what this app would sign. **[V]**

---

## 13. Summary table

| System | Partner availability API | Channel-partner precedent | Deep-link prefill documented | Approach |
|---|---|---|---|---|
| Zenchef (+Formitable, Resengo, Tablebooker) | Yes, partner route via form [V] | AUMEALS, Dinestar, Heerlijk, Quandoo/Mozrest, Google [V] | date + party size, no time [V] | Form + Mozrest |
| FRANK | Not public [?] | Heerlijk, Dinestar, Google [V] | No [?] | Email founder team |
| Tebi | No [V/S] | Google only [V] | No [?] | Low odds |
| Guestplan | Yes, Occupancy API for partners [V] | Dinestar, My Lucky Table, Google [V] | service/account only [V] | Support request |
| SevenRooms | Gated [S] | Google, social, Mozrest [V] | No [?] | Via Mozrest |
| TheFork | B2B for restaurants; affiliate terms (2021) [V] | MICHELIN, Tripadvisor [V] | thefork.com only [I] | Off-brief |
| OpenTable | Yes, incl. availability-only tier [V] | MICHELIN [V] | Yes, booking_url with ref [V] | Form; little Benelux use |
| Tock | No availability [V] | — | — | Not viable |
| TableCheck | Yes, by approval, fees [V] | Google [V] | [?] | Email; little Benelux use |
| WeReserve | No [V] | None [V] | [?] | Custom only |
| TBLS | No [?] | None found | [?] | Custom only |

---

## 14. Ranking: first three to approach

1. **Zenchef (group), ideally through Mozrest as well as directly.** Highest value by far: one relationship covers Zenchef, Formitable, Resengo and Tablebooker, which are a large share of Benelux fine dining (6,000 Belgian restaurants on their own figure). Highest certainty: a documented availability endpoint, a one-click restaurant opt-in under "Reservation services", and several live precedents of exactly this kind of discovery partner (AUMEALS, Dinestar, Heerlijk.nl). The deep link with `pax` and `day` is already documented. Two routes: the partner form at zenchef.com/integrations (pick "Booking" or "Content"), and Mozrest's Booking Channel API, which also unlocks SevenRooms and CoverManager. The friction: Zenchef is big, and right now under security pressure after the December fraud reports. Mozrest asks for "an established product". Lead with the curated, high-intent MICHELIN audience. **[V facts, I judgement]**

2. **FRANK.** A small Rotterdam company, founded by the Heerlijk.nl founder, built for inbound channels from day one (Heerlijk.nl and Dinestar push bookings into FRANK against FRANK-controlled availability) and actively winning starred restaurants. No public API, so this is a conversation, not a form. That cuts both ways: a startup partner pitch is likely to be heard. Ask for the same access Heerlijk.nl and Dinestar have, plus documented deep-link parameters. **[V facts, I judgement]**

3. **Guestplan.** The only Dutch-origin system that names a partner **Occupancy API** for checking time-slot availability, with no connection fees, existing booking partners (Dinestar, My Lucky Table) and at least one three-star client (De Librije, per NOS). It lacks documented date and party-size deep-link parameters; ask for them. **[V facts, I judgement]**

Not first: OpenTable has the cleanest self-serve process and deep links, but few Benelux restaurants use it. Keep it for later international coverage. Tebi, WeReserve and TBLS offer nothing to connect to. Tock cannot expose availability. TheFork sends guests to thefork.com.

---

## 15. What I could not find or verify
- Fees or commission for partner-sent bookings at Zenchef, FRANK, Guestplan, Mozrest, SevenRooms and TableCheck. None publish one. OpenTable shows pricing only inside its portal.
- Any official FRANK API, partner form or widget URL parameters.
- A documented **time** parameter in any Benelux system's deep link (Zenchef has date and party size only).
- SevenRooms' booking-channel application route and widget parameters.
- A live TheFork affiliate sign-up page (only the 2021 API terms PDF and a third-party listing).
- Benelux market share numbers per system from a neutral source. Only Zenchef's own Belgian figure and a third-party domain crawl.
- Guestplan's HQ city on an official page.
- Whether Zenchef requires restaurants to be on the Grow plan for a partner (rather than restaurant-built) integration.
