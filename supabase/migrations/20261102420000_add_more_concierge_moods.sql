-- Eight more concierge moods, and the facts they rest on (2026-12-04)
--
-- Written 2026-12-04 by Claude Code, asked by the product owner ("looking at
-- it we might need more moods ... We need to use any detail we can to feed the
-- algorithm and become the best there is", then "yes, go ahead with all of it").
--
-- 1. concierge_moods gains Business lunch, With friends, A long lunch, Front
--    row, Dinner and a room, A view, Historic setting and Late table.
-- 2. venue_feature_kinds gains the facts a deeper read of each venue's own
--    site gives (sharing_plates, wine_by_glass, dress_code, children_welcome,
--    dogs_welcome, wheelchair_access, garden, view, rooftop, open_kitchen,
--    live_music, has_rooms, own_produce, dinner_minutes) and
--    historic_building, from the official monument registers.
-- 3. venue_features.source may be 'register' (an official government
--    register: the Rijksmonumentenregister, the Flemish inventory, the
--    Walloon and Brussels lists), beside site, editorial, venue, member and
--    guide.
-- 4. restaurant_moods: production's definition, read back with
--    pg_get_viewdef on 2026-12-04 after 20261102410000; it gains the new
--    features in `f`, three counts in `b` (lunch days, weekend lunch, late
--    nights, from opening hours and arrival times) and the eight rules. The
--    eight existing rules are unchanged. As before, an unknown feature never
--    makes a match, and a "late night" is one the venue is open until 23:00
--    or later, never a guessed kitchen time.
--
-- The rules, as the concierge will say them:
--   Business lunch: lunch on three or more days, a private room or a quiet
--     room, and a menu that fits a lunch (a la carte or four courses or fewer).
--   With friends: a table for eight or more, and lively, sharing dishes or a
--     private room.
--   A long lunch: lunch on Saturday or Sunday, and a tasting menu, a garden,
--     a terrace, a view or a stated dinner of two and a half hours or more.
--   Front row: a chef's table, or a counter or open kitchen at a starred or
--     tasting-menu restaurant.
--   Dinner and a room: in a hotel (ours, or a property_name) or rooms of its
--     own.
--   A view: a stated or editor-confirmed view, or a rooftop.
--   Historic setting: a protected monument in the official register.
--   Late table: open until 23:00 or later on two or more evenings.

begin;

insert into public.concierge_moods (slug, label, position) values
  ('business_lunch',   'Business lunch',    9),
  ('with_friends',     'With friends',     10),
  ('long_lunch',       'A long lunch',     11),
  ('front_row',        'Front row',        12),
  ('dinner_and_room',  'Dinner and a room', 13),
  ('a_view',           'A view',           14),
  ('historic_setting', 'Historic setting', 15),
  ('late_table',       'Late table',       16);

insert into public.venue_feature_kinds (feature, value_kind, choices) values
  ('sharing_plates',    'yes_no', null),
  ('wine_by_glass',     'yes_no', null),
  ('dress_code',        'choice', array['casual', 'smart', 'formal']),
  ('children_welcome',  'yes_no', null),
  ('dogs_welcome',      'yes_no', null),
  ('wheelchair_access', 'yes_no', null),
  ('garden',            'yes_no', null),
  ('view',              'choice', array['water', 'city', 'garden', 'countryside']),
  ('rooftop',           'yes_no', null),
  ('open_kitchen',      'yes_no', null),
  ('live_music',        'yes_no', null),
  ('has_rooms',         'yes_no', null),
  ('own_produce',       'yes_no', null),
  ('dinner_minutes',    'number', null),
  ('historic_building', 'yes_no', null);

alter table public.venue_features drop constraint venue_features_source_check;
alter table public.venue_features add constraint venue_features_source_check
  check (source in ('site', 'editorial', 'venue', 'member', 'guide', 'register'));

create or replace view public.restaurant_moods
with (security_invoker = true) as
 WITH f AS (
         SELECT venue_features.venue_id AS restaurant_id,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'room_size'::text) AS room_size,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'candlelit'::text) AS candlelit,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'fireplace'::text) AS fireplace,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'warm_interior'::text) AS warm_interior,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'noise'::text) AS noise,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'private_room'::text) AS private_room,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'sommelier'::text) AS sommelier,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'wine_list_size'::text) AS wine_list_size,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'natural_wine_focus'::text) AS natural_wine_focus,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'cocktail_bar'::text) AS cocktail_bar,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'bar_after_dinner'::text) AS bar_after_dinner,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'music_nights'::text) AS music_nights,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'dj'::text) AS dj,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'a_la_carte'::text) AS a_la_carte,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'short_menu'::text) AS short_menu,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'walk_ins'::text) AS walk_ins,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'celebrations_welcome'::text) AS celebrations_welcome,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'terrace'::text) AS terrace,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'bar_seating'::text) AS bar_seating,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'chefs_table'::text) AS chefs_table,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'max_group'::text) AS max_group,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'sharing_plates'::text) AS sharing_plates,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'garden'::text) AS garden,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'view'::text) AS view,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'rooftop'::text) AS rooftop,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'open_kitchen'::text) AS open_kitchen,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'has_rooms'::text) AS has_rooms,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'dinner_minutes'::text) AS dinner_minutes,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'historic_building'::text) AS historic_building,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'worth_the_journey'::text) AS worth_the_journey
           FROM venue_features
          WHERE venue_features.venue_type = 'restaurant'::text
          GROUP BY venue_features.venue_id
        ), b AS (
         SELECT r.id,
            COALESCE(r.michelin_stars::integer, 0) AS stars,
            r.opened_on,
            r.opened_on_precision,
            (EXISTS ( SELECT 1
                   FROM editorial_selections s
                  WHERE s.restaurant_id = r.id AND s.removed_on IS NULL)) AS in_selection,
            r.property_name IS NOT NULL OR (EXISTS ( SELECT 1
                   FROM hotel_restaurants hr
                  WHERE hr.restaurant_id = r.id)) AS in_hotel,
            ( SELECT min(pb.band) AS min
                   FROM restaurant_price_bands pb
                  WHERE pb.restaurant_id = r.id) AS band,
            (EXISTS ( SELECT 1
                   FROM restaurant_prices p
                  WHERE p.restaurant_id = r.id AND p.kind = 'dinner_menu'::text AND p.courses >= 6)) AS tasting_menu,
            (EXISTS ( SELECT 1
                   FROM restaurant_prices p
                  WHERE p.restaurant_id = r.id AND p.kind = 'pairing'::text)) AS pairing,
            (EXISTS ( SELECT 1
                   FROM worlds_50_best w
                  WHERE w.restaurant_id = r.id AND (w.list_type = ANY (ARRAY['top_50'::text, 'extended_51_100'::text])) AND w.year = (( SELECT max(w2.year) AS max
                           FROM worlds_50_best w2
                          WHERE w2.list_type = 'top_50'::text)))) AS on_50_best,
            ( SELECT count(DISTINCT e.weekday) AS count
                   FROM ( SELECT h.weekday
                           FROM restaurant_opening_hours h
                          WHERE h.restaurant_id = r.id AND h.weekday >= 1 AND h.weekday <= 4 AND (h.closes_at >= '19:00:00'::time without time zone OR h.closes_at < '05:00:00'::time without time zone)
                        UNION
                         SELECT a.weekday
                           FROM restaurant_arrival_times a
                          WHERE a.restaurant_id = r.id AND a.weekday >= 1 AND a.weekday <= 4 AND a.slot = 2 AND a.first_time >= '17:00:00'::time without time zone) e) AS weeknight_evenings,
            ( SELECT count(DISTINCT l.weekday) AS count
                   FROM ( SELECT h.weekday
                           FROM public.restaurant_opening_hours h
                          WHERE h.restaurant_id = r.id AND h.opens_at < '15:00:00'::time without time zone
                        UNION
                         SELECT a.weekday
                           FROM public.restaurant_arrival_times a
                          WHERE a.restaurant_id = r.id AND a.slot = 1) l) AS lunch_days,
            (EXISTS ( SELECT 1
                   FROM public.restaurant_opening_hours h
                  WHERE h.restaurant_id = r.id AND h.weekday >= 6 AND h.opens_at < '15:00:00'::time without time zone
                UNION ALL
                 SELECT 1
                   FROM public.restaurant_arrival_times a
                  WHERE a.restaurant_id = r.id AND a.weekday >= 6 AND a.slot = 1)) AS weekend_lunch,
            ( SELECT count(DISTINCT h.weekday) AS count
                   FROM public.restaurant_opening_hours h
                  WHERE h.restaurant_id = r.id AND h.opens_at >= '15:00:00'::time without time zone AND (h.closes_at >= '23:00:00'::time without time zone OR h.closes_at < '05:00:00'::time without time zone)) AS late_nights,
            (EXISTS ( SELECT 1
                   FROM restaurant_booking_windows bw
                  WHERE bw.restaurant_id = r.id AND bw.kind = 'rolling'::text AND bw.rolling_unit = 'day'::text AND bw.rolling_amount <= 14)) AS books_within_two_weeks
           FROM restaurants r
          WHERE COALESCE(r.status, 'open'::venue_status) = 'open'::venue_status AND (r.starts_on IS NULL OR r.starts_on <= CURRENT_DATE)
        ), rules AS (
         SELECT b.id AS restaurant_id,
            m.mood
           FROM b
             LEFT JOIN f ON f.restaurant_id = b.id
             CROSS JOIN LATERAL ( VALUES ('celebrate'::text,b.tasting_menu AND (b.stars >= 1 OR b.in_selection) AND (f.private_room = 'yes'::text OR f.celebrations_welcome = 'yes'::text OR b.band >= 3)), ('date_night'::text,(f.room_size = 'intimate'::text OR f.noise = 'quiet'::text) AND (f.candlelit = 'yes'::text OR b.in_hotel) AND NOT (COALESCE(f.room_size, ''::text) = 'large'::text AND COALESCE(f.noise, ''::text) = 'lively'::text)), ('cosy_night'::text,f.warm_interior = 'yes'::text AND (f.fireplace = 'yes'::text OR f.candlelit = 'yes'::text) AND COALESCE(f.room_size, ''::text) <> 'large'::text), ('wine_first'::text,f.sommelier = 'yes'::text AND (b.pairing OR f.wine_list_size = 'large'::text OR f.natural_wine_focus = 'yes'::text)), ('something_new'::text,b.opened_on >= (CURRENT_DATE - '1 year'::interval) AND (b.opened_on_precision = ANY (ARRAY['day'::text, 'month'::text]))), ('easy_weeknight'::text,b.weeknight_evenings >= 2 AND (f.a_la_carte = 'yes'::text OR f.short_menu = 'yes'::text) AND (f.walk_ins = 'yes'::text OR b.books_within_two_weeks) AND b.band >= 1 AND b.band <= 3), ('worth_the_journey'::text,b.stars = 3 OR b.on_50_best OR f.worth_the_journey = 'yes'::text), ('cocktails_dance'::text,f.cocktail_bar = 'yes'::text AND (f.bar_after_dinner = 'yes'::text OR f.music_nights IS NOT NULL OR f.dj = 'yes'::text))
, ('business_lunch'::text, b.lunch_days >= 3 AND (f.private_room = 'yes'::text OR f.noise = 'quiet'::text) AND (f.a_la_carte = 'yes'::text OR f.short_menu = 'yes'::text))
, ('with_friends'::text, f.max_group ~ '^[0-9]{1,4}$'::text AND f.max_group::integer >= 8 AND (f.noise = 'lively'::text OR f.sharing_plates = 'yes'::text OR f.private_room = 'yes'::text))
, ('long_lunch'::text, b.weekend_lunch AND (b.tasting_menu OR f.garden = 'yes'::text OR f.terrace = 'yes'::text OR f.view IS NOT NULL OR (f.dinner_minutes ~ '^[0-9]{1,4}$'::text AND f.dinner_minutes::integer >= 150)))
, ('front_row'::text, f.chefs_table = 'yes'::text OR ((f.bar_seating = 'yes'::text OR f.open_kitchen = 'yes'::text) AND (b.tasting_menu OR b.stars >= 1)))
, ('dinner_and_room'::text, b.in_hotel OR f.has_rooms = 'yes'::text)
, ('a_view'::text, f.view IS NOT NULL OR f.rooftop = 'yes'::text)
, ('historic_setting'::text, f.historic_building = 'yes'::text)
, ('late_table'::text, b.late_nights >= 2)) m(mood, fits)
          WHERE COALESCE(m.fits, false)
        )
 SELECT r.restaurant_id,
    r.mood,
    'rule'::text AS source
   FROM rules r
  WHERE NOT (EXISTS ( SELECT 1
           FROM venue_mood_overrides o
          WHERE o.venue_type = 'restaurant'::text AND o.venue_id = r.restaurant_id AND o.mood = r.mood AND o.action = 'remove'::text))
UNION
 SELECT o.venue_id AS restaurant_id,
    o.mood,
    'editorial'::text AS source
   FROM venue_mood_overrides o
     JOIN restaurants r ON r.id = o.venue_id
  WHERE o.venue_type = 'restaurant'::text AND o.action = 'add'::text AND COALESCE(r.status, 'open'::venue_status) = 'open'::venue_status;

revoke all on table public.restaurant_moods from public, anon, authenticated;
grant select on public.restaurant_moods to anon, authenticated;

commit;
