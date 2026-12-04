# How people phrase restaurant searches and requests (US and Benelux)

Research date: 2026-12-04. Google Trends figures below were pulled on 2026-12-04 through the Firecrawl Trends provider (`firecrawl-trends`, `trends/interest_over_time`), which returns Google Trends Explore data. Window: last 12 months (30 Nov 2025 to 5 Dec 2026, weekly buckets, web search, all categories).

**Method note for every Trends number in this file.** Google Trends values are relative, not search counts. Within one comparison (max 5 terms) the single highest week across all terms is set to 100 and everything else is scaled to it. To compare more than five terms I repeated one anchor term in every batch (NL/BE: `brunch`; US: `brunch near me`) and rescaled each batch so the anchor = 100. This chaining adds rounding error, especially when a batch value is small (single digits), so treat the indexes as an order-of-magnitude ranking, not precise ratios. A value of 0 or "insufficient volume" means Google has too little data to report, not zero demand. Exact-phrase intent cannot be isolated: Trends measures searches containing the words, and a term like "outdoor seating" also catches furniture shopping.

---

## 1. Published data on restaurant search behaviour (near me, occasion, quality, cuisine, attribute terms)

### Takeaway
The generic local query dominates by an order of magnitude: in the US "food near me" and "restaurants near me" dwarf every occasion or attribute term, and in the Netherlands the top restaurant queries are city names and cuisines. Quality terms ("best", "michelin") are the strongest modifier after location; occasion and vibe terms ("romantic", "date night", "birthday", "view") are small as typed search terms but are exactly what AI and concierge requests add. Most widely quoted "near me" statistics are 2015 to 2018 Google data and should not be presented as current.

### Cited Findings

**Google "near me" and "open now" (official but dated)**
- Google search interest in "near me" rose 34x from 2011 to March 2015 and nearly doubled in the prior year; 80% of "near me" searches came from mobile in Q4 2014. Many top weekend "near me" searches were generic: "restaurants near me", "breakfast near me", "coffee near me" (Google data, 28 to 29 March 2015). — [Think with Google, I-Want-to-Go Moments (PDF)](https://www.thinkwithgoogle.com/_qs/documents/305/i-want-to-go-micro-moments-d.pdf)
- "Near me" searches spiked 55% during Christmas and New Year and are more common on weekends. — [Think with Google, I-Want-to-Go Moments (PDF)](https://www.thinkwithgoogle.com/_qs/documents/305/i-want-to-go-micro-moments-d.pdf)
- Google-published figures, all US, all old: mobile searches for "food open now" / "stores open now" 2.1x (March 2016 vs March 2015); "near me today/tonight" +900% and "open"+"now"+"near me" +200% (H2 2015 vs H2 2017); comparable local searches *without* "near me" grew 150% (2015 to 2017), outgrowing "near me" itself, because people expect local results without asking. The often-quoted "76% visit within a day" is a May 2016 Google-commissioned diary study (1,000 US smartphone users). "46% of searches are local" was never published by Google. — [Digital Applied, Local SEO Statistics 2026 (secondary, but it traces each figure to the original Think with Google article)](https://www.digitalapplied.com/blog/local-seo-statistics-2026-data-points)
- Yext (2019): searches for "open now" tripled in the two years before; example voice query "Hey Siri, where's the best pizzeria near me that's good for kids?" — [Yext, How Restaurant Brands Can Succeed in Search (PDF, 2019)](https://www.yext.com/wp-content/uploads/2019/08/Yext_RestaurantsInSearch_Aug2019.pdf) (old; not re-verified against Google)
- UK: searches for "romantic restaurants" in February 2020 were up 25% on 2019 and start rising three weeks before Valentine's Day, with a 69% week-over-week spike in Valentine's week (2019). — [Think with Google UK, Seasonal Moments calendar (PDF)](https://www.thinkwithgoogle.com/_qs/documents/9697/TwG_Seasonal_Moments_UK.pdf)

**Where local searches start (2026 surveys)**
- BrightLocal (US, 1,227 consumers who searched for a local business in the prior three months, July 2026): 52% started their latest local search on Google Search, 9% on Google Maps; 71% used Google Search at some point, social media 30%, AI tools 23%, review sites 19%. Only 2% started on an AI tool and used nothing else; 43% of AI starters went on to check Google. 75% decided in under 30 minutes and 72% looked at three or fewer businesses. — [Digital Applied summary of BrightLocal July 2026](https://www.digitalapplied.com/blog/local-seo-statistics-2026-data-points) (I did not open the BrightLocal primary page for this July study; unverified against primary)
- BrightLocal Local Consumer Review Survey 2026 (published Feb 2026): use of ChatGPT and other generative AI tools for local recommendations rose from 6% to 45% in one year, making AI the third most used recommendation source after Google and Facebook. — [BrightLocal LCRS 2026](https://www.brightlocal.com/research/local-consumer-review-survey/)
- Note the two BrightLocal numbers measure different things (45% "ever used AI for local recommendations" vs 23% "used AI during the most recent local search").

**Yelp search data (US, year-over-year growth in Yelp searches)**
- Yelp 2027 Food & Drink Forecast (Nov 2026): searches for "vibey dinner spots" +1,300%, with speakeasy lounges, candlelit restaurants and experiential dining also surging; ambience is "a top reason for choosing a restaurant among Yelpers"; pop-up restaurants +62%; "small bites near me" +291%; big-portion food +467%; high-protein restaurants +342%; "hot and new bakeries" +359%. — [Nation's Restaurant News, 20 Nov 2026](https://www.nrn.com/menu-trends/yelp-reveals-trends-that-will-rise-to-the-top-in-2027)
- Yelp 2026 forecast: "all you can eat buffet near me" +252%, "Indian bowls" +135%, "panadería Mexican" +1,184%. — [Yelp 2026 Food & Drink Trends](https://www.yelp.com/article/2026-food-and-drink-trends)
- "steak near me" on Yelp +59% in a year, all-time high August 2026. — [Yelp Best New Restaurants of 2026](https://www.yelp.com/article/best-new-restaurants-of-2026)
- Caveat: Yelp publishes growth rates of fast-rising niche terms, never shares of total searches. Large percentages on tiny bases. They show direction (vibe and experience rising), not weight.

**Google Trends, US, last 12 months (own pull, 2026-12-04), index with "brunch near me" = 100**

| Term | Index | Batch |
|---|---|---|
| food near me | ~3,400 | 1 |
| restaurants near me | ~1,370 | 1 |
| best restaurants | ~880 | 1 |
| restaurants open now | ~62 | 1 |
| brunch near me (anchor) | 100 | all |
| outdoor seating | ~43 (ambiguous: includes furniture) | 2 |
| michelin star restaurants | ~40 | 2 |
| vegan restaurants | ~32 | 3 |
| birthday dinner | ~30 (includes "ideas", home cooking) | 3 |
| romantic restaurants | ~20 | 2 |
| business lunch | ~16 | 3 |
| date night restaurants | ~16 | 2 |
| restaurants with a view | ~10 | 3 |

Raw batch averages (0 to 100 within batch): batch 1 = brunch near me 2.4, restaurants near me 32.5, food near me 81.1, restaurants open now 1.5, best restaurants 21.0; batch 2 = brunch near me 47.0, romantic restaurants 9.6, michelin star restaurants 19.0, outdoor seating 20.0, date night restaurants 7.3; batch 3 = brunch near me 48.0, vegan restaurants 15.2, birthday dinner 14.2, business lunch 7.9, restaurants with a view 5.0. Batch 1 ratios carry the most rounding error because the anchor averaged only 2.4 there. Source: Google Trends via [Firecrawl Trends explore link, batch 1](https://trends.firecrawl.dev/explore?q=brunch+near+me%2Crestaurants+near+me%2Cfood+near+me%2Crestaurants+open+now%2Cbest+restaurants&geo=US&date=today+12-m).
- "Romantic restaurants" in batch 2 peaked at 38 (vs its 9.6 average), consistent with the Valentine's spike Google describes. — own Trends pull (same source)

### Inferences
- Location is not a signal people "ask for"; it is the default. Google itself saw searches drop the explicit "near me" because users assume it. A concierge should infer location (or ask "where will you be?") rather than treat it as a preference.
- After location, the strongest typed modifier is a quality word ("best", ~9x brunch; "michelin star", ~0.4x brunch). For a fine-dining app, quality/award is the core signal users already think in.
- Occasion and vibe words (romantic, date night, birthday, view, business lunch) are each small as search terms, but together they are a large tail, and Yelp's fastest-rising searches are vibe terms. They are low-volume in keyword search because search boxes discourage them, not because people do not care (see section 2).
- Cuisine is the most common qualifier in generic search (see NL related queries below); for a starred-restaurant catalogue it is likely less decisive than for casual dining (inference, not measured).

### Gaps
- No source gives the *share* of all restaurant searches containing an occasion, quality or attribute term. Google, Yelp, OpenTable, Bing and Apple Maps do not publish query-share breakdowns. Google Year in Search lists breakout terms, not shares; I did not find a restaurant-specific Year in Search list for 2025 or 2026.
- OpenTable publishes no search-term data that I found; Apple Maps and Bing publish none.
- No current (2024 to 2026) Google-published "near me" figure; the latest official one is from April 2021.

---

## 2. How people phrase requests to AI assistants and concierges

### Takeaway
When people talk to an assistant they stack constraints in one sentence: place, time, party size, vibe and dietary need together. Google's own Ask Maps examples carry four or five constraints each, while typed search carries one or two. The practical questions diners want answered before booking are mundane: hours, menu, address, dietary fit, ambience (casual or upscale), group size, outdoor seating.

### Cited Findings
- Google's Ask Maps (Gemini in Maps) example: "My friends are coming from Midtown East to meet me after work. Any spots with a cozy aesthetic and a table for 4 at 7 tonight?", with Maps already knowing the user likes vegan restaurants. That is five constraints: origin points, vibe ("cozy aesthetic"), party size, time, and a remembered dietary preference. Other examples: "Is there a public tennis court with lights on that I can play at tonight?" — [Google blog, How we're reimagining Maps with Gemini](https://blog.google/products-and-platforms/products/maps/ask-maps-immersive-navigation/)
- Google's help page uses the simplest form, "Italian restaurants", as its Ask Maps example. — [Google Maps Help, Ask questions in Google Maps](https://support.google.com/maps/answer/16842041?hl=en&co=GENIE.Platform%3DAndroid)
- Example place questions users put to Gemini in Maps: "Does it have an outdoor terrace? I can't see one in the photos" and "Do they serve pizza carbonara?"; answers are drawn from the Business Profile, photos and reviews. — [Human Level, Ask Maps feature](https://www.humanlevel.com/en/blog/seo/ask-a-question-google-maps-feature) (agency blog, secondary)
- OpenTable consumer survey (PureSpectrum, 1,500 US consumers, May 2025): 54% research a restaurant before booking, spending about 21 minutes; 27% decided not to book because the right information was too hard to find; when diners contact a restaurant it is for opening hours (46%), menu items (39%) and address (22%). — [OpenTable press release, 15 July 2025](https://www.opentable.com/blog/press/page/ai-concierge/)
- OpenTable describes Concierge questions as: does a spot have vegan options, which dishes suit gluten-free needs, is it casual or upscale, can it handle a large group. — [OpenTable blog, Meet Concierge](https://www.opentable.com/blog/concierge-ai-dining-assistant/)
- OpenTable restaurant-side material names "Do you have outdoor seating?" and "Can you accommodate large groups or dietary needs?" as typical guest questions. — [OpenTable AU, Meet Concierge](https://www.opentable.com.au/restaurant-solutions/resources/meet-concierge-your-new-ai-powered-booking-advantage/)
- DoorDash 2026 Restaurant Industry Trends Report (3,000+ US consumers): 22% have used an AI tool such as ChatGPT or Gemini to help choose a restaurant; QSR describes them using it to find something new, compare nearby options and search by cuisine, occasion or value. — [QSR Magazine on the DoorDash report](https://www.qsrmagazine.com/news/ai-is-reshaping-how-diners-discover-restaurants-doordash-study-finds) (primary report not opened)
- Claim that 33% of US diners under 35 asked ChatGPT, Perplexity or Google AI Overviews for a restaurant recommendation in the last 30 days, attributed to an "OpenTable January 2026 diner survey". — [OpenLens blog](https://openlens.com/blog/en/do-diners-use-chatgpt-find-restaurants) **UNVERIFIED**: I could not find this survey on OpenTable's own site; treat as unconfirmed.
- Claim that SOCi's 2026 Local Discovery Index found 52% of 1,000+ US consumers used an AI tool to find a local business in the last 30 days. — [Instagram post citing SOCi](https://www.instagram.com/p/DgZ0olxD73P/) **UNVERIFIED** (social post, primary not opened).

### Inferences
- Request shape for a concierge, in the order people volunteer it: where/when (time, date, "tonight"), who (party size, occasion: date, birthday, clients, friends), how it should feel (cozy, lively, quiet, romantic, "vibey"), constraints (dietary, budget), then quality/cuisine. Asking those as two or three natural questions mirrors how people already phrase Ask Maps prompts.
- The OpenTable "why people call" data (hours, menu, address) shows that factual certainty is a conversion lever: a concierge must answer "is it open then, what will we eat, how do we get there" without hedging. That matches the project rule that unknown times are never fabricated.
- AI use is a second step, not a replacement: users still verify on Google (43% of AI starters). Recommendations need checkable facts attached.

### Gaps
- I found no published study that counts the average number of constraints per real conversational restaurant request. Academic conversational-recommender datasets for restaurants (for example [arXiv 1806.03277](https://arxiv.org/html/1806.03277v1)) generate utterances from templates, so they do not reflect real user phrasing. The "4 to 5 constraints" observation above comes from Google's own marketing examples, not measured logs.
- No published breakdown of OpenTable Concierge or Ask Maps query categories (time vs vibe vs price vs dietary shares).

---

## 3. Benelux: Google Trends for Dutch and Belgian restaurant terms

### Takeaway
In both the Netherlands and Flanders the big terms are generic outings ("uit eten", "high tea", "brunch") and location ("restaurant in de buurt" plus city names). "Michelin restaurant" is the strongest fine-dining term, clearly ahead of "sterrenrestaurant". Atmosphere and attribute terms that matter to Dutch speakers in conversation ("gezellig", "romantisch", "met terras", "zakenlunch", "met kamers") barely register as typed search terms, often below Google's reporting threshold.

### Cited Findings

**Netherlands, last 12 months, index with `brunch` = 100** (own Google Trends pull, 2026-12-04; anchor-chained across four batches)

| Rank | Term | Index (brunch = 100) | Note |
|---|---|---|---|
| 1 | high tea | ~130 | |
| 2 | uit eten | ~124 | |
| 3 | brunch (anchor) | 100 | |
| 4 | michelin restaurant | ~31 | |
| 5 | restaurant in de buurt | ~29 | |
| 6 | sterrenrestaurant | ~8 | |
| 7 | restaurant aan het water | ~7 | |
| 8 | vegetarisch restaurant | ~7 | |
| 9 | gezellig restaurant | ~2.4 | |
| 10 | restaurant met terras | ~2 | data in only 19 of 53 weeks; seasonal |
| 11 | romantisch restaurant | ~0.5 to 0.7 | data in only 12 of 53 weeks |
| 12 | restaurant met kamers | ~0.05 | data in 1 of 53 weeks |
| — | zakenlunch | not reportable | insufficient volume in NL |

Raw batch averages: A = brunch 42.4, restaurant in de buurt 12.2, sterrenrestaurant 3.4, romantisch restaurant 0.2, restaurant met terras 0.9; B = brunch 42.6, gezellig restaurant 1.0, restaurant aan het water 3.1, zakenlunch 0.0, vegetarisch restaurant 3.0; C = brunch 38.4, restaurant met kamers 0.02, michelin restaurant 11.8, high tea 49.8, uit eten 47.6; D (anchor sterrenrestaurant) = sterrenrestaurant 50.3, romantisch restaurant 4.1, restaurant met terras 12.2, zakenlunch 0, restaurant met kamers 0.02. Batch D re-derives romantisch (~0.65) and terras (~1.95) consistently with batch A. Source: Google Trends via [Firecrawl Trends explore, NL batch A](https://trends.firecrawl.dev/explore?q=brunch%2Crestaurant+in+de+buurt%2Csterrenrestaurant%2Cromantisch+restaurant%2Crestaurant+met+terras&geo=NL&date=today+12-m).

**Netherlands, top related queries for "restaurant" (last 12 months)**: city names dominate (restaurant amsterdam 100, rotterdam 51, utrecht 41, den haag 31), then cuisines (italiaans 27, chinees 26, sushi 22, grieks 19), then michelin restaurant 16, restaurant in de buurt 15, tapas 12, "restaurant near me" (English) 10. Rising: "restaurant week" +160%. — Google Trends related queries via [Firecrawl Trends](https://trends.firecrawl.dev/explore?q=restaurant&geo=NL&date=today+12-m)

**Belgium, last 12 months, index with `brunch` = 100** (own pull; batch averages rounded by Google, so indexes are coarse)

| Rank | Term | Index (brunch = 100) | Note |
|---|---|---|---|
| 1 | brunch (anchor) | 100 | bilingual word, French speakers included, so inflated vs Dutch-only terms |
| 2 | uit eten | ~17 | |
| 3 | restaurant in de buurt | ~16 | |
| 4 | michelin restaurant | ~15 | |
| 5 | sterrenrestaurant | ~6 | |
| 6 | restaurant met terras | ~1.5 | data in 14 of 53 weeks, summer only |
| 7 | gezellig restaurant | ~0.9 | |
| 8 | vegetarisch restaurant | ~0.8 | |
| 9 | restaurant aan het water | ~0.1 | |
| 10 | restaurant près de chez moi | ~0.1 | French "near me" phrasing is rare |
| 11 | restaurant met kamers | ~0.06 | |
| — | romantisch restaurant, zakenlunch | not reportable | insufficient volume |

Raw BE averages: brunch 69 / restaurant in de buurt 11 / sterrenrestaurant 4 / romantisch 0 / terras 1; brunch 68.9 / gezellig 0.6 / aan het water 0.08 / zakenlunch 0 / vegetarisch 0.6; brunch 68.9 / met kamers 0.04 / michelin restaurant 10.6 / près de chez moi 0.08 / uit eten 11.7. — Google Trends via [Firecrawl Trends explore, BE batch](https://trends.firecrawl.dev/explore?q=brunch%2Crestaurant+in+de+buurt%2Csterrenrestaurant%2Cromantisch+restaurant%2Crestaurant+met+terras&geo=BE&date=today+12-m)

- Seasonality seen in the BE data: brunch peaked around Easter (week of 29 March to 4 April 2026 = 100) and Mother's Day (week of 3 to 9 May = 97); "restaurant met terras" only registers May to mid-August. — own Trends pull (same source)
- Dutch survey (TheFork, during the 2020 reopening): 81% of respondents said being able to reserve a terrace table reassured them about going out to eat. — [Misset Horeca](https://www.missethoreca.nl/336056/thefork-71-van-de-nederlanders-is-van-plan-gewoon-weer-uit-eten-te-gaan) (pandemic-era, likely not representative today)

### Inferences
- "Michelin restaurant" beats "sterrenrestaurant" roughly 4:1 in NL and about 2.5:1 in BE. Users name the guide, not the star. Copy and search synonyms should accept both and lead with "Michelin".
- "Gezellig", "romantisch" and "terras" are near-invisible as search terms yet are everyday Dutch criteria. This is the clearest case of a signal that people *care about* but do not *type into Google*. Volume of a search term is a poor proxy for weight in a recommender; it mostly shows what a search box can satisfy.
- "Restaurant met kamers" and "zakenlunch" are too rare to rank on. Treat rooms-on-site and business-meal suitability as attributes the concierge offers or asks about, not as entry points.
- "Uit eten" and "high tea" outranking everything shows Dutch search is framed around the outing, not the venue type; a concierge question like "Wat voor avond wordt het?" (what kind of evening) mirrors that framing better than a cuisine picker (inference).

### Gaps
- Trends cannot separate Flemish from Walloon Belgium at country level in one comparison; a French-language BE batch ("restaurant étoilé", "restaurant romantique", "restaurant avec terrasse") was not run.
- No published Dutch or Belgian query-share data from TheFork, Google NL or Thuisbezorgd was found.
- Region-level (province) splits were not pulled.

---

## 4. What this implies for which signals a recommender should weight most

### Takeaway
Weight what people state when they talk, not what they type into search boxes. Location and time are hard filters, not preferences. Occasion and atmosphere are the largest differentiators people voice in conversational requests and the fastest-rising terms on Yelp. Quality/award is the strongest typed modifier and the app's own core. Dietary needs and group size are hard constraints that cause lost bookings when unanswered.

### Cited Findings
- Typed search: location dominates ("food near me" ~3,400 and "restaurants near me" ~1,370 vs "brunch near me" 100); quality ("best restaurants" ~880, "michelin star restaurants" ~40) is the largest modifier. — own Google Trends pull, US (section 1)
- Conversational requests stack time, party size, vibe and dietary preference in one sentence. — [Google blog, Ask Maps](https://blog.google/products-and-platforms/products/maps/ask-maps-immersive-navigation/)
- Ambience is a top reason for choosing a restaurant among Yelp users; "vibey dinner spots" +1,300%. — [NRN on Yelp 2027 forecast](https://www.nrn.com/menu-trends/yelp-reveals-trends-that-will-rise-to-the-top-in-2027)
- Information gaps lose bookings: 27% of Americans skipped a booking because information was hard to find; the top missing items are hours (46%), menu (39%), address (22%). — [OpenTable, July 2025](https://www.opentable.com/blog/press/page/ai-concierge/)
- Decisions are fast and narrow: 75% decide within 30 minutes, 72% look at three or fewer businesses. — [Digital Applied summary of BrightLocal July 2026](https://www.digitalapplied.com/blog/local-seo-statistics-2026-data-points)

### Inferences (proposed weighting, not measured)
1. **Hard filters first** (never traded off): date and time availability, location or travel radius, party size, dietary must-haves. These come before ranking, in line with the project rule that filtering runs before Step 8A ranking.
2. **Occasion** (date, birthday, celebration, business, friends, family): ask it directly; it is the cheapest question that explains the most about vibe, budget and pace.
3. **Atmosphere / mood** (cozy, lively, romantic, quiet, "gezellig", view, terrace): high weight in conversation, near-zero as a search term. A curated catalogue can win here because generic search cannot satisfy it.
4. **Quality / award** (Michelin stars, Keys, 50 Best, Selection): users already search for it by guide name; it is the app's own identity, so a baseline weight rather than a question.
5. **Cuisine**: frequent in generic Dutch search, but for fine dining likely a tie-breaker; offer it, do not lead with it.
6. **Logistics answers** (hours, menu, address, rooms on site): not ranking signals but must be shown with every recommendation, because missing facts lose the booking.
- Keep the shortlist to about three: users already look at three or fewer options.

### Gaps
- No experimental or log-based evidence on the relative predictive value of occasion vs atmosphere vs cuisine for fine-dining choice was found; the ordering above is reasoned from the sources, not tested.
- Benelux-specific AI-assistant usage figures (how many Dutch or Belgian diners ask ChatGPT or Gemini where to eat) were not found.
