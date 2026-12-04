# Occasion, vibe and "good for" taxonomies on restaurant platforms and guides, and what diners search for

Research date: 2026-12-04. Tooling: Firecrawl web search and scrape, plus the Firecrawl Trends provider (Google Trends data). No Google reviews or Instagram were scraped. Items marked **[not directly verified]** come from a search snippet or a secondary source, not the platform's own full page.

## 1. What occasion or vibe tags do the platforms and guides publish?

### Takeaway
Every platform mixes moods, occasions, company, practical features and quality labels in one flat list. OpenTable's Diners' Choice, The Infatuation's "Perfect For" and Google's attributes are the clearest published sets. MICHELIN and World's 50 Best publish no mood tags at all: they describe quality, not occasion.

### Cited Findings

**OpenTable: Diners' Choice topics** (as listed on a live Diners' Choice page, Dec 2026; the URL parameter is shown in brackets because it reveals the internal name):
- Good for groups (`Groups`), Good for special occasions (`SpecialOccasions`), Great for brunch (`Brunch`), Great for fine wines (`NotableWineList`), Great for outdoor dining (`OutdoorDining`), Great for scenic views (`ScenicView`), Healthy (`Healthy`), Hot spot (`HotSpot`), Innovative (`Foodies`), Kid-friendly (`ChildFriendly`), Lively (`VibrantBarScene`), Neighborhood gem (`NeighborhoodGem`), Romantic (`Romance`). [OpenTable Diners' Choice, Tacoma](https://www.opentable.com/s/dinerschoice?metroid=2&regionids=233&topic=Foodies)
- Separate "best of" awards on the same page: Best Overall, Best Food, Best Service, Best Ambiance, Best Value. [OpenTable Diners' Choice, Tacoma](https://www.opentable.com/s/dinerschoice?metroid=2&regionids=233&topic=Foodies)
- Restaurant pages carry the same tags as "About this restaurant" bullets, e.g. "Good for special occasions". [OpenTable, Mister A's](https://www.opentable.com/r/mister-as-san-diego)
- OpenTable also lets diners tag a special occasion at booking. Its trend reports name the tagged occasions as birthdays, anniversaries, date meals and business meals. [OpenTable 2027 Dining Trends, methodology note 3](https://www.opentable.com/c/top-restaurants/dining-trends/)
- OpenTable publishes SEO list pages by occasion, e.g. "Best Date Night Restaurants" and "Best Romantic Restaurants" per city. [OpenTable date night, Portland](https://www.opentable.com/features/best-date-night-restaurants-portland-maine-me); [OpenTable romantic, Spanish Fork](https://www.opentable.com/features/best-romantic-restaurants-utah-spanish-fork)

**The Infatuation: "Perfect For"** (tags seen as links on its NYC guides, each with its own `/perfect-for/` page):
- Date Nights, First Dates, Special Occasions, Birthdays, Dinner With The Parents, Impressing Out Of Towners, Corporate Cards, Night On The Town, Feeling Hot, See & Be Seen, People Watching, Classic Establishment, Unique Dining Experiences, Fine Dining, Casual Dinners, Dining Solo, Big Groups, Kids, Private Dining, Eating At The Bar, Drinking Great Wine, Drinking Great Cocktails, Drinks & A Light Bite, Drinks, Happy Hours, Late Nights, Brunch, Walk-Ins, Sitting Outside, Watching Sports. [Infatuation NYC date night guide](https://www.theinfatuation.com/new-york/guides/best-date-night-restaurants-nyc); [Infatuation NYC most fun dinner spots](https://www.theinfatuation.com/new-york/guides/the-most-fun-dinner-spots-in-nyc)
- This is the list observed on two guides, not a complete published index. **[full list not verified]**

**Google Business Profile / Maps attributes:**
- Attribute groups: Accessibility; Amenities (e.g. outdoor seating, bar onsite, live music); Atmosphere (Casual, Cozy, Romantic, Upscale); Crowd (family-friendly, LGBTQ+ friendly, groups); Dining options (breakfast, lunch, dinner, dessert); Offerings; Service options; Payments; Planning (reservations required, accepts reservations, walk-ins welcome); Parking; Pets; From the business. [Flento, GBP attributes 2026 list](https://www.flento.io/blog/google-business-profile-attributes) (a secondary source, not Google's own help page)
- Google splits attributes into factual ones the owner sets and subjective ones it infers "from customer reviews, photos, and other signals: 'lively,' 'cozy,' 'good for kids'". The owner cannot set the subjective ones. [Flento](https://www.flento.io/blog/google-business-profile-attributes)
- A data-vendor sample record shows Atmosphere values Cozy, Romantic, Trendy, Upscale and Children values "Good for kids" and "High chairs". [Outscraper Places API sample](https://outscraper.com/google-places-api/) **[secondary]**
- **Gap:** "Popular for" (Lunch, Dinner, Solo dining) and "Highlights" groups on Maps listings could not be confirmed from a Google page in this pass.

**Yelp:**
- Its "Ambience" attribute has the values romantic, intimate, classy, hipster, divey, touristy, trendy, upscale and casual. Its "GoodForMeal" attribute lists meals (dessert, late night, lunch, dinner, brunch, breakfast). Seen in Yelp Open Dataset records. [Hugging Face copy of Yelp data](https://huggingface.co/datasets/wzehui/Yelp-Multimodal-Recommendation); [GitHub copy of the academic dataset](https://github.com/javrasya/yelp-data/blob/master/processor/src/main/resources/data/yelp_academic_dataset_business.json); [Yelp developer docs snippet: "Ambience: Atmosphere descriptors (e.g., 'classy', 'upscale')"](https://docs.developer.yelp.com/docs/current-capabilities-limitations) **[values from dataset copies, not Yelp's live UI]**
- Users can tick several Ambience and Good For values for one business. [Medium analysis of Yelp ambience](https://medium.com/fun-with-data-and-stats/predicting-the-ambiance-of-restaurants-using-only-the-wording-of-yelp-reviews-954413b6d490) **[secondary]**
- Live business pages show attributes such as "Good for groups" and "Happy hour specials". [Yelp, Sidebar Columbus](https://m.yelp.com/biz/sidebar-columbus-columbus)
- Yelp publishes an annual "Top 100 Date Night Restaurants" list built from review volume and keywords. [BHG on Yelp's 2025 list](https://www.bhg.com/yelp-date-spot-guide-2025-8783159); [Delish](https://www.delish.com/restaurants/a63655635/most-romantic-restaurants-usa/)

**TheFork:**
- Restaurant pages carry FAQ-style attributes: "Is Monte romantic? Yes, Monte has been identified as having a special..." and "Does Monte have a terrace? Yes...". [TheFork, Monte](https://www.thefork.com/restaurant/monte-r673677) **[snippet only; the full filter list in the app was not retrieved]**

**Eater:**
- Organises by recency and canon, not mood: the monthly "Heatmap" of openings under six months old and the "Essential 38". [Eater NY guide](https://ny.eater.com/23832815/nyc-dining-guide); [Eater DC heatmap](https://dc.eater.com/maps/best-new-restaurants-heatmap-dc)
- Also runs practical-feature maps, e.g. "The Best Dog-Friendly Patios in D.C." [Eater DC](https://dc.eater.com/maps/best-new-restaurants-heatmap-dc)

**MICHELIN Guide (its own definitions):**
- Five criteria for Stars: quality of ingredients, harmony of flavours, mastery of techniques, the chef's personality expressed through the cuisine, and consistency across the menu and over time. [MICHELIN Guide 101](https://guide.michelin.com/us/en/article/features/the-michelin-guide-101)
- One Star "worth a stop", Two "worth a detour", Three "worth a special journey". [MICHELIN Guide 101](https://guide.michelin.com/us/en/article/features/the-michelin-guide-101)
- Key criteria: a destination unto itself; architecture and interior design; quality and regularity of service, comfort and maintenance; singularity; consistency between experience and price. One Key "a very special stay", Two "an exceptional stay", Three "an extraordinary stay". [MICHELIN Guide 101](https://guide.michelin.com/us/en/article/features/the-michelin-guide-101)
- The Stars measure the plate only. Decor, view and mood are not among the five criteria. [MICHELIN Guide 101](https://guide.michelin.com/us/en/article/features/the-michelin-guide-101)

**World's 50 Best:**
- "We simply ask voters to select their best restaurant experiences and we collate their votes." There are no published criteria and no mood tags. [50 Best Latin America FAQ](https://www.theworlds50best.com/latinamerica/en/voting/frequently-asked-questions)

**SevenRooms (restaurant CRM):**
- Treats occasions as guest data ("Special Dates: birthdays and anniversaries") and "special occasion history" kept on the guest profile, used for marketing and upsells such as roses or a prepaid prix fixe. [SevenRooms marketing automation guide](https://go.sevenrooms.com/rs/519-YNM-008/images/7R_MarketingAutoGuide_R2.pdf); [SevenRooms VIP playbook](https://go.sevenrooms.com/rs/519-YNM-008/images/7R_Guide_VIP_Playook_R4.pdf?version=0); [SevenRooms confirmation emails](https://sevenrooms.com/blog/restaurant-reservation-confirmation-email-tips/) **[snippets only]**

### Inferences
- The sets agree on a small core that recurs across OpenTable, Infatuation, Google and Yelp: romantic or date, special occasion or celebration, lively or buzzy, upscale or classy, cosy or intimate, groups, and kids.
- Infatuation is the closest model to a concierge register: it names the situation ("Dinner With The Parents", "Impressing Out Of Towners", "Corporate Cards") instead of an adjective.
- Guide facts (Stars, Keys, 50 Best) are never used as moods by their own publishers. MICHELIN explicitly separates cooking quality (Stars) from the stay or setting (Keys).

### Gaps
- No full, current published tag index was found for Resy, TheFork, Time Out or TableCheck. Resy's in-app collections were not retrievable through the tools used.
- Google's own help-centre list of restaurant attributes, and the "Popular for" group, were not fetched from a Google page.
- Time Out's category structure was not verified in this pass.

## 2. Which tags are moods or occasions, company, practical filters, or guide facts?

### Takeaway
Sorted by what they actually describe, the published tags fall into five kinds: occasion, company, mood or atmosphere, practical feature, and guide fact or quality signal. Every platform puts them in one list. That is the mixing a concierge should avoid.

### Cited Findings
Classification of the tags listed under question 1 (the tags are sourced there; the sorting is analysis):

| Kind | Examples from the platforms |
|---|---|
| **Occasion** (why you go) | Special occasions, Birthdays, Date night, First dates, Anniversaries and business meals (OpenTable booking tags), Brunch, Night on the town, Impressing out-of-towners, Corporate cards |
| **Company** (who you go with) | Good for groups / Big groups, Kids / Kid-friendly, Dining solo, Dinner with the parents, Crowd attributes (Google) |
| **Mood / atmosphere** (how it feels) | Romantic, Lively, Hot spot, Cozy, Casual, Upscale, Classy, Intimate, Trendy, Hipster, Divey, Feeling hot, See & be seen, People watching, Classic establishment, Neighborhood gem |
| **Practical filter** (a checkable fact) | Outdoor dining / Sitting outside / terrace, Scenic views, Late nights, Walk-ins, Eating at the bar, Private dining, Happy hours, Watching sports, Reservations, Parking, Dogs allowed |
| **Guide fact / quality signal** | MICHELIN Stars and Keys, World's 50 Best rank, OpenTable Best Food / Service / Value, Innovative (`Foodies`), Great for fine wines (`NotableWineList`), Healthy, Fine dining, Eater Essential 38, Heatmap |

- Google itself draws a line between factual attributes the business sets and subjective ones it infers from reviews and photos. [Flento](https://www.flento.io/blog/google-business-profile-attributes)
- OpenTable's internal parameter names show the same mixing: `Romance` and `VibrantBarScene` (mood) sit beside `OutdoorDining` and `ScenicView` (practical) and `NotableWineList` (quality). [OpenTable Diners' Choice](https://www.opentable.com/s/dinerschoice?metroid=2&regionids=233&topic=Foodies)

### Inferences
- "Romantic" sits between occasion and mood. The platforms use it for both a date (occasion) and a candlelit room (atmosphere). A concierge should pick one meaning.
- "View" and "terrace" are practical facts that people often reach for as a mood. They can be verified, so they belong in filters or venue facts, not moods.
- Wine is treated as a quality signal by OpenTable ("Great for fine wines") and as an activity by Infatuation ("Drinking Great Wine"). In a luxury register it reads better as a mood or intent ("for the wine") than as a filter.
- Practical filters can be verified and are binary. Moods are subjective and editorial, and Google infers its mood attributes from reviews. A luxury concierge that does not use review mining would have to assign moods editorially.

### Gaps
- No platform publishes its own reasoning for how it groups these tags. The five-way split above is an analysis, not a published taxonomy.

## 3. What do people actually search for?

### Takeaway
Occasion-led dining is growing and measurable. Dates grew fastest on OpenTable in 2026, birthdays are the most common celebration, and anniversaries bring the highest spend. In Google search, "birthday dinner" and "romantic restaurants" lead "restaurants with a view" and "business lunch" in the US. In the Netherlands, the guide term "sterrenrestaurant" far outweighs every mood term tested.

### Cited Findings

**OpenTable booking data and surveys:**
- Date dining was up 34% year on year in the US (Jan to Aug 2026 vs 2025), "outpacing occasions like birthdays and anniversaries". [OpenTable 2027 Dining Trends](https://www.opentable.com/c/top-restaurants/dining-trends/)
- 69% of Americans expect to dine out for "smaller or everyday moments" as often or more in 2027. Top "micro-occasions": reuniting with friends or family 27%, treating myself 21%, good news 20%, payday 19%, personal achievement 18%. (Ripple Research survey, 2,001 US respondents, Sept 2026.) [OpenTable 2027 Dining Trends](https://www.opentable.com/c/top-restaurants/dining-trends/)
- In 2026: solo dining +24%, group dining (6+) +14%, travellers +17%, experiential dining +51%, Experience offerings +42%. 50% of Americans want more tasting menus. 40% say pop-ups, chef collaborations or limited-time events make them more likely to dine out. [OpenTable 2027 Dining Trends](https://www.opentable.com/c/top-restaurants/dining-trends/)
- UK, 2025: birthdays were the most popular celebration. Anniversary dinners had the highest average spend of any tagged occasion. Valentine's Day had the biggest year-on-year rise (+27%), then Mother's Day (+10%). [OpenTable UK 2026 Diner Trends](https://www.opentable.co.uk/restaurant-solutions/2026-diner-trends/)

**Google Trends (relative interest 0 to 100, five years to Dec 2026, via the Firecrawl Trends provider):**
- US, five-year averages: "birthday dinner" 26, "romantic restaurants" 23, "date night restaurants" 14, "restaurants with a view" 13, "business lunch" 8. [Trends query, US](https://trends.firecrawl.dev/explore?q=romantic+restaurants%2Cdate+night+restaurants%2Cbirthday+dinner%2Crestaurants+with+a+view%2Cbusiness+lunch&geo=US&date=today+5-y)
- US seasonality: "romantic restaurants" peaks every February (Valentine's week is the series maximum in 2022, 2025 and 2026; Feb average 43 vs about 20 the rest of the year). "Birthday dinner" is flat all year (23 to 29). "Restaurants with a view" rises slightly in summer (Jun–Jul 16 vs Nov 10). "Business lunch" is low and flat. Same source.
- Netherlands, five-year averages: "sterrenrestaurant" 41, "gezellig restaurant" 8, "romantisch restaurant" 3, "restaurant met uitzicht" 1, "zakenlunch" 0 (too little volume). [Trends query, NL](https://trends.firecrawl.dev/explore?q=romantisch+restaurant%2Crestaurant+met+uitzicht%2Cgezellig+restaurant%2Czakenlunch%2Csterrenrestaurant&geo=NL&date=today+5-y)
- NL seasonality: "romantisch restaurant" peaks around Valentine's (early February). "Gezellig restaurant" is highest in February and October to November. Same source.
- Trends values are relative, not absolute counts. A low value means less volume than the leading term in the same query, not zero demand.

**Platform evidence of occasion search:**
- OpenTable, Yelp and The Infatuation all publish date-night and romantic landing pages per city, which suggests these queries carry search volume. [OpenTable date night](https://www.opentable.com/features/best-date-night-restaurants-portland-maine-me); [Yelp romantic restaurants](https://www.yelp.com/search?find_desc=Romantic+Restaurants&find_loc=DuPage+County%2C+IL); [Infatuation date night](https://www.theinfatuation.com/new-york/perfect-for/date-night)

### Inferences
- For Benelux, the guide fact (a starred restaurant) is what people actually type. Mood words are much rarer as queries. That supports keeping Stars as a filter and fact, and using moods to help people choose within that set, not as the entry point.
- "Gezellig" is the strongest Dutch mood term tested. It is the local word closest to "cosy".
- Valentine's spikes show "romantic" is partly a calendar occasion, not only a standing mood.
- Business dining is a booking tag at OpenTable but barely a search term. It may matter for booking intent while hardly being searched.

### Gaps
- No public absolute search volumes were found (Trends is relative only). The planned comparisons of UK and Belgium, and "cosy restaurant" in English, were not completed because the Trends provider rate-limited.
- Partial phrases (e.g. "gezellig restaurant" may catch "gezellig restaurant Utrecht") inflate or deflate terms unevenly. This was not corrected for.
- No Benelux-specific platform year-in-review on occasions was found (TheFork Benelux, for example).

## 4. AI and concierge-style dining products, and how they let people express mood

### Takeaway
By 2026 the big platforms all accept free-text mood and occasion requests ("perfect date night", "cozy aesthetic, table for 4 at 7") and resolve them against reviews, menus and availability. None of them shows a curated mood vocabulary. Mood is typed, not picked.

### Cited Findings
- **OpenTable Concierge** (July 2026 update, now on the homepage): "Diners can describe exactly what they are looking for using natural language, from a spot locals love to the perfect date night nearby". It covers more than 65,000 restaurants and is "powered by verified reviews, menus and real-time availability". 51% of surveyed Americans plan to use AI tools to discover and book restaurants while travelling (65% of Gen Z). [OpenTable press, July 14 2026](https://www.opentable.com/blog/press/page/hotel-restaurants-2026/)
- On restaurant pages, Concierge answers occasion questions such as "Is this a good pick for date night?" with a yes and a reason ("intimate", "elegant, intimate brasserie"). [OpenTable, Bako by Amai](https://www.opentable.com/r/bako-by-amai-dublin-2); [OpenTable, Hibou Blanc](https://www.opentable.com/r/hibou-blanc-newcastle) **[snippets]**
- **Google Maps "Ask Maps"** (Gemini, launched 12 March 2026 in the US and India): its example is "Any spots with a cozy aesthetic and a table for 4 at 7 tonight?". It personalises from saved and searched places (e.g. it knows you like vegan restaurants), books reservations, and draws on more than 300 million places and reviews from over 500 million contributors. [Google blog, Ask Maps](https://blog.google/products-and-platforms/products/maps/ask-maps-immersive-navigation/). Google has since announced Ask Maps is coming to Europe. [Google blog link](https://blog.google/products-and-platforms/products/maps/ask-maps-is-coming-to-europe/) **[title only, not read]**
- **Google Search AI Mode** added agentic restaurant booking from natural-language requests. [The Verge](https://www.theverge.com/news/763367/google-search-ai-mode-agentic-restaurant-bookings) **[snippet only]**
- **Resy**: US Resy restaurants are discoverable and bookable inside Claude, framed around occasions: "Whether it's a low-key dinner in the neighborhood or an all-out special occasion". [Resy newsroom](https://blog.resy.com/newsroom/resy-restaurants-claude-anthropic/) **[snippet only]**
- Food & Wine describes AI reservation tools turning a "vibe into useful options" and finding restaurants that fit "both the occasion" and other needs. [Food & Wine](https://www.foodandwine.com/artificial-intelligence-restaurant-reservations-12074489) **[snippet only; page could not be scraped]**

### Inferences
- Since the mass-market platforms now handle free-text mood, a luxury concierge stands out less by understanding "cozy" and more by offering a short, editorial, confident set of moods with reasons. The Infatuation's situational naming is the nearest precedent.
- The AI products combine mood (cozy) with practical constraints (table for 4, 7 pm, vegan) in one sentence, then resolve the constraints as hard filters. That is the separation the concierge brief asks for: mood picks the shortlist, practical filters prune it.

### Gaps
- No public detail on how OpenTable Concierge or Ask Maps represents moods internally (tags, embeddings or review mining).
- Resy's own AI features beyond the Claude integration were not verified.
- No figures were found on how often users phrase AI dining queries by mood versus by cuisine or location.
