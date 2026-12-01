-- Profile interests tidied: less wine, four new.
--
-- Written 2026-12-01. Product owner, the same day: "bij interest voor een
-- persoon is het wine, natural wine en wine fanatic, dat is wel heel veel
-- wijn", naming the ones to keep and add (Travel, Wine, Farm to table,
-- Creative, Fine dining, Community, Hotels, Events, Organic food, Chefs,
-- Front of house, Private dining), agreeing to Cocktails and Pastry &
-- desserts, then "misschien nog food concepts en coffee lover".
--
--   * New keys: front_of_house, private_dining, community, pastry.
--   * The app (from the next build) offers sixteen: fine_dining, wine,
--     chefs, front_of_house, private_dining, creative, farm_to_table,
--     organic_food, food_concepts, pastry, cocktails, coffee_lover,
--     events, hotels, travel, community.
--   * natural_wine, wine_fanatic and business_travel stay allowed here,
--     only no longer offered: shipped builds still offer and save them,
--     and refusing them would make those builds fail to save About.
--   * The one member with wine_fanatic (read 2026-12-01; no one had
--     natural_wine or business_travel) gets wine instead, so the choice
--     still shows in the new build. Only those keys change on that row.

begin;

alter table public.profiles
  drop constraint profiles_interests_keys,
  add constraint profiles_interests_keys
    check (interests <@ array['wine', 'natural_wine', 'fine_dining', 'events',
                              'chefs', 'travel', 'hotels', 'cocktails',
                              'creative', 'business_travel', 'farm_to_table',
                              'organic_food', 'food_concepts', 'coffee_lover',
                              'wine_fanatic', 'front_of_house',
                              'private_dining', 'community', 'pastry']::text[]);

-- natural_wine and wine_fanatic become wine, once, without duplicating it.
update public.profiles
   set interests = (
     select coalesce(array_agg(distinct k order by k), '{}')
       from unnest(array_replace(array_replace(interests, 'wine_fanatic', 'wine'),
                                 'natural_wine', 'wine')) as k
   )
 where interests && array['wine_fanatic', 'natural_wine']::text[];

commit;
