# Research brief: South African wine regions, round 8 (style text and grapes)

You are gathering SOURCED FACTS for a wine regions feature in a mobile app. You do not write any
code or database rows. You return quotes and URLs. Accuracy over coverage: a claim you cannot
source twice is simply reported as "one source only" or "not found". Never guess, never fill in
from memory. If a page cannot be fetched (403, timeout), say so; do not quote it from memory.

## What each region needs

1. **Summary claims** for a plain, factual two or three sentence summary, no hype. Examples of the
   finished text (already live) so you see the register:
   - Durbanville: "A ward of the Cape Town district on rolling hill slopes, cooled by sea breezes and
     night mists, with deep soils. Sauvignon Blanc is its signature wine, with Cabernet Sauvignon and
     Merlot among the reds."
   - Breedekloof: "A district of river valleys with soils over beds of river stone and sand, and high
     rainfall for the Cape. It is a major source of Chenin Blanc, its most planted grape."
   - Cederberg: "A remote stand alone ward in the Cederberg mountains, with vineyards at around 1,000
     metres, among the highest in South Africa, where frost is a constant risk. Known for Shiraz,
     Cabernet Sauvignon and Chenin Blanc."
   Useful claim types: setting (valley, coast, plateau, distance from sea), climate (cooling winds,
   rainfall, heat), soils, what the area is known for (grapes, styles such as Cap Classique,
   fortified "port style" wines, Muscadel), notable history only if factual.
   **Rule: every claim needs two INDEPENDENT sources.** One organisation counts once: all wosa.co.za
   pages = WOSA (one source). Good independent sources: WOSA (wosa.co.za), SAWIS, the local wine
   route or producers' association site, wineanorak.com, winemag.co.za, Wineland (wineland.co.za),
   Decanter, Platter's, southafrica.net (SA Tourism), Wesgro, The Wine Society, Wine Folly,
   jancisrobinson.com (often 403), Tim Atkin, the-buyer.net, Vinography. A single winery's own site
   counts as a weak source; say so when you use one.
   For each claim give: the claim in one line, then each source as URL + a short verbatim quote
   (under 30 words) + how you read it (raw HTML/PDF text, or WebFetch summary). Prefer raw text:
   WebFetch summaries can paraphrase; when the exact wording matters, re-fetch or quote carefully.

2. **Grapes, in order of planted area where a figure exists.** Give hectares or shares with source
   and year. The official SAWIS statistics are per "information region" (Breedekloof, Cape South
   Coast, Cape Town, Klein Karoo, Northern Cape, Olifants River, Paarl, Robertson, Stellenbosch,
   Swartland, Worcester), which do NOT match the Wine of Origin districts except roughly where the
   names are the same. Do not attach an information region's figures to a different district.
   For a district or ward with no planting figure, list grapes two independent sources name as the
   area's main or best known grapes, and say there is no planting figure. Flag conflicts.
   Optionally a one line local note per grape (e.g. "Called Steen here", "the most planted variety",
   "made as port style wine"), each note again with two sources.

3. **Red wine scores** (body, acidity, tannin of the area's typical red, 1 to 5) only if two sources
   state a level; otherwise say none. Usually none.

4. **Label note facts**: the defining Board Notice / Government Notice for the production area
   (Government Gazette number and date, a gov.za PDF URL if you find one). Search
   gov.za "Wine of Origin" "<name>" Board Notice. Say "not located" if not found; do not guess a
   number.

5. **Ward one liners** where asked: for each listed ward of a district, one factual line with two
   sources, or "none found".

6. **Held back / conflicts**: anything you found only once, conflicting figures, superlatives
   ("coolest", "highest") that only one source makes.

## Official facts already settled (do not re-research)
The SAWIS list "Production areas defined in terms of the Wine of Origin Scheme", February 2026
(https://www.sawis.co.za/cert/download/Production_areas_-_Eng_&_Afr_-_Feb26.pdf) gives the hierarchy.
The WOSA page https://www.wosa.co.za/The-Industry/Winegrowing-Areas/Winelands-of-South-Africa/ has
already been read; you may quote it as one source but still need a second, independent one.

## Output
Write your full findings as Markdown to the file path given in your task, one section per region,
then reply with a short summary (which regions have enough two source material for a summary and a
grape list, and which do not). Do not write anywhere else.
