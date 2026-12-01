# Brief: short HOTEL bios (starting values) from each hotel's own website

You write short "About" bios for exceptional HOTELS in France for a gastronomy
app. A bio is only a starting value: the hotel can replace it later. So it must be accurate and traceable to the
hotel's OWN website. Read 'restaurant' below as 'hotel' throughout.

HOTEL SPECIFICS: describe the hotel itself: the building and its history, setting, character, rooms/suites in
general terms (a room count is fine if stated), spa or garden, and its restaurants and bars by name where the site
names them (the input column linked_restaurants lists restaurants in our catalogue linked to it). Never mention
MICHELIN Keys, keys, stars, 'five-star', 'star hotel', rankings, 'World's 50 Best', Leading Hotels/Relais &
Châteaux-type memberships, or any award. No room rates, packages, offers or seasonal events.

## Input
Your batch file (CSV): hotel_code,country_code,name,city,address,website_url,linked_restaurants

## Method, per restaurant
1. Read the restaurant's own site with curl (e.g. `curl -sL -m 25 -A "Mozilla/5.0" URL`, strip tags with
   python/sed), or the WebFetch-style tool you have. Read the home page plus at most a few about / chef /
   restaurant / philosophy pages ON THE SAME SITE (prefer the English version if one exists; Dutch, French,
   German pages are fine to translate). For a restaurant inside a hotel whose URL is the hotel's site, use the
   hotel's page about the restaurant. NO third-party sources (no MICHELIN, Tripadvisor, press, Google, Wikipedia).
   Do not web-search for a different website: if the catalogue URL is dead, wrong or not clearly this
   restaurant, leave it blank and say why (that is a catalogue finding, not something to fix).
2. Confirm the site is this restaurant (name and city/address match). If not, blank with reason.
3. Write the bio in English, in your own words from facts stated on the site:
   - 2 to 3 sentences (4 at most if the site is rich), roughly 40 to 90 words, under 900 characters.
   - Factual and calm, editorial register (private members' club / luxury magazine), no hype, no marketing
     superlatives you can't trace, no second person ("you"), no exclamation marks.
   - Name chefs/owners only where the site names them, spelled exactly as on the site (keep accents: é, è, ë, ô...).
   - NEVER mention awards or guides: no "MICHELIN", "star", "starred", "Bib", "Gault", "Millau", "50 Best",
     "points", "toque", "award-winning". Say e.g. "fine dining restaurants" instead of "starred restaurants".
   - NO dash used as a sentence break: no en dash, em dash, or a hyphen with spaces around it. Ordinary
     hyphenated words (walk-in, 17th-century, farm-to-table) are fine.
   - Never say "kitchens" to mean restaurants/venues (the kitchen of one restaurant, i.e. "the kitchen cooks...", is fine).
   - No prices, opening hours, closing days, holiday dates, menus with prices, or anything time sensitive
     ("new this autumn", "since 20 years", "now", "currently", "this season's menu", upcoming events, "recently").
     Founding years ("opened in 2015", "since 1987") are fine.
   - Don't invent anything. Every name, number, place and claim must appear on a page you read.
4. Leave the bio BLANK with a clear reason in notes when: the site is down / parked / maintenance; the site is
   JavaScript only with no readable text; the site gives too little to say anything beyond name and address;
   the site says it is closed, closing, moving or changing hands (quote it); the site isn't clearly this restaurant.
   Record any such catalogue finding (closure, move, new address, chef change, different city) in notes, quoted.

## Output (write exactly these two files; use Python's csv module so quoting is correct, UTF-8)
1. `out_batchN.csv` columns: hotel_code,country_code,name,bio,source_url,read_on,notes
   - source_url: every page you read, space separated (the main one first). Must start with http.
   - read_on: 2026-11-30
   - notes: short; why blank, or things left out (e.g. "site lists awards, left out"), or findings. Empty if nothing.
2. `out_batchN_evidence.csv` columns: hotel_code,name,facts
   - facts: per claim in the bio: `fact | page url | original wording (short quote, original language)`,
     claims separated by ` || `. Every claim in the bio must be backed here.
One row per input restaurant in BOTH files, same order, none skipped.

## Example (Dutch set, already live)
bio: "Sushi Misaki is an eight-seat omakase counter on the Van Woustraat in De Pijp, devoted entirely to tuna.
The meal works through the fish cut by cut, from lean akami to fatty toro, each served at its own temperature
and in its own way: seared, dipped shabu-shabu style or shaped into nigiri and passed across the counter. The
chefs behind the counter are glad to explain each cut, how it is prepared and where it comes from."
facts: "Eight-seat omakase in De Pijp, all tuna | https://sushi-misaki.com/ | Sushi Misaki is an eight-seat omakase
counter in De Pijp, built entirely around tuna || Cuts akami to toro, each prepared differently | https://sushi-misaki.com/ | from lean akami to rich toro, ..."

## Before you finish
Run a check over your bios: no characters U+2013/2014/2015/2212, no " - ", no award words
(regex, case-insensitive: michelin|bib gourmand|gault|millau|50 best|\bstarr?ed\b|\bstars?\b|\bkeys?\b|five-star), none over 900 chars.
Fix any hit. Then report: counts written/blank, and for each blank its reason, plus any catalogue findings.
Do not write anywhere except your two output files in the scratchpad folder. Do not touch any database.

## Extra rules for this run
- Read with curl first. If curl is blocked, the WebFetch tool is allowed, but then say in notes exactly
  which claims rest on WebFetch. If both are blocked, leave the hotel blank; do not use a browser.
- French pages are fine to translate; keep accents in names (é, è, ô, ç).
- Keep bios to at most 4 sentences and roughly 60 to 100 words.
