# Menu prices brief (Netherlands only), extra to the opening-hours task

For every restaurant in your input chunk, also record the menu prices the venue itself publishes.

## Sources
Only the venue's own website, or its own booking page when that is the venue's channel
(Formitable, Tock, Zenchef, TheFork widget embedded on/linked from its own site, etc.).
Never aggregators, reviews, listicles, MICHELIN, Google, or news articles.

## Rules
- Never guess, never convert, never compute. No published price = one row with blank
  menu_name/price_amount and a note saying so (e.g. "site lists menus without prices").
- Several menus = several rows. A wine pairing (or non-alcoholic pairing) is its own row,
  never added into a menu price.
- menu_name as written on the site (keep the language, e.g. "Chef's menu 8 gangen").
- price_amount: the number only as published (e.g. 185 or 185.00). If a range or
  "from" price, keep it in notes and set certainty unclear.
- currency: as published (EUR for euro signs).
- price_basis: what the site states: per person, lunch/dinner, number of courses,
  "excl. drinks", "incl. wine pairing" etc. Blank parts you can't confirm.
- certainty: confirmed (price, menu and basis all stated clearly on a current page) |
  unclear (old/dated page, PDF of unknown date, range, ambiguous basis).
- Skip rows whose input status is permanently_closed (write one row with a note).

## Output
Separate CSV, path given in your task, columns exactly:
restaurant_code,country,menu_name,price_amount,currency,price_basis,source_url,checked_on,certainty,notes
checked_on = 2026-12-02. Write with Python's csv module.
Do this after (or alongside) your opening-hours CSV; do not change the hours output format.
Reply additionally with: restaurants with >=1 confirmed price, with only unclear, with none.
