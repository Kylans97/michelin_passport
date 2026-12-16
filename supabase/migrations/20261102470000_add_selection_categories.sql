-- Mantelier Selection categories.
--
-- Written 2026-12-16. Plan: docs/Architecture/SELECTION_CATEGORIES_PLAN.md.
-- Decided by the product owner on 2026-12-16: the Selection holds more
-- kinds of places, grouped in categories that describe the format of the
-- evening (not the cuisine, which has its own tables). A place has one or
-- two categories; position 1 is the main one and only sets the order of
-- the label. "Chef's counter" was named by the product owner the same day.
--
-- Adds:
--   selection_categories             the five categories, world-readable
--   restaurant_selection_categories  one or two per restaurant, ordered
--   restaurants_full                 two columns appended at the end:
--                                    selection_category_slugs/_names,
--                                    filled only while the restaurant is a
--                                    current Selection member
--
-- Nothing is removed and no column a shipped build reads changes, so no
-- three-step change is needed. No function is created. Rows are written
-- by a reviewed data file, never by clients (no write policy, write
-- grants revoked, as for restaurant_cuisines).
--
-- "At least one category per current Selection restaurant" is not a
-- constraint (it spans two tables); it is checked in the Selection
-- addition workflow.

create table public.selection_categories (
  id smallint generated always as identity primary key,
  slug text not null unique check (slug ~ '^[a-z0-9]+(_[a-z0-9]+)*$'),
  name text not null check (length(trim(name)) > 0),
  intro text,
  display_order smallint not null unique,
  created_at timestamptz not null default now()
);

comment on table public.selection_categories is
  'Mantelier Selection categories: the format of the evening, not the cuisine. Editorial, never an award.';

insert into public.selection_categories (slug, name, display_order) values
  ('gastronomic',   'Gastronomic',    1),
  ('chefs_counter', 'Chef''s counter', 2),
  ('bistro',        'Bistro',         3),
  ('wine_bar',      'Wine bar',       4),
  ('small_plates',  'Small plates',   5);

alter table public.selection_categories enable row level security;
create policy selection_categories_public_read on public.selection_categories
  for select to anon, authenticated using (true);
grant select on public.selection_categories to anon, authenticated;
revoke insert, update, delete, truncate on public.selection_categories from anon, authenticated;

create table public.restaurant_selection_categories (
  restaurant_id uuid not null references public.restaurants (id) on delete cascade,
  category_id smallint not null references public.selection_categories (id),
  position smallint not null check (position between 1 and 2),
  created_at timestamptz not null default now(),
  primary key (restaurant_id, category_id),
  unique (restaurant_id, position)
);

comment on table public.restaurant_selection_categories is
  'One or two Selection categories per restaurant; position 1 is the main one. Shown only while the restaurant is a current Selection member.';

create index restaurant_selection_categories_category_idx
  on public.restaurant_selection_categories (category_id);

alter table public.restaurant_selection_categories enable row level security;
create policy restaurant_selection_categories_public_read on public.restaurant_selection_categories
  for select to anon, authenticated using (true);
grant select on public.restaurant_selection_categories to anon, authenticated;
revoke insert, update, delete, truncate on public.restaurant_selection_categories from anon, authenticated;

-- The view below is production's definition as read with
-- pg_get_viewdef on 2026-12-16, with the two columns appended at the end
-- and one lateral join added. create or replace keeps its grants.
create or replace view public.restaurants_full
  with (security_invoker = true)
  as
SELECT r.id,
    r.restaurant_code,
    r.name,
    r.michelin_stars,
    r.inclusion_reason,
    r.cuisine_id,
    r.city_id,
    r.country_code,
    r.address,
    r.location,
    r.google_place_id,
    r.michelin_url,
    r.website_url,
    r.booking_url,
    r.property_name,
    r.status,
    r.status_since,
    r.status_note,
    r.created_at,
    r.updated_at,
    hr.id IS NOT NULL OR r.property_name IS NOT NULL AS is_in_hotel,
    COALESCE(h.name, r.property_name) AS hotel_name,
    h.id AS hotel_id,
    ci.name AS city_name,
    ci.region,
    co.name AS country_name,
    co.flag_emoji,
    w.rank AS worlds_50_best_rank,
    st_y(r.location::geometry) AS latitude,
    st_x(r.location::geometry) AS longitude,
    (EXISTS ( SELECT 1
           FROM worlds_50_best hof
          WHERE hof.restaurant_id = r.id AND hof.list_type = 'hall_of_fame'::text)) AS is_hall_of_fame,
    r.phone,
    r.ends_on IS NOT NULL AND r.ends_on < CURRENT_DATE AS is_expired,
    r.starts_on,
    r.ends_on,
    r.parent_venue_type,
    r.parent_venue_id,
    r.opening_weekdays,
    r.missing_listing_report_id,
    cover.image_url AS cover_photo_url,
    cover.focus_x AS cover_focus_x,
    cover.focus_y AS cover_focus_y,
    cover.zoom AS cover_zoom,
    card.image_url AS card_photo_url,
    card.card_focus_x,
    card.card_focus_y,
    card.card_zoom,
    r.worlds_50_best_url,
    cu.cuisine_names,
    cu.cuisine_slugs,
    cu.cuisine_family_slugs,
    cu.cuisine_search,
    sc.selection_category_slugs,
    sc.selection_category_names
   FROM restaurants r
     JOIN cities ci ON ci.id = r.city_id
     JOIN countries co ON co.country_code = r.country_code
     LEFT JOIN hotel_restaurants hr ON hr.restaurant_id = r.id
     LEFT JOIN hotels h ON h.id = hr.hotel_id
     LEFT JOIN worlds_50_best w ON w.restaurant_id = r.id AND w.year = (( SELECT max(worlds_50_best.year) AS max
           FROM worlds_50_best
          WHERE worlds_50_best.rank IS NOT NULL))
     LEFT JOIN LATERAL ( SELECT rp.image_url,
            rp.focus_x,
            rp.focus_y,
            rp.zoom
           FROM restaurant_photos rp
          WHERE rp.restaurant_id = r.id
          ORDER BY rp.display_order
         LIMIT 1) cover ON true
     LEFT JOIN LATERAL ( SELECT rp.image_url,
            rp.card_focus_x,
            rp.card_focus_y,
            rp.card_zoom
           FROM restaurant_photos rp
          WHERE rp.restaurant_id = r.id
          ORDER BY rp.is_card DESC, rp.display_order
         LIMIT 1) card ON true
     LEFT JOIN LATERAL ( SELECT string_agg(c.name, ', '::text ORDER BY e."position") AS cuisine_names,
            array_agg(c.slug ORDER BY e."position") AS cuisine_slugs,
            array_agg(DISTINCT f.slug) FILTER (WHERE f.slug IS NOT NULL) AS cuisine_family_slugs,
            string_agg(((c.name || COALESCE(' '::text || c.search_terms, ''::text)) || COALESCE(' '::text || f.name, ''::text)) || COALESCE(' '::text || f.search_terms, ''::text), ' '::text ORDER BY e."position") AS cuisine_search
           FROM restaurant_cuisines_effective e
             JOIN cuisines c ON c.id = e.cuisine_id
             LEFT JOIN cuisine_families f ON f.id = c.family_id
          WHERE e.restaurant_id = r.id) cu ON true
     LEFT JOIN LATERAL ( SELECT array_agg(c.slug ORDER BY rsc."position") AS selection_category_slugs,
            array_agg(c.name ORDER BY rsc."position") AS selection_category_names
           FROM restaurant_selection_categories rsc
             JOIN selection_categories c ON c.id = rsc.category_id
          WHERE rsc.restaurant_id = r.id
            AND (EXISTS ( SELECT 1
                   FROM editorial_selections es
                  WHERE es.restaurant_id = r.id AND es.removed_on IS NULL))) sc ON true;
