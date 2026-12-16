import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/cuisine_family.dart';
import '../../models/published_venue_photo.dart';
import '../../models/restaurant.dart';
import '../../models/venue_country.dart';
import 'country_lookup.dart';
import 'fetch_all_rows.dart';
import 'fetch_leaders.dart';
import 'search_query.dart';

// Explicit column list matching public.restaurants_full as it exists on the
// CURRENT remote schema — see
// supabase/migrations/20260805141519_production_schema_v1.sql. Keep this in
// sync with Restaurant.fromJson. Public because visited_repository.dart and
// wishlist_repository.dart also resolve restaurants_full rows by id.
//
// Deliberately does NOT include latitude/longitude. Those columns only
// exist once supabase/migrations/20260807140000_add_venue_coordinates.sql
// is applied — until then, requesting them here throws PostgREST error
// 42703 ("column ... does not exist") and takes down every caller of this
// constant (Explore, Passport, Rankings, Detail, Wishlist, Visits/Stays —
// i.e. the entire catalogue). Coordinates for the Map feature are loaded
// separately and only there — see MapRepository.
//
// is_hall_of_fame has the identical deployment-ordering hazard: it only
// exists once
// supabase/migrations/20260811220000_gault_millau_provenance_and_hall_of_fame_fix.sql
// is applied to whatever schema this code runs against. Confirmed deployed
// to production (queried directly). Unlike lat/lon, it was included here
// directly rather than split into a second constant, because (unlike the
// Map feature's coordinate-only query) every caller of
// restaurantFullColumns needs Restaurant.isHallOfFame to work correctly
// (RestaurantAwardsCard, Explore's Hall of Fame filter), so there is no
// meaningful subset of callers this column could be safely deferred for.
//
// phone (Restaurant Enrichment Step 1D) has the same deployment-ordering
// hazard, deliberately accepted for the same reason — VenueUtilityActions'
// Call action needs it wherever Restaurant Detail is shown, so there is no
// subset of callers to safely split it out for either. Do not query this
// constant against an environment where
// supabase/migrations/20260819120000_add_restaurant_phone.sql has not
// been applied.
// starts_on/ends_on/parent_venue_type/parent_venue_id/opening_weekdays
// (pop-ups and temporary venues) and is_expired both added by
// 20260829150000_add_popup_expiry_to_views_and_search.sql — same
// deployment-ordering hazard as is_hall_of_fame/phone above, accepted
// for the same reason (every caller needs Restaurant.isExpired/
// isTemporary to work correctly, no safe subset to split them into).
// status/status_since/status_note (venue lifecycle display) have existed
// on restaurants since the initial production schema — no
// deployment-ordering hazard like the columns documented above, just
// never selected until now. See lib/core/utils/venue_lifecycle.dart and
// MODERATION_MANUAL_CHECKPOINTS.md checkpoints 4/5.
// created_at/missing_listing_report_id (Fresh Finds, 20260924140000_add_
// missing_listing_report_link.sql) — created_at has existed since the
// initial schema, missing_listing_report_id is new but nullable, so
// neither has a deployment-ordering hazard for existing rows.
// cover_photo_url (20261006120000_add_cover_photo_url_to_full_views.sql) —
// a LATERAL join onto restaurant_photos, resolved server-side once for
// every caller of this constant rather than a second query per surface.
// Null for the large majority of restaurants; see Restaurant.coverImageUrl.
// worlds_50_best_url (20261021120000_add_worlds_50_best_urls.sql) — that
// migration must be live before a build carrying this list ships, or every
// restaurants_full select fails.
// cuisine_names, cuisine_family_slugs (20261101150000_add_restaurant_
// cuisines.sql, applied 2026-11-02) — same rule: live before a build
// carrying this list ships.
// selection_category_slugs, selection_category_names (20261102470000_add_
// selection_categories.sql, applied 2026-12-16) — same rule.
const restaurantFullColumns =
    'id, restaurant_code, name, michelin_stars, inclusion_reason, '
    'city_id, city_name, region, country_code, country_name, flag_emoji, address, '
    'google_place_id, michelin_url, website_url, booking_url, phone, '
    'property_name, is_in_hotel, hotel_id, hotel_name, worlds_50_best_rank, '
    'is_hall_of_fame, starts_on, ends_on, parent_venue_type, '
    'parent_venue_id, opening_weekdays, is_expired, status, status_since, '
    'status_note, created_at, missing_listing_report_id, cover_photo_url, '
    'cover_focus_x, cover_focus_y, cover_zoom, card_photo_url, card_focus_x, '
    'card_focus_y, card_zoom, worlds_50_best_url, cuisine_names, '
    'cuisine_family_slugs, selection_category_slugs, '
    'selection_category_names';

class RestaurantRepository {
  RestaurantRepository(this._client);

  final SupabaseClient _client;

  // Every published photo for one restaurant, in display_order — the
  // Detail screen's own swipeable set. Deliberately NOT on
  // restaurants_full/restaurantFullColumns: that view resolves only the
  // single cover photo for every list-shaped surface (Explore, Wishlist,
  // Passport, Friend activity, Rankings, Guides — a second query per row
  // there would be real N+1), but the full ordered set is only ever
  // needed for the one venue currently open on Detail — a second query
  // there is the right shape, not a workaround.
  // Renamed from getPhotoUrls (id, image_url, alt_text, display_order —
  // was image_url alone): the Report action on this gallery
  // (VenueDetailHero.onTapReportPhoto) needs each photo's real id,
  // content_reports.content_id, not just its url.
  Future<List<PublishedVenuePhoto>> getPhotos(String restaurantId) async {
    final rows = await _client
        .from('restaurant_photos')
        .select(
          'id, image_url, alt_text, display_order, focus_x, focus_y, zoom, is_card, card_focus_x, card_focus_y, card_zoom',
        )
        .eq('restaurant_id', restaurantId)
        // ascending: postgrest-dart's order() defaults to DESCENDING, which put
        // the highest display_order first — the reverse of the cover every card
        // shows (restaurants_full/hotels_full take the lowest).
        .order('display_order', ascending: true);
    return [
      for (final row in rows as List)
        PublishedVenuePhoto.fromJson(row as Map<String, dynamic>),
    ];
  }

  // One restaurant by id — a cheap, single-row fetch against the same
  // restaurants_full columns getAll()/search() already use. Added for
  // Community's "Hot Right Now" hero (community_screen.dart): a
  // CommunityRankingEntry only carries a restaurant_id plus a handful of
  // summary fields, not enough to push RestaurantDetailScreen (which
  // requires a full Restaurant), so the detail screen resolves the full
  // row on tap rather than the summary list eagerly fetching one.
  Future<Restaurant?> getById(String id) async {
    final row = await _client
        .from('restaurants_full')
        .select(restaurantFullColumns)
        .eq('id', id)
        .maybeSingle();
    if (row == null) return null;
    return Restaurant.fromJson(row);
  }

  // Explore's Worth the Journey candidates: the restaurants that can rank
  // in the top [limit] by current stars then World's 50 Best rank. The
  // caller still picks with selectDiscoveryRestaurants (see
  // fetchLeaderCandidates for why the server doesn't decide alone).
  Future<List<Restaurant>> getDiscoveryCandidates({int limit = 8}) async {
    final rows = await fetchLeaderCandidates(
      select: () =>
          _client.from('restaurants_full').select(restaurantFullColumns),
      selectKeys: () => _client
          .from('restaurants_full')
          .select('id, michelin_stars, worlds_50_best_rank'),
      primaryKey: 'michelin_stars',
      secondaryKey: 'worlds_50_best_rank',
      limit: limit,
    );
    return rows.map(Restaurant.fromJson).toList();
  }

  // Explore's Fresh Finds candidates: the newest [limit] restaurants added
  // from a missing-listing report — the only restaurants selectFreshFinds
  // ever keeps, so fetching just these shows exactly what it showed when
  // it filtered the whole catalogue.
  Future<List<Restaurant>> getFreshFindCandidates({int limit = 10}) async {
    final rows = await _client
        .from('restaurants_full')
        .select(restaurantFullColumns)
        .not('missing_listing_report_id', 'is', null)
        .not('created_at', 'is', null)
        .order('created_at', ascending: false)
        .order('id', ascending: true)
        .limit(limit);
    return rows.map(Restaurant.fromJson).toList();
  }

  // Search with optional Michelin star, award and country filters.
  // [countryCode] is the ISO 3166-1 alpha-2 code stored on restaurants_full,
  // e.g. 'NL', 'BE', 'FR', 'ES'. [worlds50BestOnly] and [hallOfFameOnly] are
  // mutually exclusive alternatives to [stars] in the Explore UI (its award
  // filter is a single-select), but nothing here enforces that — each is
  // applied independently, ANDed together, whichever are non-null/true.
  //
  // [starsOnly] restricts to restaurants that currently hold ANY Michelin
  // star (michelin_stars is not null) — added for Guides' Michelin
  // Restaurants catalogue (Step 2B), which must only ever browse currently-
  // starred restaurants, including when no specific [stars] tier is
  // selected. Explore never passes this (defaults false), so its "All"
  // restaurant search — which intentionally includes unstarred
  // restaurants — is unaffected.
  /// Trips' venue pickers: [query] (same per-word matching as [search])
  /// limited to a trip's destinations — venues in any of [cityIds] or in
  /// any of [countryCodes] (whole-country legs). Keyed on catalogue codes
  /// and ids only, never on a name, never on `property_name`. Sorted A→Z
  /// (`ascending` explicit — postgrest-dart's default is descending).
  Future<List<Restaurant>> searchInPlaces(
    String query, {
    List<String> countryCodes = const [],
    List<String> cityIds = const [],
  }) async {
    if (countryCodes.isEmpty && cityIds.isEmpty) return [];
    PostgrestFilterBuilder<PostgrestList> filtered() {
      var builder = _client
          .from('restaurants_full')
          .select(restaurantFullColumns);
      for (final filter in buildIlikeOrFilters(query, [
        'name',
        'city_name',
        'country_name',
      ])) {
        builder = builder.or(filter);
      }
      return builder.or(
        [
          if (cityIds.isNotEmpty) 'city_id.in.(${cityIds.join(',')})',
          if (countryCodes.isNotEmpty)
            'country_code.in.(${countryCodes.join(',')})',
        ].join(','),
      );
    }

    // A whole-country leg in France or Spain alone matches hundreds of
    // rows, so page past the row cap (see fetchAllRows).
    final rows = await fetchAllRows(
      () => filtered()
          .order('is_expired', ascending: true)
          .order('name', ascending: true)
          .order('id', ascending: true),
    );
    return rows.map(Restaurant.fromJson).toList();
  }

  Future<List<Restaurant>> search(
    String query, {
    int? stars,
    bool starsOnly = false,
    bool worlds50BestOnly = false,
    bool hallOfFameOnly = false,
    String? countryCode,
    Set<String> cuisineFamilies = const {},
    Set<String> selectionCategories = const {},
    List<String>? onlyIds,
  }) async {
    // The Price filter narrows to restaurants in the chosen categories
    // (restaurant_price_bands); none in them means no results, not all.
    if (onlyIds != null && onlyIds.isEmpty) return [];
    PostgrestFilterBuilder<PostgrestList> filtered() {
      var builder = _client
          .from('restaurants_full')
          .select(restaurantFullColumns);
      if (onlyIds != null) builder = builder.inFilter('id', onlyIds);

      // One .or() call per word in [query] — "Flore Amsterdam" must match a
      // venue with "Flore" in one field and "Amsterdam" in another, not just
      // a single field containing the whole two-word string. Each call
      // appends its own `or=` query param (postgrest-dart never overwrites a
      // repeated one), and PostgREST ANDs all top-level params together, so
      // a row has to satisfy every word's group — see
      // buildIlikeOrFilters()'s own doc comment for the full reasoning. A
      // single-word query loops exactly once, producing the identical filter
      // buildIlikeOrFilter() would have built — unchanged single-word search.
      //
      // cuisine_search (MICHELIN's cuisine labels plus their family names,
      // e.g. "Sushi Japanese") makes "sushi" or "japanese" find the
      // restaurant like a city or a name would.
      for (final filter in buildIlikeOrFilters(query, [
        'name',
        'city_name',
        'country_name',
        'cuisine_search',
      ])) {
        builder = builder.or(filter);
      }
      // Any of the chosen families: a restaurant with Japanese and Creative
      // matches either.
      if (cuisineFamilies.isNotEmpty) {
        builder = builder.overlaps(
          'cuisine_family_slugs',
          cuisineFamilies.toList()..sort(),
        );
      }
      // Any of the chosen Selection kinds. The view fills the slugs only
      // for current Selection members, so this is also "in the Selection".
      if (selectionCategories.isNotEmpty) {
        builder = builder.overlaps(
          'selection_category_slugs',
          selectionCategories.toList()..sort(),
        );
      }
      if (stars != null) {
        builder = builder.eq('michelin_stars', stars);
      } else if (starsOnly) {
        builder = builder.not('michelin_stars', 'is', null);
      }
      if (worlds50BestOnly) {
        builder = builder.not('worlds_50_best_rank', 'is', null);
      }
      if (hallOfFameOnly) {
        // is_hall_of_fame, not inclusion_reason — inclusion_reason is
        // creation provenance only and is never actually set to
        // 'hall_of_fame' by the import path (every current Hall of Fame
        // member also holds a Michelin star, so import always picks
        // 'michelin_star' instead); filtering on it here previously matched
        // zero real restaurants. is_hall_of_fame is the authoritative,
        // correctly-derived column — see restaurants_full's definition.
        builder = builder.eq('is_hall_of_fame', true);
      }
      if (countryCode != null) {
        builder = builder.eq('country_code', countryCode);
      }
      return builder;
    }

    // Pop-ups: a SQL-side sort key, not a client-side re-sort — the
    // latter only ever sorts within one already-fetched page and
    // silently breaks the moment pagination exists. `.order()` chains
    // (PostgrestTransformBuilder appends each call to the same ORDER BY
    // clause), so is_expired is always the primary key and the existing
    // name/worlds_50_best_rank order becomes the secondary key within
    // each is_expired group, completely unchanged otherwise.
    //
    // is_expired, not ends_on: sorting by the raw date (even NULLS
    // FIRST) is wrong the moment both an expired and a still-running
    // pop-up are in the same result set — a pop-up that closed a year
    // ago has an EARLIER date than one still running for months, so
    // ascending-by-date would rank the long-expired one above the
    // active one. The boolean is correct regardless of how far in the
    // past or future any individual ends_on falls.
    //
    // `ascending` must be passed explicitly on every key here —
    // PostgrestTransformBuilder.order() defaults to `ascending: false`
    // (descending), not true, so an unqualified .order('worlds_50_best_
    // rank') silently rendered #50 first, and an unqualified
    // .order('is_expired') would put expired results FIRST.
    //
    // Paged past PostgREST's row cap, with `id` as the unique last key that
    // keeps pages stable (see fetchAllRows): Guides' MICHELIN catalogue
    // alone is well over 1000 restaurants.
    final rows = await fetchAllRows(
      () => worlds50BestOnly
          ? filtered()
                .order('is_expired', ascending: true)
                .order('worlds_50_best_rank', ascending: true)
                .order('id', ascending: true)
          : filtered()
                .order('is_expired', ascending: true)
                // A to Z: `.order()` alone sorts descending, which put
                // Explore's results at Z first (seen 2026-11-30 once a
                // type alone could list the whole catalogue).
                .order('name', ascending: true)
                .order('id', ascending: true),
    );
    return rows.map(Restaurant.fromJson).toList();
  }

  // Countries that have at least one restaurant, for the filter chips.
  // Two queries total, never one per country: the distinct country_code
  // values present on restaurants_full, resolved against public.countries
  // by the shared resolveVenueCountries() helper (also used by
  // HotelRepository.getCountries()).
  //
  // [starsOnly] narrows the first query to currently-starred restaurants
  // only — Guides' Michelin Restaurants catalogue (Step 2B) uses this so
  // its country picker never offers a country whose only restaurants are
  // unstarred. Explore never passes this (defaults false), so its own
  // country list is unaffected.
  Future<List<VenueCountry>> getCountries({bool starsOnly = false}) async {
    //
    // One country_code per restaurant, so this crosses PostgREST's row cap
    // too: paged (see fetchAllRows), or countries whose rows come after row
    // 1000 silently drop out of the picker.
    final restaurantRows = await fetchAllRows(() {
      var query = _client.from('restaurants_full').select('country_code, id');
      if (starsOnly) {
        query = query.not('michelin_stars', 'is', null);
      }
      return query.order('id', ascending: true);
    });
    final presentCodes = <String>{
      for (final row in restaurantRows)
        if ((row['country_code'] as String?)?.isNotEmpty ?? false)
          row['country_code'] as String,
    };
    return resolveVenueCountries(_client, presentCodes);
  }

  // Every cuisine family, in its own display order, and nothing else: one
  // small query. The Guides narrow it to the families present in the
  // places they already loaded (see guide_cuisine_filter.dart), so they
  // need no scan of every restaurant the way getCuisineFamilies() does.
  Future<List<CuisineFamily>> getCuisineFamilyCatalogue() async {
    final rows = await _client
        .from('cuisine_families')
        .select('slug, name')
        .order('display_order', ascending: true);
    return [for (final row in rows) CuisineFamily.fromJson(row)];
  }

  // Explore's cuisine filter options: the cuisine families, in their own
  // display order, that at least one restaurant actually has — the same
  // "only what exists" rule as getCountries(), so the picker never offers a
  // family that can only return nothing. Paged for the same row-cap reason.
  Future<List<CuisineFamily>> getCuisineFamilies() async {
    final familiesFuture = _client
        .from('cuisine_families')
        .select('slug, name')
        .order('display_order', ascending: true);
    final restaurantRows = await fetchAllRows(
      () => _client
          .from('restaurants_full')
          .select('cuisine_family_slugs, id')
          .not('cuisine_family_slugs', 'is', null)
          .order('id', ascending: true),
    );
    final present = <String>{
      for (final row in restaurantRows)
        ...((row['cuisine_family_slugs'] as List?)?.cast<String>() ?? const []),
    };
    return [
      for (final row in await familiesFuture)
        if (present.contains(row['slug'])) CuisineFamily.fromJson(row),
    ];
  }
}
