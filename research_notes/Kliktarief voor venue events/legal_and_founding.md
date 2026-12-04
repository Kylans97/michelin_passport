# EU/NL legal obligations and founding-partner design for a pay-per-click venue event platform

Research notes, gathered 2026-12-04. This is research, not legal advice. Items marked **[lawyer]** should go to a Dutch tech/platform lawyer before launch. Items marked **[unverified]** were not confirmed against a source in this session.

Context assumed: Mantelier is a Dutch company, small enterprise (well under 50 staff and EUR 10m turnover), Benelux first. Venues (restaurants, hotels, later wine bars) submit events; Mantelier reviews them in-app before publishing; venues pay a few euro cents per click from app/website to their own booking or ticket page, billed monthly; ranking never depends on payment. First ~20 claiming venues get a year of free events; every venue's first 2 events are free; a curated "Mantelier Exclusive" tier is free for venues.

---

## 1. Platform-to-Business Regulation (EU) 2019/1150: does it apply and what does it require?

### Takeaway
Very likely yes: a paid listing service that lets venues present events to consumers and send them to the venue's own booking page fits "online intermediation service", and ACM has supervised P2B in the Netherlands since 8 November 2024. As a small enterprise Mantelier is exempt from the internal complaint-handling and mediation duties, but not from the terms-and-conditions, notice-period, suspension/termination and ranking-transparency duties. The Commission has proposed repealing P2B in the Digital Omnibus (November 2025), but until that is adopted and applies, P2B is in force.

### Cited Findings
- Regulation text (primary source): [EUR-Lex, Regulation (EU) 2019/1150](https://eur-lex.europa.eu/legal-content/EN/TXT/HTML/?uri=CELEX:32019R1150). The regulation requires transparency of terms and conditions including ranking, redress rights for business users, internal complaint handling, data access disclosure, differentiated treatment disclosure and mediation — [EUR-Lex](https://eur-lex.europa.eu/legal-content/EN/TXT/HTML/?uri=CELEX:32019R1150)
- Scope criteria: an information society service (provided electronically at a distance, normally for remuneration), that allows business users to offer goods or services to consumers, with a contractual relationship between platform and business user; applies regardless of where the platform is located — [NautaDutilh via Lexology, Jan 2025](https://www.lexology.com/library/detail.aspx?g=262565b7-c33b-4830-b55a-a56247845c8b)
- Not in scope: pure P2P, pure B2B, "online advertising tools: services focused solely on advertising without facilitating direct transactions", payment services — [NautaDutilh via Lexology](https://www.lexology.com/library/detail.aspx?g=262565b7-c33b-4830-b55a-a56247845c8b)
- ACM has supervised P2B compliance in the Netherlands since 8 November 2024; non-compliance can lead to investigations, penalties and corrective measures — [NautaDutilh via Lexology](https://www.lexology.com/library/detail.aspx?g=262565b7-c33b-4830-b55a-a56247845c8b)
- ACM has published guidelines on the P2B Regulation ("Guidelines for promoting a transparent and fair online platform economy for businesses") — [ACM guidelines PDF](https://www.acm.nl/system/files/documents/guidelines-platform-to-business-regulation.pdf); [ACM announcement (NL)](https://www.acm.nl/nl/publicaties/acm-publiceert-leidraad-over-regels-voor-onlineplatforms-en-onlinezoekmachines). KHN (the Dutch hospitality association) flagged the guidance to its members, naming Booking.com and Thuisbezorgd as examples — [KHN](https://khn.nl/nieuws/acm-publiceert-leidraad-voor-regels-online-platforms)
- Terms and conditions must be in plain, intelligible language, or they can be declared null and void; they must state the grounds for suspension or termination — [NautaDutilh via Lexology](https://www.lexology.com/library/detail.aspx?g=262565b7-c33b-4830-b55a-a56247845c8b)
- Changes to terms must be notified at least 15 days in advance — [NautaDutilh via Lexology](https://www.lexology.com/library/detail.aspx?g=262565b7-c33b-4830-b55a-a56247845c8b)
- Termination of the whole service requires at least 30 days' notice, except for certain pressing reasons; reasons must be stated for suspension or termination — [NautaDutilh via Lexology](https://www.lexology.com/library/detail.aspx?g=262565b7-c33b-4830-b55a-a56247845c8b)
- Terms must describe what data business users can access and how; this is a transparency duty, not an obligation to share data — [NautaDutilh via Lexology](https://www.lexology.com/library/detail.aspx?g=262565b7-c33b-4830-b55a-a56247845c8b)
- Ranking (Art. 5): disclose the main parameters determining ranking and their relative importance; if businesses can pay for better visibility this must be stated, including the effect of payment; preferential treatment of the platform's own offerings must be explained; full algorithm disclosure is not required — [NautaDutilh via Lexology](https://www.lexology.com/library/detail.aspx?g=262565b7-c33b-4830-b55a-a56247845c8b); Art. 5 listed in [CMS DigitalLaws P2B overview](https://www.cms-digitallaws.com/en/p2b/)
- The Commission's 2023 review links P2B Art. 5(5) ranking transparency to helping business users understand how far product quality determines ranking, and notes the DSA mirrors and specifies the P2B ranking obligation — [Commission report COM(2023) 525, EUR-Lex](https://eur-lex.europa.eu/legal-content/EN/TXT/HTML/?uri=CELEX:52023DC0525)
- Internal complaint handling (Art. 11) and mediation (Art. 12): required only above the small-enterprise threshold (more than 50 employees or EUR 10m turnover, as NautaDutilh phrases it); mediation means naming two or more impartial mediators; small enterprises may set up a complaint system voluntarily — [NautaDutilh via Lexology](https://www.lexology.com/library/detail.aspx?g=262565b7-c33b-4830-b55a-a56247845c8b); voluntary-system wording from the regulation recitals: [legislation.gov.uk copy of 2019/1150](https://www.legislation.gov.uk/eur/2019/1150)
- Parity (MFN) clauses must be stated in the terms with the main reasons for them — [NautaDutilh via Lexology](https://www.lexology.com/library/detail.aspx?g=262565b7-c33b-4830-b55a-a56247845c8b)
- The Commission's Digital Omnibus proposal of 19 November 2025 (COM(2025) 837) proposes repealing Regulation 2019/1150 because it "has only residual value" given overlap with the DSA/DMA; repeal would take effect from the date the Omnibus applies — [EUR-Lex COM(2025) 837](https://eur-lex.europa.eu/legal-content/EN/TXT/HTML/?uri=CELEX:52025PC0837); procedure 2025/0360(COD) — [pitch.law](https://pitch.law/academy/digital-omnibus-gdpr-cookies-data-act); commentary as of March 2026 still describes the repeal as proposed ("may repeal") — [ProMarket, 5 March 2026](https://www.promarket.org/2026/03/05/the-eu-may-repeal-p2b-regulation-as-part-of-its-digital-omnibus-it-will-be-an-opportunity-to-ai-proof-the-dma/)

### Inferences
- Mantelier's event listing plus click-out to the venue's booking page looks like intermediation ("facilitating the initiating of direct transactions ... regardless of where those transactions are ultimately concluded" is how the regulation's definition reads, from memory of Art. 2(2); the cited NautaDutilh criteria match). A counter-argument is that pay-per-click traffic resembles an "online advertising tool", which is excluded. Given ACM enforces and compliance is cheap, the practical path is to comply as if in scope. **[lawyer]** confirm qualification.
- Practical P2B checklist for a small platform: (1) venue terms in plain Dutch/English, easily available at every stage including before claiming; (2) a section listing the grounds on which an event can be refused, a venue restricted, suspended or terminated; (3) a written statement of reasons each time an event is refused or a venue is restricted; (4) 30 days' notice for ending a venue's access except for pressing reasons; (5) 15 days' notice of any terms change, with the right to terminate; (6) a ranking section naming the main parameters (the Step 8A order: trip relevance, friend Going, followed host, friend Interested, popularity, chronology) and stating explicitly that payment and the click fee have no influence, and saying how the free "Mantelier Exclusive" tier is presented if it gets any distinct placement; (7) a data-access section (venues get aggregate click counts, not personal data); (8) state whether Mantelier's own content (editorial, Exclusive) is treated differently.
- "Mantelier Exclusive" is a curated tier the platform itself decides on. If Exclusive events get prominence, P2B's differentiated-treatment and ranking duties require explaining that in the terms. **[lawyer]**
- The end of the founding year and any price change are terms changes. Writing the end date and post-free price into the original terms avoids a later "change" that triggers the 15-day notice and the venue's right to terminate; communicating it well ahead is good practice anyway.
- Even if the Omnibus repeals P2B, the DSA keeps similar duties (statement of reasons, ranking transparency for platforms), so building to P2B is not wasted.

### Gaps
- Whether the Digital Omnibus has been adopted or when it will apply, as of December 2026, was not confirmed. Check the [legislative observatory file 2025/0360(COD)](https://oeil.europarl.europa.eu/oeil/en/procedure-file?reference=2025/0360%28COD%29).
- The full ACM P2B guidance PDF was not read in this session; it may contain examples directly relevant to booking/listing sites.
- Exact text of Art. 3(1)/(2) (15 days), Art. 4 (statement of reasons; 30 days), Art. 11(5) (small enterprise exemption per Recommendation 2003/361/EC) was not extracted verbatim in this session; the figures above come from the NautaDutilh note and match the regulation as generally described.

---

## 2. Digital Services Act duties for a small hosting / online platform

### Takeaway
Mantelier hosts venue-submitted event content and shows it to the public, so it is a hosting service and very likely an "online platform". As a micro/small enterprise it is exempt from the online-platform section (Arts. 20-28) and the marketplace section (Arts. 30-32, including trader traceability/KYBC), and from transparency reporting, but not from the baseline duties every hosting service has: points of contact, clear terms, notice-and-action and statements of reason.

### Cited Findings
- No general de minimis exclusion in the DSA, but micro and small enterprises are excluded from certain sections, including transparency reporting and all obligations on online platforms, unless designated a VLOP — [Dechert, 2023](https://www.dechert.com/knowledge/onpoint/2023/2/eu-data-and-digital-drive--10-things-to-know-about-the-digital-s.html). DSA text: [EUR-Lex Regulation (EU) 2022/2065](https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX:32022R2065)
- Article 30 (traceability of traders) applies to online platforms that allow consumers to conclude distance contracts with traders; they must ensure traders can only use the service after providing identification information — [Paul Foley Law](https://www.paulfoleylaw.ie/digital-services-act-dsa/)
- KYBC content: platforms must verify trader information (using trade registers, VIES, or documents), store it securely for six months after the relationship ends, then delete it, and display certain details such as trade-register information to consumers — [Logan Partners](https://loganpartners.com/online-marketplaces-and-the-digital-services-act-understanding-trader-traceability/)
- Marketplaces additionally carry "compliance by design" interface duties and post-purchase notification duties for illegal products — [Freshfields via Lexology, Dec 2025](https://www.lexology.com/library/detail.aspx?g=78f324c8-6b21-465e-aaa3-ebfe443fa1e4)
- The DSA mirrors and specifies the P2B ranking-transparency obligation — [Commission report COM(2023) 525](https://eur-lex.europa.eu/legal-content/EN/TXT/HTML/?uri=CELEX:52023DC0525)

### Inferences
- Duties that apply regardless of size (from the DSA's structure; article numbers from my knowledge, **[unverified]** against the text in this session): single points of contact for authorities and for users (Arts. 11-12); terms that describe content moderation, including the in-app review of events and any algorithmic tools (Art. 14); a notice-and-action mechanism letting anyone report illegal content electronically (Art. 16); and a statement of reasons to the venue whenever an event is removed, refused or visibility restricted (Art. 17). Art. 17 lines up with the P2B statement-of-reasons duty, so one "why we declined this event" template can serve both.
- Whether Art. 30 KYBC would even apply is doubtful: the consumer concludes the contract on the venue's own booking page, not "on" Mantelier. Since the small-enterprise exemption removes Art. 30 anyway, this matters only once Mantelier outgrows small-enterprise status (the exemption continues for 12 months after losing it, per Art. 19 as I recall it **[unverified]**). **[lawyer]** for the growth case.
- Voluntary good practice even though exempt: Mantelier already verifies venues through the claim process (venue managers); recording KvK number and VAT ID during claim costs little and makes the platform "KYBC-ready".
- Advertising labelling (Art. 26) is in the exempt platform section, but consumer law (section 4) may still require disclosure.

### Gaps
- The Dutch Digital Services Coordinator was not confirmed in this session (believed to be ACM, with the AP for some privacy-related aspects **[unverified]**).
- Whether a click-out event listing counts as allowing consumers to "conclude distance contracts with traders" (Art. 30 scope) has no guidance found here.

---

## 3. GDPR and ePrivacy for click logs

### Takeaway
A click log tied to a user account or device is personal data, and hashing an IP does not make it anonymous. The cleanest design is a server-side redirect that records event id, venue id, timestamp and a short-lived pseudonymous id for de-duplication and fraud checks, rolled up into per-venue monthly counts, with the raw rows deleted after the billing dispute window. On the website, any cookie or URL tagging used for this tracking falls under the Dutch cookie rule (Telecommunicatiewet art. 11.7a); EDPB guidance treats URL and pixel tracking as needing consent unless an exemption applies.

### Cited Findings
- Dutch AP: limited analytical cookies with no or minor privacy impact do not need consent under Telecommunicatiewet art. 11.7a, but if they process personal data the site still needs a GDPR lawful basis and must mention them in the privacy statement — [Autoriteit Persoonsgegevens, Cookies](https://www.autoriteitpersoonsgegevens.nl/themas/internet-slimme-apparaten/cookies)
- Tracking cookies require prior, freely given, informed, active consent that can be refused and withdrawn; the AP lists IP addresses among the personal data collected — [AP, Trackingcookies](https://www.autoriteitpersoonsgegevens.nl/themas/internet-slimme-apparaten/cookies/trackingcookies)
- AP enforcement: in November 2025 the AP reported three quarters of warned websites fixed misleading cookie banners and opened investigations into those that did not; a further investigation into misleading banners is listed from October 2026 — [AP, Cookies page news list](https://www.autoriteitpersoonsgegevens.nl/themas/internet-slimme-apparaten/cookies); [AP news, 11 Nov 2025](https://www.autoriteitpersoonsgegevens.nl/actueel/ap-driekwart-websites-past-misleidende-cookiebanner-aan-na-waarschuwing-onderzoek-gestart-naar-weigeraars)
- EDPB Guidelines 2/2023 on the technical scope of Art. 5(3) ePrivacy Directive were adopted 7 October 2024; they state that URL and pixel tracking requires consent under Art. 5(3) because tagged URLs generate information about user actions accessed by the host server — [DGKV summary, Nov 2024](https://www.dgkv.com/web/files/publications/327/files/New%20Publication_EDPB%20Guidelines%20of%20Article%205(3)%20ePD%20(29%20Nov%202024).pdf); consultation page — [EDPB](https://www.edpb.europa.eu/public-consultations/guidelines-22023-on-technical-scope-of-art-53-of-eprivacy-directive_hu?page=4)
- The Digital Omnibus also proposes amendments to the GDPR and the ePrivacy Directive (cookie rules) — [EUR-Lex COM(2025) 837](https://eur-lex.europa.eu/legal-content/EN/TXT/HTML/?uri=CELEX:52025PC0837); [pitch.law](https://pitch.law/academy/digital-omnibus-gdpr-cookies-data-act)

### Inferences
- Lawful basis: the clicking user has no contract with the venue's billing, so "contract" (Art. 6(1)(b)) is weak for the billing log; legitimate interest (Art. 6(1)(f)) for accurate billing and fraud prevention is the likely basis, with a short balancing test documented. **[lawyer]** or a privacy specialist to confirm.
- What to log, minimised: click id, event id, venue id, timestamp (UTC), surface (app/web), and a pseudonymous id (a random per-session or per-day token, or a keyed HMAC of user id rotated periodically) for de-duplicating repeated clicks and spotting click fraud. Avoid storing raw IP; if IP is needed briefly for fraud checks, truncate it or keep it only for days. A plain hash of an IP is still personal data because the IPv4 space is small enough to reverse.
- Retention: keep raw click rows only as long as needed to bill and handle disputes (for example, the billing month plus a short dispute window), then keep only per-venue monthly aggregates. The aggregates and invoices fall under Dutch tax record-keeping (commonly 7 years **[unverified]**), which does not require keeping the personal-data rows.
- Venues should receive only aggregates (counts per event per day/week). P2B's data-access section of the terms is where to state that.
- Implementation choice that limits ePrivacy exposure: count the click server-side when the app or site calls Mantelier's own redirect endpoint, with no cookie, no device identifier, and no parameters appended to the venue's URL. Appending UTM-style parameters to the venue's link sits in the "URL tracking" area the EDPB says needs consent; adding `utm_source=mantelier` without any personal identifier is much lower risk but is still worth a lawyer's view. **[lawyer]**
- In the app, signed-in users: mention click counting in the privacy statement. Under the EDPB's wide reading, even in-app tracking can fall under Art. 5(3); whether a first-party server-side count of a user-initiated navigation is "strictly necessary" for a service the user asked for is unsettled. **[lawyer]**

### Gaps
- No AP guidance found that sets a specific retention period for click or analytics logs.
- EDPB Guidelines 01/2025 on pseudonymisation (hashed identifiers) were not fetched in this session.
- Fiscal retention period (believed 7 years under Dutch tax law) not verified in this session.

---

## 4. Consumer law: ranking disclosure, paid placement, and marking venue-submitted events

### Takeaway
Because payment does not affect ranking, the Omnibus blacklist item on undisclosed paid ranking (UCPD Annex I point 11a) should not bite, but consumers must still be told the main ranking parameters, and it is safest to say plainly that venues pay a small fee per click and that this never changes order. Whether a per-click-billed listing is "paid advertisement" that needs labelling is unsettled and should go to a lawyer.

### Cited Findings
- The Omnibus Directive added point 11a to UCPD Annex I, prohibiting undisclosed advertising and paid promotion in search results; the Commission's 2021 UCPD guidance discusses providers that include paid-for advertising or improve ranking due to direct or indirect payment from third-party traders, under the heading "Disclosure of paid-for advertising and ranking" — [Commission UCPD Guidance, OJ C 526/2021](https://eur-lex.europa.eu/legal-content/EN/TXT/HTML/?uri=OJ:C:2021:526:FULL)
- ACM's P2B guidance cross-refers to its consumer guide, "Leidraad bescherming online consument" — [ACM P2B guidelines PDF](https://www.acm.nl/system/files/documents/guidelines-platform-to-business-regulation.pdf)
- A Commission proposal referenced as COM(2026) 1100 (Digital Fairness Act) concerns the UCPD and B2C practices; a commentary says much of the 2021 UCPD guidance is written into its text — [Danish Parliament EU file](https://www.eu.dk/samling/20261/kommissionsforslag/kom(2026)1100/forslag/2252740/3222578/index.htm); [Datavalley Consulting](https://www.datavalleyconsulting.com/en/post/the-digital-fairness-act-what-the-commissions-proposal-means-for-businesses)

### Inferences
- Duties that likely apply to consumers (from UCPD/CRD as amended by Omnibus, article numbers from my knowledge **[unverified]**): UCPD Art. 7(4a), information on the main ranking parameters where consumers can search offers from different traders, in a dedicated, easily accessible place; CRD Art. 6a for online marketplaces, whether the third party is a trader. The second may not apply if contracts are not concluded on Mantelier.
- Recommended copy, cheap and defensible: a short "How events are ordered" page linked from the feed or Filters, plus a line such as "Venues pay Mantelier a small fee when you click through to book. It never affects which events you see or their order." This also helps with trust, which fits the private-members' register.
- Marking events as venue-submitted ("Shared by the venue" or similar) supports UCPD's rule against hiding commercial intent (Art. 7(2)) and separates venue content from Mantelier editorial and the Exclusive tier. If Mantelier writes editorial about an event that the venue pays clicks for, the commercial relationship should be disclosed near that editorial. **[lawyer]**
- If "Mantelier Exclusive" events are free for venues and chosen editorially, they are not paid placement; if they ever get a ranking boost, that boost must be described as editorial selection, not payment, in both consumer and P2B disclosures.

### Gaps
- The ACM "Leidraad bescherming online consument" was not read in this session; it may contain Dutch-specific examples on ranking disclosure.
- Status and content of the Digital Fairness Act proposal were seen only through secondary snippets.
- No source found on whether pay-per-click listings with organic ranking count as "paid advertisement" requiring an "Ad" label.

---

## 5. Contract basics with venues

### Takeaway
A clickwrap acceptance of venue terms during claim/event submission works in principle, but P2B requires the terms to be plain, easily available before acceptance, and to list refusal and suspension grounds, notice periods and ranking parameters; the right to refuse events should be framed as stated, objective review criteria with reasons given.

### Cited Findings
- P2B terms must be clear and intelligible or risk being declared null and void; grounds for suspension/termination must be stated; 15-day change notice; 30-day termination notice — [NautaDutilh via Lexology](https://www.lexology.com/library/detail.aspx?g=262565b7-c33b-4830-b55a-a56247845c8b)
- DSA terms must describe content moderation; hosting services must give statements of reasons — [Dechert](https://www.dechert.com/knowledge/onpoint/2023/2/eu-data-and-digital-drive--10-things-to-know-about-the-digital-s.html) (general DSA structure); [EUR-Lex 2022/2065](https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX:32022R2065)

### Inferences
- In-app acceptance: record version, timestamp and accepting manager per venue (fits the existing `venue_managers_*` model); re-accept on material changes after the 15-day notice. Dutch law on general terms (Algemene voorwaarden, Book 6 BW) requires the terms to be made available before or at contract conclusion **[unverified]**; providing them as a readable link before the accept button covers this. **[lawyer]**
- Content liability: venue warrants that event details (date, price, chef, wine, availability) are accurate and lawful, and indemnifies Mantelier; Mantelier is a host, not organiser, and the consumer's contract is with the venue. The DSA hosting liability exemption (Art. 6) protects Mantelier as long as it acts on notices; editorial review before publishing does not in itself remove that protection (DSA "Good Samaritan" Art. 7) **[unverified]** **[lawyer]**.
- Right to refuse: publish review criteria (one-off gastronomic event, accurate times per the "unknown times are never fabricated" rule, fits the curated register, lawful), give a reason on each refusal, and offer a way to resubmit or contest. Even though the formal complaint system is not mandatory for a small enterprise, a simple "reply to this decision" channel meets the spirit of P2B and DSA.
- Billing terms: define a billable click (unique per user/event within a window, bots excluded), state the price per click, monthly invoice, minimums or caps, and how disputes over click counts are handled. A monthly spending cap the venue can set reduces surprise invoices.
- Alcohol: winemaker dinners and wine events: Dutch alcohol advertising rules (Reclamecode voor Alcoholhoudende dranken) may apply to how events are presented **[unverified]**; not researched here.

### Gaps
- Dutch-specific rules on B2B general terms (blacklist/greylist apply only to consumers; B2B small businesses have limited protection) not verified in this session.

---

## 6. Founding partner / early-adopter programmes in two-sided marketplaces

### Takeaway
The pattern that recurs is supply first, often with a free or subsidised period and a tool that is useful on its own; launch offers are capped in number, time-limited, and often pair free months with a price lock. Specific published accounts of how OpenTable, Resy, Tock, Thuisbezorgd or Treatwell structured founding offers, and how their free periods ended, were not found in this session; the design advice below is therefore inference.

### Cited Findings
- Across 17 marketplaces interviewed, 14 concentrated early resources on supply; food marketplaces in particular said restaurants drive demand because diners seek their brand — [Lenny's Newsletter, Part 2](https://www.lennysnewsletter.com/p/how-to-kickstart-and-scale-a-marketplace-9ee)
- Twelve supply tactics are catalogued, including direct sales (critical early), subsidising supply, "single-player mode" (a tool useful on its own), referrals and events; most companies relied on only a couple — [Lenny's Newsletter, Part 3](https://www.lennysnewsletter.com/p/how-to-kickstart-and-scale-a-marketplace-911)
- Manual onboarding of early supply; a food marketplace described taking temporary ownership of a restaurant's brand as something restaurants find frightening and that it treats very seriously — [Lenny's Newsletter, Maintaining Quality](https://www.lennysnewsletter.com/p/maintaining-quality-kickstarting)
- OpenTable onboarded restaurants first with a booking-management system to replace pen and paper, then opened to diners; it charges restaurants per seated diner and keeps diners free — [HBS Digital Initiative](https://aiinstitute.hbs.edu/platform-digit/submission/opentable-restaurant-reservations-made-easy/)
- OpenTable has won acclaimed restaurants back from Resy and Tock with better features, aggressive discounts and the Visa programme — [Philadelphia Inquirer, Dec 2024](https://www.inquirer.com/food/opentable-comeback-reservations-resy-tock-20241227.html), as summarised by [Eat App, 2026](https://restaurant.eatapp.co/blog/opentable-vs-resy)
- Toast Tables reached about 5% market share in about fifteen months, with 68% of its restaurants never having used a reservation platform before — [Eat App, 2026](https://restaurant.eatapp.co/blog/opentable-vs-resy) (secondary; not verified against Toast)
- OpenTable charges about USD 1.00-1.50 per network cover plus a monthly plan; Resy, Tock and SevenRooms use flat monthly pricing with no per-cover fee — [Restaurant Snapshot, 2026](https://restaurantsnapshotforghl.com/blog/opentable-vs-resy-vs-tock-vs-sevenrooms-cost/) (secondary)
- A current restaurant-software launch offer: first 500 restaurants get 3 months free, then their price "locked for life"; plus switch offers, contract buyouts up to 12 months, and a referral giving both sides 1 month free; offers stack sequentially — [Penta Order offers page](https://pentaorder.com/offers)
- Grandfathering types: permanent price lock vs. time-boxed grandfathering that converges customers onto the current list price; an illustrative model shows applying an increase to everyone at once could double monthly churn for a quarter — [Webiano, Grandfathered pricing](https://webiano.digital/knowledge-base/saas-startups/saas-pricing/grandfathered-pricing/) (agency explainer; illustrative, not empirical)

### Inferences
Design suggestions for Mantelier's founding programme, derived from the above and from the legal duties in sections 1 and 5:
- **Cap and date it in writing.** "Founding Venue" status for the first 20 claiming venues, with the free year starting at a stated date (first published event or claim date) and ending on a stated date, written into the venue terms from day one so the end is not a P2B "change".
- **Avoid the cliff with a step, not a wall.** Options: (a) a permanent founding discount on the per-click price (for example a lower rate for life or for two years), which is the "price locked" pattern; (b) a monthly free-click allowance after the year; (c) a 2-3 month ramp at half price. A per-click model already softens the cliff, since quiet venues pay little.
- **Give status, not only money.** For a luxury register, the value may lie in the "Founding Venue" mark (non-gold, per the design rules), early access to features, and a direct line to the team. Status that persists after the free year reduces churn at the end.
- **Communicate the end early and repeatedly.** Show the remaining free period in the venue dashboard, send notices at 60 and 30 days before the end (beyond P2B's 15-day minimum for changes), and send a "your year with Mantelier" summary of clicks delivered, so the first invoice arrives with evidence of value.
- **Spending controls from the first paid month.** A venue-set monthly cap and an itemised invoice (clicks per event) prevent surprise bills, which is the main trust risk with usage pricing.
- **Keep the three free mechanisms distinct and simple:** founding year (first 20), first 2 events free (everyone), Exclusive tier (editorial, free). State in the terms which applies when they overlap, as Penta Order does with sequential offers.
- **Ranking independence must hold for founding venues too.** Founding status must not quietly boost ranking, or the "ranking never depends on payment" statement and P2B ranking disclosure become inaccurate.
- **Non-discrimination check.** Offering different commercial terms to the first 20 is normal, but P2B requires differentiated treatment to be described in the terms if Mantelier treats some business users differently. **[lawyer]**

### Gaps
- No primary or trade-press source was found in this session describing founding-partner offers or the end of free periods at OpenTable, Resy, Tock, Airbnb, Uber Eats, Too Good To Go, Thuisbezorgd/Just Eat or Treatwell. Searches in Dutch on Thuisbezorgd/Treatwell/Too Good To Go returned only consumer content.
- No documented case of a marketplace founding programme "going wrong" at the end of the free period was found; the churn figure above is illustrative modelling, not data.
- NFX and a16z marketplace pieces were not fetched within the tool budget.
