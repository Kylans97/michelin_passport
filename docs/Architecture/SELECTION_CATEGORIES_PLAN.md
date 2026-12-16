# Mantelier Selection in categories

Status: plan, written 2026-12-16. Nothing built, no migration written.
Decided by the product owner on 2026-12-16: the Selection should hold
more kinds of places (bistros, wine bars and the like), grouped in
categories, so that every good restaurant we choose has a home in the app.

## Why

The Selection today is one flat list of 65 restaurants (42 NL, 12 ES,
5 PT, 4 BE, 1 FR, 1 NO). The app's Selection guide
(`lib/features/guides/selection_restaurant_guide_screen.dart`) shows it
with search and a country filter and nothing else. As it grows past a
hundred places of very different kinds, a tasting menu in Valencia and a
wine bar in Antwerp sit side by side with nothing to tell a reader which
is which.

## What stays as it is

- Membership: `inclusion_reason = 'editorial_selection'` and a current
  row in `editorial_selections` (`removed_on is null`). Every place is
  still chosen individually and verified like any catalogue row.
- It is editorial judgement, not an award: never gold, `michelin_stars`
  NULL when unstarred, and it never affects ranking.
- "Every good restaurant" means every good restaurant **we have chosen**.
  A place nobody on the team knows does not go in. This keeps the
  Selection within the CLAUDE.md line that the app is not a directory.

## The model

### Categories describe the format, not the food

Cuisine already has its own tables (`cuisines`, `cuisine_families`,
`restaurant_cuisines`). A Selection category says what kind of evening it
is: how you sit, how you order, what leads. Keeping the two apart means
"Japanese" and "counter" can both be true without one replacing the
other.

### Proposed categories (names to be decided)

| Slug | Working name | What belongs here |
|---|---|---|
| `gastronomic` | Gastronomic | Chef-led, a set or tasting menu is the main offer, the ambition of a starred kitchen without the star |
| `bistro` | Bistro and neighbourhood | Relaxed, à la carte or a short menu, a place you return to |
| `wine_bar` | Wine bar | Wine leads, the kitchen follows |
| `counter` | Counter | You sit at the counter and the chef cooks in front of you: omakase, kappo, teppanyaki, a chef's bar |
| `small_plates` | Small plates | Sharing plates, tapas, a gastrobar |

Five is enough for the 65 we have. Categories with no places yet (bakery,
coffee, breakfast) are added when the first such place is chosen, not
before, so the guide never shows an empty chapter.

### One category per place

Each Selection restaurant has exactly one main category. Many places fit
two (John Dory has a wine bar downstairs; Petit Péché is a counter and
gastronomic); the main category is where a reader would look first. A
second category can be added later if the guide really needs it; starting
with one keeps the guide calm and the data simple.

### Data

1. New table `selection_categories`: `id uuid`, `slug text unique`,
   `name text`, `intro text` (the short text above a chapter in the guide
   and on the website), `display_order int`, `created_at`. World-readable
   like the other catalogue tables, no client writes, RLS on.
2. New column `editorial_selections.category_id uuid references
   selection_categories(id)`, nullable at first.
3. Backfill the 65 current rows from the reviewed table below, as a data
   file, after the product owner has checked it.
4. A second migration makes `category_id` NOT NULL once every current row
   has one. From then on a Selection addition without a category fails.
5. `restaurants_full` gains `selection_category_slug` and
   `selection_category_name` at the end of its column list (`create or
   replace view` can only append), so cards, search and the guide read it
   without an extra query.

Changing a place's category is an update in place on its current
`editorial_selections` row; membership history (`selected_on`,
`removed_on`) is untouched. Nothing a shipped build reads is removed, so
no three-step change is needed. No new `SECURITY DEFINER` function is
planned; if one turns out to be needed it gets its revoke from `public,
anon` in the same migration.

## In the app

- **Selection guide:** opens with the categories as chapters, each with
  its intro and its cards, in `display_order`. Search and the country
  filter stay and work across all chapters. A country with no place in a
  category simply skips that chapter.
- **Explore:** category becomes one more option inside the existing
  Filters sheet, applied before the Step 8A ranking as every filter is.
  No permanent chips.
- **Cards and detail:** the Selection label reads "Mantelier Selection ·
  Bistro" (category name). Not gold, terracotta at most.
- **Venue managers:** a manager cannot choose or change the category; it
  is our editorial call, like the Selection itself.

## On the website

`/selection` becomes an index of the categories, each with its own page
(`/selection/wine-bars`, …) listing its places by country. The static
build reads the categories from the same view. This also gives each kind
of place a page that search engines can find.

## Workflow

The `mantelier-selection-addition` skill gets one more required field:
the category, chosen with the rest of the complete import (bio, prices,
opening hours, cuisine, Instagram).

## Proposed category per current restaurant

Proposed from the restaurant's own about text, its cuisine and its menu
prices as stored in production on 2026-12-16. **Check** marks a proposal
the text does not settle, or a place with no about text; these need the
product owner's call, not a guess.

| Code | Restaurant | City | Proposed | Note |
|---|---|---|---|---|
| rest_4260 | Album | Antwerp | Bistro | calls itself a gastro bistro |
| rest_4261 | Bar Bordell | Antwerp | Wine bar | wine bar and bottle shop |
| rest_4237 | InVINcible | Antwerp | Counter | **check**: bar seats facing the chefs, could be Bistro |
| rest_4262 | Veranda | Antwerp | Gastronomic | one seasonal menu |
| rest_4249 | La Perla | Benalmádena | Bistro | **check**: traditional, 35 years |
| rest_4248 | La Bulla Gastrobar | Estepona | Small plates | gastrobar |
| rest_4245 | Fismuler | Madrid | **check** | no about text |
| rest_4244 | Gioia | Madrid | Gastronomic | menus up to 250 |
| rest_4246 | Sala de Despiece | Madrid | **check** | no about text |
| rest_4247 | Tramo | Madrid | **check** | about text does not say the format |
| rest_4250 | Cávala | Malaga | **check** | no about text |
| rest_4251 | Dynamit | Malaga | **check** | about text does not say the format |
| rest_4216 | Candeal | Marbella | Gastronomic | tasting menus |
| rest_4252 | Haku | València | Gastronomic | dinner menus 75 to 125 |
| rest_4253 | Karak | València | Gastronomic | tasting menus only |
| rest_4254 | Xanglot | València | Gastronomic | lunch and dinner menus |
| rest_4226 | Chez Hugo | Seillans | Bistro | **check**: village French restaurant |
| rest_4238 | Boon & de Koot | Amsterdam | Bistro | **check** |
| rest_4286 | Bottleshop | Amsterdam | Wine bar | wine bar and neighbourhood restaurant |
| rest_4288 | Cafe Binnenvisser | Amsterdam | Wine bar | natural wine and comfort food |
| rest_4232 | Café de Klepel | Amsterdam | Wine bar | wine café, 300 French bottles |
| rest_4211 | Camarat | Amsterdam | Bistro | **check** |
| rest_4210 | Dame aan de Kade | Amsterdam | Wine bar | wine bar and restaurant |
| rest_4234 | Élan | Amsterdam | Bistro | neighbourhood restaurant |
| rest_4236 | Enoteca Capri | Amsterdam | Wine bar | wine bar with a kitchen |
| rest_4255 | Fyr | Amsterdam | Gastronomic | menus 60 to 80 |
| rest_4222 | Hatsune | Amsterdam | Counter | **check**: kappo and kaiseki, could be Gastronomic |
| rest_4218 | John Dory | Amsterdam | Gastronomic | **check**: also a wine bar downstairs |
| rest_4231 | Kaagman & Kortekaas | Amsterdam | Gastronomic | dinner menus |
| rest_4229 | Kai | Amsterdam | Counter | teppanyaki in front of the guest |
| rest_4287 | KID | Amsterdam | Bistro | **check** |
| rest_4208 | Mont Blanc | Amsterdam | Gastronomic | fine dining menu |
| rest_4219 | Oocker | Amsterdam | Wine bar | 350 wines |
| rest_4228 | Parea | Amsterdam | Small plates | **check**: about text cut short |
| rest_1841 | Petit Péché | Amsterdam | Counter | **check**: most seats at the bar, menus 68 to 92 |
| rest_4289 | R21 | Amsterdam | Gastronomic | menus with pairing |
| rest_4221 | Remouillage | Amsterdam | **check** | no about text |
| rest_4233 | Restobar Massalia | Amsterdam | Bistro | |
| rest_4235 | Roux | Amsterdam | Bistro | |
| rest_4256 | Sushi Misaki | Amsterdam | Counter | eight-seat omakase counter |
| rest_4227 | Sushi Oodo | Amsterdam | Counter | **check**: no about text, cuisine omakase |
| rest_1840 | Tacite | Amsterdam | Gastronomic | lunch and dinner menus |
| rest_4257 | Tewatashi Sushi | Amsterdam | Counter | Edo-mae sushi |
| rest_4291 | Toet | Amsterdam | Bistro | calls itself a bistro |
| rest_4230 | Toscanini | Amsterdam | Bistro | |
| rest_4209 | Troef | Amsterdam | **check** | no about text |
| rest_4223 | Umeno | Amsterdam | Counter | **check**: omakase menu, could be Gastronomic |
| rest_4290 | Vis aan de Schelde | Amsterdam | Gastronomic | menus with pairing |
| rest_4220 | Wils Bakery Café | Amsterdam | Bistro | calls itself a bistro |
| rest_4239 | Wolf Atelier | Amsterdam | Gastronomic | menus up to 145 |
| rest_4263 | Blossem | Breda | Bistro | **check**: compact menu, 27 to 76 |
| rest_4410 | Bistro LOF | Leersum | Bistro | |
| rest_4217 | Onglet | Maastricht | Gastronomic | **check**: one menu of 82.50, also a shop |
| rest_4264 | Pikaar | Riethoven | Bistro | **check**: one menu of 39.50 |
| rest_4258 | Bar Berta | Rotterdam | Small plates | tapas bar |
| rest_4224 | Héroine | Rotterdam | Gastronomic | **check**: restaurant and bar |
| rest_4259 | Louise Petit | Rotterdam | Bistro | bistro classics |
| rest_4409 | Bar Bet | Utrecht | Small plates | wine and small dishes |
| rest_4408 | Jus & Pepper | Utrecht | Bistro | calls itself a bistro |
| rest_4265 | Roze Gastro | Oslo | Bistro | neighbourhood restaurant |
| rest_4243 | Bono Lisboa | Lisbon | Gastronomic | **check**: one menu of 58.50 |
| rest_4242 | Da Noi | Lisbon | Bistro | neighbourhood restaurant |
| rest_4241 | Familjen | Lisbon | Bistro | neighbourhood restaurant |
| rest_4225 | Ofício | Lisbon | Small plates | **check**: shared plates and bottles, could be Wine bar |
| rest_4240 | Skizzo | Lisbon | Bistro | **check**: cooks over fire |

Proposed totals: Bistro 23, Gastronomic 19, Wine bar 8, Counter 8,
Small plates 5; 8 with no proposal at all. 27 rows are marked check.

## Order of work

1. Product owner: names and intros of the categories, and a decision on
   every **check** row.
2. Migration 1 (table, column, view columns) and the backfill data file,
   tested on a local replay, applied only on an explicit "apply".
3. App: guide in chapters, Filters option, card label. Website: category
   pages.
4. Migration 2: `category_id` NOT NULL.
5. Update the `mantelier-selection-addition` skill.

## Decisions for the product owner

- The category names, in English as in the app, and whether five is the
  right start.
- One category per place (recommended) or more.
- The **check** rows above.
- Whether the label on cards shows the category, or only the guide does.
