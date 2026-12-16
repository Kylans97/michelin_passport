import '../reports/widgets/report_missing_listing_sheet.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/repositories/event_tag_repository.dart';
import '../../core/analytics/analytics_event.dart';
import '../../core/analytics/analytics_properties.dart';
import '../../core/analytics/analytics_service.dart';
import '../../core/analytics/screen_usage.dart';
import '../../core/analytics/supabase_analytics_service.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_surface_context.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/country_filter_control.dart';
import '../../core/widgets/cs_filter_chip.dart';
import '../../core/widgets/cs_search_field.dart';
import '../../core/widgets/floating_nav_bar.dart';
import '../../data/repositories/editorial_selection_repository.dart';
import '../../data/repositories/restaurant_price_repository.dart';
import '../../data/repositories/events_repository.dart';
import '../../data/repositories/explore_for_you_repository.dart';
import '../../data/repositories/explore_social_repository.dart';
import '../../data/repositories/hotel_repository.dart';
import '../../data/repositories/journey_repository.dart';
import '../../data/repositories/vineyard_repository.dart';
import '../../data/repositories/restaurant_repository.dart';
import '../../models/selection_category.dart';
import '../../models/cuisine_family.dart';
import '../../models/event.dart';
import '../../models/hotel.dart';
import '../../models/friendship.dart';
import '../../models/journey.dart';
import '../../models/passport_venue.dart';
import '../../models/restaurant.dart';
import '../../models/venue_country.dart';
import '../../models/vineyard.dart';
import '../events/event_detail_screen.dart';
import '../events/events_screen.dart';
import '../friends/friend_profile_screen.dart'
    show FriendProfileScreen, FriendVenueVisit, openVisitDetail;
import '../guides/guides_screen.dart';
import '../guides/widgets/guide_destination_row.dart';
import '../hotels/hotel_detail_screen.dart';
import '../journeys/journeys_screen.dart';
import '../private_chefs/private_chefs_screen.dart';
import '../restaurants/restaurant_detail_screen.dart';
import 'discovery_selectors.dart';
import 'explore_view_model.dart';
import 'models/explore_filters.dart'
    show RestaurantAwardFilter, HotelKeysFilter;
import 'explore_signals.dart';
import 'social_selectors.dart';
import 'models/explore_search_results.dart';
import 'models/explore_search_type.dart';
import 'personal_ranking.dart';
import 'widgets/explore_discovery_sections.dart';
import 'widgets/explore_filter_sheet.dart';
import 'widgets/explore_search_results_view.dart';
import 'explore_feed.dart';
import 'widgets/explore_feed_sections.dart';

/// Explore — Mantelier's discovery front door. Two mutually exclusive
/// modes, switched purely by whether the search query is empty (see
/// [_isSearching]), never shown at once:
///
/// DISCOVERY MODE (query empty): a permanent "Collections" entry
/// (Navigation Step 1, relabeled by Navigation & Information Architecture
/// V2 §3 — routes to the existing GuidesScreen, never a duplicate landing
/// page rendered inline here), then an editorial browse —
/// What's On (the soonest upcoming event), Worth the Journey (a restaurant
/// selection), Stay a Little Longer (a hotel selection). The three
/// catalogue sections are loaded once per screen lifetime via three
/// independent futures, so one catalogue failing (e.g. Events) never
/// blocks the other two sections from rendering.
///
/// SEARCH MODE (query non-empty): universal search across the restaurant,
/// hotel and event catalogues at once ("All"), or narrowed to one via the
/// [ExploreSearchType] chips. Country is an independent, optional
/// refinement on top of the text query — never a prerequisite for it (see
/// RestaurantRepository.search()/HotelRepository.search()/
/// EventsRepository.loadEvents(), and buildIlikeOrFilter's own note on the
/// untrimmed-query bug this already fixed).
///
/// Discovery also carries five social sections (testers' feedback,
/// 2026-11-29): "From your friends", "Your friends' favourites" and
/// "Friends with your taste" from visits friends shared with friends, "Most
/// saved by members" and
/// "Popular with members" as anonymous totals only. Each is hidden until it has something to show.
class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final _searchCtrl = TextEditingController();
  // Search mode stays open while the field is active, so a type, cuisine
  // or country can be chosen before (or without) typing (product owner,
  // 2026-11-30: "ik wil puur kunnen zoeken op restaurants, hotels, events
  // of juist de combinatie van restaurants met een type keuken zonder dat
  // ik al letters intyp").
  final _searchFocus = FocusNode();
  // How many of each kind the results show; "Show more" adds a step.
  static const _resultStep = 50;
  int _shown = _resultStep;

  late final _restaurantRepo = RestaurantRepository(Supabase.instance.client);
  late final _priceRepo = RestaurantPriceRepository(Supabase.instance.client);
  late final _hotelRepo = HotelRepository(Supabase.instance.client);
  late final _eventsRepo = EventsRepository(Supabase.instance.client);
  late final _selectionRepo = EditorialSelectionRepository(
    Supabase.instance.client,
  );

  String _query = '';
  Timer? _debounce;
  // Persists only the usage events (search/filter happened — never the
  // query or the filter value); see SupabaseAnalyticsService.
  late final AnalyticsService _usage = SupabaseAnalyticsService.ofInstance();
  bool _searchUsageTracked = false;
  // explore_signals already sent during this search, so a debounce re-run
  // of the same search never counts twice. Cleared with the field.
  final Set<ExploreSignal> _sentSearchSignals = {};

  ExploreSearchType _searchType = ExploreSearchType.all;
  RestaurantAwardFilter _restaurantAward = RestaurantAwardFilter.all;
  HotelKeysFilter _hotelKeys = HotelKeysFilter.all;
  VenueCountry? _country;
  // Cuisine family slugs; empty means all cuisines. Restaurants only, like
  // the award filter.
  Set<String> _cuisineFamilies = const {};
  // Selection category slugs; empty means no Selection narrowing.
  // Restaurants only. No search signal is sent for it: the signals table
  // accepts a fixed set of dimensions, and this is not one of them yet.
  Set<String> _selectionCategories = const {};
  // Price categories (1-4); empty means any price. Restaurants only.
  Set<int> _priceBands = const {};

  // The last successfully loaded search result set, kept on screen (stale)
  // while a new one is in flight — see _runSearch: a keystroke never
  // blanks the list back to nothing, only a small inline indicator appears
  // alongside what's already showing, avoiding the flicker a full
  // spinner-replaces-everything approach would cause on every keystroke.
  ExploreSearchResults? _searchResults;
  bool _searching = false;
  bool _searchError = false;

  // Discovery content — each independent, loaded once at first mount, not
  // re-fetched while typing (Discovery mode has no filters of its own).
  // Restaurants and hotels are only the rows each section can show, not the
  // catalogue: the whole of both was about 1 MB per mount (2026-10-30). The
  // selectors below still make the final pick, so what shows is unchanged.
  late final Future<List<Event>> _discoveryEventsFuture = _eventsRepo
      .loadEvents(from: DateTime.now())
      .then(eventsNotEnded);
  late final Future<List<Restaurant>> _discoveryRestaurantsFuture =
      _restaurantRepo.getDiscoveryCandidates();
  late final Future<List<Hotel>> _discoveryHotelsFuture = _hotelRepo
      .getDiscoveryCandidates();
  late final Future<List<Restaurant>> _freshRestaurantsFuture = _restaurantRepo
      .getFreshFindCandidates();
  late final Future<List<Hotel>> _freshHotelsFuture = _hotelRepo
      .getFreshFindCandidates();
  // The Selection, newest first. A failure leaves the section out rather
  // than failing Explore, like every other discovery section.
  late final Future<List<SelectionEntry>> _selectionFuture = _selectionRepo
      .loadCurrent()
      .catchError((Object _) => const <SelectionEntry>[]);

  // The social sections. Each degrades to "nothing to show" on failure,
  // like every other discovery section.
  late final _socialRepo = ExploreSocialRepository(Supabase.instance.client);
  late final Future<ExploreFriendsFeed> _friendsFeedFuture = _socialRepo
      .loadFriendsFeed()
      .catchError((Object _) => ExploreFriendsFeed.empty);
  late final Future<List<PopularVenue>> _popularFuture = _socialRepo
      .loadPopularWithMembers()
      .catchError((Object _) => const <PopularVenue>[]);
  late final Future<List<PopularVenue>> _mostSavedFuture = _socialRepo
      .loadMostSaved()
      .catchError((Object _) => const <PopularVenue>[]);

  // Personal ordering (testers, 2026-11-29; product owner: reorder the
  // existing rails, not a separate section). The member's own picks go
  // first in Worth the Journey and Stay a Little Longer, and Mantelier's
  // latest is put in their order. Since 2026-12-02 no card says why: the
  // row's name says there is a link (product owner).
  // Without signals, or before 20261101950000 is applied, every rail is
  // exactly the editorial one. What's On keeps its own event ranking and
  // Fresh Finds its chronology.
  late final _forYouRepo = ExploreForYouRepository(Supabase.instance.client);

  late final Future<PersonalRail<Restaurant>> _worthTheJourneyFuture =
      () async {
        final (editorial, personal) = await (
          _discoveryRestaurantsFuture
              .then(selectDiscoveryRestaurants)
              .catchError((Object _) => const <Restaurant>[]),
          _forYouRepo.forYouRestaurants().catchError(
            (Object _) => PersonalRail.empty<Restaurant>(),
          ),
        ).wait;
        return PersonalRail(
          personalFirst(
            personal: personal.venues,
            editorial: editorial,
            idOf: (r) => r.id,
          ),
          personal.reasons,
        );
      }();

  late final Future<PersonalRail<Hotel>> _stayFuture = () async {
    final (editorial, personal) = await (
      _discoveryHotelsFuture
          .then(selectDiscoveryHotels)
          .catchError((Object _) => const <Hotel>[]),
      _forYouRepo.forYouHotels().catchError(
        (Object _) => PersonalRail.empty<Hotel>(),
      ),
    ).wait;
    return PersonalRail(
      personalFirst(
        personal: personal.venues,
        editorial: editorial,
        idOf: (h) => h.id,
      ),
      personal.reasons,
    );
  }();

  late final Future<PersonalRail<Restaurant>> _latestFuture = () async {
    final latest = [
      for (final entry in (await _selectionFuture).take(exploreRowMaximum))
        entry.restaurant,
    ];
    return _forYouRepo
        .reorderRestaurants(latest)
        .catchError(
          (Object _) => PersonalRail(latest, const <String, String>{}),
        );
  }();

  late final Future<ExploreFeed> _feedFuture = () async {
    final (restaurants, hotels, friends, popular, saved, latest) = await (
      _worthTheJourneyFuture.catchError(
        (Object _) => PersonalRail.empty<Restaurant>(),
      ),
      _stayFuture.catchError((Object _) => PersonalRail.empty<Hotel>()),
      _friendsFeedFuture,
      _popularFuture,
      _mostSavedFuture,
      _latestFuture.catchError((Object _) => PersonalRail.empty<Restaurant>()),
    ).wait;
    final fresh =
        await Future.wait<Object>([
          _freshRestaurantsFuture,
          _freshHotelsFuture,
          _discoveryEventsFuture,
        ]).then<List<FreshFindItem>>(
          (r) => selectFreshFinds(
            restaurants: r[0] as List<Restaurant>,
            hotels: r[1] as List<Hotel>,
            events: r[2] as List<Event>,
          ),
          onError: (Object _) => const <FreshFindItem>[],
        );
    return composeExploreFeed(
      restaurants: restaurants,
      hotels: hotels,
      friends: friends,
      popular: popular,
      saved: saved,
      latest: latest,
      freshFinds: fresh,
    );
  }();

  /// Opens a card from the five-row feed, recorded as it was before the
  /// rows were merged.
  void _openFeedItem(ExploreFeedItem item) {
    switch (item.source) {
      case ExploreFeedSource.friendVisit:
        trackFeatureUsed(AnalyticsEvent.exploreFriendsVisitOpened);
        _openFriendVisit(item.visit!);
        return;
      case ExploreFeedSource.friendFavourite:
        trackFeatureUsed(AnalyticsEvent.exploreFriendsFavouriteOpened);
      case ExploreFeedSource.members:
        trackFeatureUsed(AnalyticsEvent.explorePopularOpened);
      case ExploreFeedSource.forYou ||
          ExploreFeedSource.selection ||
          ExploreFeedSource.freshFind:
        break;
    }
    switch ((item.venue, item.fresh)) {
      case (final PassportVenue venue, _):
        _openVenue(venue);
      case (_, FreshFindRestaurant(:final restaurant)):
        _openRestaurant(restaurant);
      case (_, FreshFindHotel(:final hotel)):
        _openHotel(hotel);
      case (_, FreshFindEvent(:final event)):
        _openEvent(event);
      default:
        break;
    }
  }

  // Search mode's country picker options — doesn't depend on the query or
  // any other filter, only on which countries exist in each catalogue.
  late final Future<
    (List<VenueCountry>, List<VenueCountry>, List<VenueCountry>)
  >
  _countriesFuture = _loadCountries();

  // Search mode's cuisine picker options (Restaurants only). A failure
  // leaves the picker without options rather than failing the search.
  late final Future<List<CuisineFamily>> _cuisineFamiliesFuture =
      _restaurantRepo.getCuisineFamilies().catchError(
        (Object _) => const <CuisineFamily>[],
      );

  // The Selection's kinds of place for the Filters sheet. A failure
  // leaves the group out rather than failing the sheet.
  late final Future<List<SelectionCategory>> _selectionCategoriesFuture =
      _selectionRepo.loadCategories().catchError(
        (Object _) => const <SelectionCategory>[],
      );

  /// A filter that narrows the search on its own, without typed text.
  bool get _hasSearchFilter =>
      _searchType != ExploreSearchType.all ||
      _country != null ||
      _cuisineFamilies.isNotEmpty ||
      _selectionCategories.isNotEmpty ||
      _priceBands.isNotEmpty ||
      _restaurantAward != RestaurantAwardFilter.all ||
      _hotelKeys != HotelKeysFilter.all;

  /// Search mode: typed text, an active field, or a filter set.
  bool get _isSearching =>
      isExploreSearching(_query) || _searchFocus.hasFocus || _hasSearchFilter;

  /// Whether there is anything to search on. Without text or a filter the
  /// whole catalogue would load, so search mode shows a hint instead.
  bool get _canSearch => isExploreSearching(_query) || _hasSearchFilter;

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(_onSearchFocusChanged);
    _loadWineEventIds(() => EventTagRepository(Supabase.instance.client));
    _selectionFuture.then((entries) {
      if (!mounted || entries.isEmpty) return;
      setState(() {
        _selectionIds = {for (final e in entries) e.restaurant.id};
      });
    });
  }

  /// Restaurants currently in our Selection, so a search result without a
  /// star says "Mantelier Selection" the way New at Mantelier's cards do
  /// (product owner, 2026-12-02). Empty until loaded: the line is then
  /// simply not there.
  Set<String> _selectionIds = const {};

  /// Events tagged Wine or Winemaker, for their claret card ground
  /// (2026-12-02). Empty until loaded, or if the lookup fails: the cards
  /// then simply stay green.
  Set<String> _wineEventIds = const {};

  void _loadWineEventIds(EventTagRepository Function() repo) {
    try {
      repo()
          .loadEventIdsForTagSlugs(const {'wine', 'winemaker'})
          .then((ids) {
            if (mounted) setState(() => _wineEventIds = ids);
          })
          .catchError((Object _) {});
    } catch (_) {
      // No client (tests without Supabase): the cards stay green.
    }
  }

  void _onSearchFocusChanged() {
    if (mounted) setState(() {});
  }

  /// Back to the feed: no text, no filters, keyboard down.
  void _cancelSearch() {
    _debounce?.cancel();
    _searchCtrl.clear();
    _searchFocus.unfocus();
    setState(() {
      _query = '';
      _searchType = ExploreSearchType.all;
      _country = null;
      _cuisineFamilies = const {};
      _selectionCategories = const {};
      _priceBands = const {};
      _restaurantAward = RestaurantAwardFilter.all;
      _hotelKeys = HotelKeysFilter.all;
      _searchResults = null;
      _searchError = false;
      _shown = _resultStep;
    });
    _searchUsageTracked = false;
    _sentSearchSignals.clear();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchFocus.removeListener(_onSearchFocusChanged);
    _searchFocus.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<(List<VenueCountry>, List<VenueCountry>, List<VenueCountry>)>
  _loadCountries() async {
    final restaurantsFuture = _restaurantRepo.getCountries();
    final hotelsFuture = _hotelRepo.getCountries();
    final eventsFuture = _eventsRepo.getCountries();
    return (await restaurantsFuture, await hotelsFuture, await eventsFuture);
  }

  // The mode switch itself (Discovery ↔ Search) happens synchronously,
  // right here, on every keystroke — no debounce, no network dependency,
  // exactly the "immediate, no submit button" behavior the redesign
  // requires. Only the actual catalogue re-fetch behind Search mode is
  // debounced (see below), so the discovery feed disappearing and a
  // (possibly still-loading) search view appearing is instant either way.
  void _onQueryChanged(String value) {
    setState(() => _query = value);
    _debounce?.cancel();
    if (value.trim().isEmpty) {
      _searchUsageTracked = false;
      _sentSearchSignals.clear();
      // With a filter set, clearing the text shows everything it matches.
      if (!_hasSearchFilter) return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), _runSearch);
  }

  Future<void> _runSearch() async {
    if (!_canSearch) return;
    setState(() {
      _searching = true;
      _shown = _resultStep;
    });
    try {
      final results = await _fetchSearchResults();
      if (!mounted) return;
      setState(() {
        _searchResults = results;
        _searching = false;
        _searchError = false;
      });
      // One search per query typed from an empty field — the debounce
      // re-runs this on every pause while typing, which would otherwise
      // count "tom", "toma", "tomas" as three searches.
      if (!_searchUsageTracked) {
        _searchUsageTracked = true;
        _usage.track(AnalyticsEvent.exploreSearchPerformed);
      }
      unawaited(_sendSearchSignals(_query, results));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        // A failed background refresh leaves any existing stale results on
        // screen — only surface the error state when there's nothing at
        // all to show yet, mirroring PassportScreen's own _load().
        _searchError = _searchResults == null;
      });
    }
  }

  // What this search named and, if it found nothing, what it was
  // filtered on — entities and filter values, never the text itself.
  Future<void> _sendSearchSignals(
    String query,
    ExploreSearchResults results,
  ) async {
    try {
      final families = await _cuisineFamiliesFuture;
      final (restaurantCountries, hotelCountries, eventCountries) =
          await _countriesFuture;
      final matches = searchMatches(
        query: query,
        results: results,
        families: families,
        countries: [
          ...restaurantCountries,
          ...hotelCountries,
          ...eventCountries,
        ],
      );
      final signals = [
        ...matches,
        if (results.isEmpty)
          ...noResults(
            filters: activeFilters(
              searchType: _searchType,
              countryCode: _country?.code,
              cuisineFamilies: _cuisineFamilies,
              restaurantAward: _restaurantAward,
              hotelKeys: _hotelKeys,
            ),
            matches: matches,
          ),
      ].where(_sentSearchSignals.add).toList();
      sendExploreSignals(signals);
    } catch (_) {
      // Tracking is best-effort; the search itself already succeeded.
    }
  }

  // Exactly one restaurant query + one hotel query + one event query for
  // "All" (run concurrently, awaited in turn) — never one query per
  // result, never N+1. Query text and country are independent filters on
  // every one of the three catalogue searches.
  // Wine estates are searched on the server (names, then region and town),
  // since the catalogue grows past what a phone should download; their
  // countries are read once, three short columns per estate. Trains and
  // ships are a small catalogue: read once, on first search, and filtered
  // on the device. A failure, or the tables not readable yet, leaves them
  // out of "All" rather than failing the search.
  late final _vineyardRepo = VineyardRepository(Supabase.instance.client);
  Future<void>? _vineyardCountriesLoad;
  List<VenueCountry> _vineyardCountries = const [];
  Future<List<Journey>>? _journeyCatalogue;
  List<Journey> _journeysLoaded = const [];

  void _loadVineyardCountries() => _vineyardCountriesLoad ??= _vineyardRepo
      .getCountries()
      .then((rows) {
        if (!mounted) return;
        setState(() {
          _vineyardCountries = mergeVenueCountries([
            [
              for (final c in rows)
                VenueCountry(name: c.name, code: c.code, flag: c.flag),
            ],
          ]);
        });
      })
      .catchError((Object _) {
        _vineyardCountriesLoad = null; // try again on the next search
      });

  Future<List<Journey>> _journeys() =>
      _journeyCatalogue ??= JourneyRepository(Supabase.instance.client)
          .getPublishedJourneys()
          .then((all) {
            _journeysLoaded = all;
            return all;
          })
          .catchError((Object _) {
            _journeyCatalogue = null;
            return const <Journey>[];
          });

  // Every estate, loaded once, for a search with a filter but no text
  // (tester feedback, 2026-12-01: Wine estates showed nothing until
  // something was typed, while restaurants and hotels list everything).
  Future<List<Vineyard>>? _allVineyards;

  Future<List<Vineyard>> _matchingVineyards(String query) async {
    _loadVineyardCountries();
    if (!isExploreSearching(query)) {
      final all = await (_allVineyards ??= _vineyardRepo.getAll().catchError((
        Object _,
      ) {
        _allVineyards = null; // try again on the next search
        return const <Vineyard>[];
      }));
      final country = _country?.code;
      return country == null
          ? all
          : [
              for (final v in all)
                if (v.countryCode == country) v,
            ];
    }
    return _vineyardRepo
        .searchByNameOrPlace(query, countryCode: _country?.code)
        .catchError((Object _) => const <Vineyard>[]);
  }

  Future<List<Journey>> _matchingJourneys(
    String query, {
    JourneyKind? kind,
  }) async => filterExploreJourneys(
    await _journeys(),
    query: query,
    kind: kind,
    countryCode: _country?.code,
  );

  Future<ExploreSearchResults> _fetchSearchResults() async {
    final query = _query;
    switch (_searchType) {
      case ExploreSearchType.estates:
        return ExploreSearchResults(
          restaurants: const [],
          hotels: const [],
          events: const [],
          vineyards: await _matchingVineyards(query),
        );
      case ExploreSearchType.trains || ExploreSearchType.ships:
        return ExploreSearchResults(
          restaurants: const [],
          hotels: const [],
          events: const [],
          journeys: await _matchingJourneys(
            query,
            kind: _searchType == ExploreSearchType.trains
                ? JourneyKind.train
                : JourneyKind.ship,
          ),
        );
      case ExploreSearchType.restaurants:
        final priceIds = _priceBands.isEmpty
            ? null
            : await _priceRepo.restaurantIdsInBands(_priceBands);
        final restaurants = await _restaurantRepo.search(
          query,
          onlyIds: priceIds,
          stars: _restaurantAward.starsParam,
          worlds50BestOnly: _restaurantAward.isWorlds50Best,
          hallOfFameOnly: _restaurantAward.isHallOfFame,
          countryCode: _country?.code,
          cuisineFamilies: _cuisineFamilies,
          selectionCategories: _selectionCategories,
        );
        return ExploreSearchResults(
          restaurants: restaurants,
          hotels: const [],
          events: const [],
        );
      case ExploreSearchType.hotels:
        final hotels = await _hotelRepo.search(
          query,
          keys: _hotelKeys.keysParam,
          worlds50BestOnly: _hotelKeys.isWorlds50Best,
          countryCode: _country?.code,
        );
        return ExploreSearchResults(
          restaurants: const [],
          hotels: hotels,
          events: const [],
        );
      case ExploreSearchType.events:
        // Upcoming and ongoing only (product owner, 2026-12-01): a search
        // never brings up an event that has ended.
        final events = eventsNotEnded(
          await _eventsRepo.loadEvents(
            query: query,
            countryCode: _country?.code,
            from: DateTime.now(),
          ),
        );
        return ExploreSearchResults(
          restaurants: const [],
          hotels: const [],
          events: events,
        );
      case ExploreSearchType.all:
        final restaurantsFuture = _restaurantRepo.search(
          query,
          countryCode: _country?.code,
        );
        final hotelsFuture = _hotelRepo.search(
          query,
          countryCode: _country?.code,
        );
        final eventsFuture = _eventsRepo
            .loadEvents(
              query: query,
              countryCode: _country?.code,
              from: DateTime.now(),
            )
            .then(eventsNotEnded);
        final vineyardsFuture = _matchingVineyards(query);
        final journeysFuture = _matchingJourneys(query);
        return ExploreSearchResults(
          restaurants: await restaurantsFuture,
          hotels: await hotelsFuture,
          events: await eventsFuture,
          vineyards: await vineyardsFuture,
          journeys: await journeysFuture,
        );
    }
  }

  void _onSearchTypeChanged(ExploreSearchType type) {
    _usage.track(AnalyticsEvent.exploreFilterApplied);
    if (type != ExploreSearchType.all) {
      sendExploreSignals([ExploreSignal('filter', 'search_type', type.name)]);
    }
    setState(() => _searchType = type);
    if (_canSearch) _runSearch();
  }

  void _onCountryChanged(VenueCountry? country) {
    _usage.track(AnalyticsEvent.exploreFilterApplied);
    if (country != null) {
      sendExploreSignals([ExploreSignal('filter', 'country', country.code)]);
    }
    setState(() => _country = country);
    if (_canSearch) _runSearch();
  }

  /// What the Filters pill counts: the dimensions its sheet sets for the
  /// current type.
  int get _sheetFilterCount => switch (_searchType) {
    ExploreSearchType.restaurants => RestaurantFilterChoice(
      award: _restaurantAward,
      priceBands: _priceBands,
      cuisineFamilies: _cuisineFamilies,
      selectionCategories: _selectionCategories,
    ).activeCount,
    ExploreSearchType.hotels => _hotelKeys == HotelKeysFilter.all ? 0 : 1,
    _ => 0,
  };

  Future<void> _openFilters() async {
    if (_searchType == ExploreSearchType.hotels) {
      final keys = await showHotelFilterSheet(context, committed: _hotelKeys);
      if (keys != null && keys != _hotelKeys) _onHotelKeysChanged(keys);
      return;
    }
    final families = await _cuisineFamiliesFuture;
    final kinds = await _selectionCategoriesFuture;
    if (!mounted) return;
    final choice = await showRestaurantFilterSheet(
      context,
      committed: RestaurantFilterChoice(
        award: _restaurantAward,
        priceBands: _priceBands,
        cuisineFamilies: _cuisineFamilies,
        selectionCategories: _selectionCategories,
      ),
      families: families,
      selectionCategories: kinds,
    );
    if (choice == null) return;
    _usage.track(AnalyticsEvent.exploreFilterApplied);
    sendExploreSignals([
      if (choice.award != _restaurantAward &&
          choice.award != RestaurantAwardFilter.all)
        ExploreSignal('filter', 'restaurant_award', choice.award.name),
      for (final slug in choice.cuisineFamilies.difference(_cuisineFamilies))
        ExploreSignal('filter', 'cuisine_family', slug),
    ]);
    setState(() {
      _restaurantAward = choice.award;
      _priceBands = choice.priceBands;
      _cuisineFamilies = choice.cuisineFamilies;
      _selectionCategories = choice.selectionCategories;
    });
    if (_canSearch) _runSearch();
  }

  void _onHotelKeysChanged(HotelKeysFilter filter) {
    _usage.track(AnalyticsEvent.exploreFilterApplied);
    if (filter != HotelKeysFilter.all) {
      sendExploreSignals([ExploreSignal('filter', 'hotel_keys', filter.name)]);
    }
    setState(() => _hotelKeys = filter);
    if (_canSearch) _runSearch();
  }

  // Search results and the discovery feed share these three openers.
  AnalyticsOpenSource get _openSource =>
      _isSearching ? AnalyticsOpenSource.search : AnalyticsOpenSource.explore;

  void _openRestaurant(Restaurant restaurant) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => RestaurantDetailScreen(
        restaurant: restaurant,
        openSource: _openSource,
      ),
    ),
  );

  void _openHotel(Hotel hotel) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => HotelDetailScreen(hotel: hotel, openSource: _openSource),
    ),
  );

  void _openEvent(Event event) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => EventDetailScreen(
        eventId: event.id,
        sourceSurface: AnalyticsSourceSurface.discover,
        openSource: _openSource,
      ),
    ),
  );

  void _openVenue(PassportVenue venue) => switch (venue) {
    RestaurantVenue(:final restaurant) => _openRestaurant(restaurant),
    HotelVenue(:final hotel) => _openHotel(hotel),
  };

  void _openFriendProfile(Friendship friend) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => FriendProfileScreen(userId: friend.friendId),
    ),
  );

  void _openFriendVisit(FriendVisitItem item) =>
      openVisitDetail(context, FriendVenueVisit(item.venue, item.visit));

  void _openEventsScreen() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const EventsScreen()),
  );

  // Navigation Step 1: a permanent entry point into the already-built
  // GuidesScreen (Michelin/World's 50 Best/Gault&Millau) — previously
  // reachable only via a temporary, uncommitted device-review harness. This
  // is deliberately just a route push to the EXISTING screen, not a second
  // Guides landing page rendered inline here.
  //
  // Navigation & Information Architecture V2 §3 — labeled "Collections" in
  // the UI now (Mantelier should not read as a UI wrapper around
  // Michelin/World's 50 Best/Gault&Millau), routing to the exact same,
  // completely unmodified GuidesScreen — the smallest safe migration
  // toward Collections this phase calls for. A future Collections-specific
  // screen (Mantelier's own curated selections, alongside these
  // externally-sourced guides) is explicitly deferred, not built here.
  void _openGuides() {
    trackScreenOpened(AnalyticsScreen.guides);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const GuidesScreen()),
    );
  }

  // Private Chefs Step 2: a second compact, permanent navigation row,
  // directly mirroring "Browse the Guides" — a distinct destination
  // (PrivateChefsScreen), never a Guide masquerading as one, never chef
  // results folded into the main restaurant/hotel/event search below.
  void _openPrivateChefs() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const PrivateChefsScreen()),
  );

  void _openJourneys() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const JourneysScreen()),
  );

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.deepGreen,
      child: CustomScrollView(
        slivers: [
          const SliverToBoxAdapter(child: _ExploreHeader()),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: CsSpacing.pageHorizontal,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: CsSearchField(
                      controller: _searchCtrl,
                      focusNode: _searchFocus,
                      hintText: 'Search places, cities & events',
                      onChanged: _onQueryChanged,
                    ),
                  ),
                  if (_isSearching)
                    Padding(
                      padding: const EdgeInsets.only(left: CsSpacing.sm),
                      child: TextButton(
                        onPressed: _cancelSearch,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.textOnDark,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        child: Text(
                          'Cancel',
                          style: CsTypography.bodyMedium.copyWith(
                            color: AppColors.textOnDark,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (_isSearching) ..._searchSlivers() else ..._discoverySlivers(),
        ],
      ),
    );
  }

  List<Widget> _discoverySlivers() => [
    // The concierge card that sat here (2026-12-04) is gone for now: the
    // product owner, 2026-12-16, "in de volgende build de concierge alleen
    // terugvinden bij settings. Deze werkt nog niet goed genoeg." It is
    // reached from Settings > Concierge preview until it is ready.
    // A compact, permanent navigation row into Guides — sits above the
    // heavier editorial sections (What's On/Worth the Journey/Stay a
    // Little Longer) so it reads as quick access to a reference catalogue,
    // not as another curated content section competing with them.
    SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          CsSpacing.pageHorizontal,
          CsSpacing.lg,
          CsSpacing.pageHorizontal,
          0,
        ),
        child: Column(
          children: [
            GuideDestinationRow(
              label: 'Collections',
              descriptor:
                  "Our Selection, Michelin, World's 50 Best & Gault&Millau.",
              onTap: _openGuides,
              surface: CsSurface.dark,
            ),
            GuideDestinationRow(
              label: 'Private Chefs',
              descriptor: 'Exceptional chefs, selected for private dining.',
              onTap: _openPrivateChefs,
              surface: CsSurface.dark,
            ),
            GuideDestinationRow(
              label: 'Trains & Ships',
              descriptor: 'Luxury trains and small ships, worth the journey.',
              onTap: _openJourneys,
              surface: CsSurface.dark,
            ),
            // Wine Estates moved into Collections, under The World's 50
            // Best as Vineyards (product owner, 2026-11-20): every estate
            // comes from that list. Explore search still finds them.
          ],
        ),
      ),
    ),
    SliverToBoxAdapter(
      child: FutureBuilder<List<Event>>(
        future: _discoveryEventsFuture,
        builder: (context, snap) => WhatsOnSection(
          featuredEvent: selectFeaturedEvent(snap.data ?? const []),
          wineEventIds: _wineEventIds,
          onTapEvent: _openEvent,
          onViewAll: _openEventsScreen,
        ),
      ),
    ),
    // The rest of the feed in four rows (product owner, 2026-12-02:
    // "Yes, cut to five" with What's on): see explore_feed.dart. One
    // FutureBuilder, so the rows appear together and a venue is shown in
    // one row only.
    SliverToBoxAdapter(
      child: FutureBuilder<ExploreFeed>(
        future: _feedFuture,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            // One quiet mark while the rows load together, so the page
            // doesn't seem to end under What's on.
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: CsSpacing.hero),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    color: AppColors.secondaryOnDark,
                    strokeWidth: 1.5,
                  ),
                ),
              ),
            );
          }
          final feed = snap.data ?? ExploreFeed.empty;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExploreCardRow(
                title: 'For you',
                subtitle: 'Restaurants and hotels worth the journey.',
                items: feed.forYou,
                onTap: _openFeedItem,
              ),
              ExploreCardRow(
                title: 'From your friends',
                subtitle: 'Where they have been and what they loved.',
                items: feed.friends,
                onTap: _openFeedItem,
                footer: TasteMatchesLine(
                  matches: feed.tasteMatches,
                  onTapFriend: (x) {
                    trackFeatureUsed(AnalyticsEvent.exploreTasteFriendOpened);
                    _openFriendProfile(x);
                  },
                ),
              ),
              ExploreMembersList(items: feed.members, onTap: _openFeedItem),
              ExploreCardRow(
                title: 'New at Mantelier',
                subtitle: 'Just added to our Selection and the app.',
                items: feed.fresh,
                compact: true,
                onTap: _openFeedItem,
                // Product owner, 2026-11-30: "Missing a venue, let us
                // know" after the last card.
                onMissingVenue: () =>
                    showReportMissingListingSheet(context, initialQuery: ''),
              ),
            ],
          );
        },
      ),
    ),
    SliverToBoxAdapter(child: SizedBox(height: floatingNavClearance(context))),
  ];

  List<Widget> _searchSlivers() {
    final results = _searchResults;

    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            CsSpacing.pageHorizontal,
            CsSpacing.base,
            CsSpacing.pageHorizontal,
            0,
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final type in ExploreSearchType.values) ...[
                  if (type != ExploreSearchType.values.first)
                    const SizedBox(width: CsSpacing.sm),
                  CsFilterChip(
                    label: type.label,
                    selected: _searchType == type,
                    onTap: () => _onSearchTypeChanged(type),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            CsSpacing.pageHorizontal,
            CsSpacing.sm,
            CsSpacing.pageHorizontal,
            0,
          ),
          child:
              FutureBuilder<
                (List<VenueCountry>, List<VenueCountry>, List<VenueCountry>)
              >(
                future: _countriesFuture,
                builder: (context, snap) {
                  final (restaurantCountries, hotelCountries, eventCountries) =
                      snap.data ??
                      (
                        const <VenueCountry>[],
                        const <VenueCountry>[],
                        const <VenueCountry>[],
                      );
                  final countries = switch (_searchType) {
                    ExploreSearchType.restaurants => restaurantCountries,
                    ExploreSearchType.hotels => hotelCountries,
                    ExploreSearchType.events => eventCountries,
                    ExploreSearchType.estates => _vineyardCountries,
                    ExploreSearchType.trains => journeyCountries(
                      _journeysLoaded,
                      JourneyKind.train,
                    ),
                    ExploreSearchType.ships => journeyCountries(
                      _journeysLoaded,
                      JourneyKind.ship,
                    ),
                    ExploreSearchType.all => mergeVenueCountries([
                      restaurantCountries,
                      hotelCountries,
                      eventCountries,
                    ]),
                  };
                  final countryControl = CountryFilterControl(
                    selected: _country,
                    countries: countries,
                    onChanged: _onCountryChanged,
                    surface: CsSurface.dark,
                  );
                  // Country, then one Filters pill for everything that
                  // refines further (2026-12-02): restaurants' award,
                  // price and cuisine, hotels' Keys. Never a chip row.
                  final hasSheet =
                      _searchType == ExploreSearchType.restaurants ||
                      _searchType == ExploreSearchType.hotels;
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: CsSpacing.sm,
                      runSpacing: CsSpacing.sm,
                      children: [
                        countryControl,
                        if (hasSheet)
                          ExploreFiltersPill(
                            activeCount: _sheetFilterCount,
                            onTap: _openFilters,
                          ),
                      ],
                    ),
                  );
                },
              ),
        ),
      ),
      if (results != null)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              CsSpacing.pageHorizontal,
              CsSpacing.base,
              CsSpacing.pageHorizontal,
              CsSpacing.sm,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  results.totalCount == 1
                      ? '1 result'
                      : '${results.totalCount} results',
                  style: CsTypography.eyebrow.copyWith(
                    color: AppColors.secondaryOnDark,
                  ),
                ),
                if (_searching) ...[
                  const SizedBox(width: CsSpacing.sm),
                  const SizedBox(
                    width: 10,
                    height: 10,
                    child: CircularProgressIndicator(
                      color: AppColors.secondaryOnDark,
                      strokeWidth: 1.2,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      if (!_canSearch)
        const SliverToBoxAdapter(child: ExploreSearchHint())
      else if (_searchError && results == null)
        SliverFillRemaining(
          // hasScrollBody: false — these three branches all render a
          // fixed-height, non-scrolling widget (empty state / error state
          // / a small spinner), never a scrollable body. With the default
          // `true`, the sliver forces its child into a *tight* box equal
          // to whatever viewport height remains after the header/search
          // field/filter rows above — and that remaining height shrinks
          // whenever the keyboard is open (the ancestor Scaffold's
          // default resizeToAvoidBottomInset already subtracts the
          // keyboard height from the body). A tight box smaller than the
          // empty/error state's own content threw a RenderFlex bottom
          // overflow. `false` instead fills the remaining space when
          // there's room (identical look to before) and gracefully
          // defers to the child's own larger size when there isn't,
          // which — because this sliver lives inside the screen's own
          // CustomScrollView — simply makes the whole search view
          // scrollable instead of overflowing. Applies identically to
          // every search type (All/Restaurants/Hotels/Events); nothing
          // here is mode-specific.
          hasScrollBody: false,
          child: ExploreSearchErrorState(onRetry: _runSearch),
        )
      else if (results == null)
        const SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: CircularProgressIndicator(
              color: AppColors.textOnDark,
              strokeWidth: 1.5,
            ),
          ),
        )
      else if (results.isEmpty)
        SliverFillRemaining(
          hasScrollBody: false,
          child: ExploreSearchEmptyState(searchTerm: _query),
        )
      else ...[
        SliverToBoxAdapter(
          child: ExploreSearchResultsView(
            results: results,
            limit: _shown,
            selectionIds: _selectionIds,
            onTapEvent: _openEvent,
          ),
        ),
        if (results.hasMoreThan(_shown))
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.only(bottom: floatingNavClearance(context)),
              child: Center(
                child: TextButton(
                  onPressed: () => setState(() => _shown += _resultStep),
                  child: Text(
                    'Show more',
                    style: CsTypography.bodyMedium.copyWith(
                      color: AppColors.textOnDark,
                      decoration: TextDecoration.underline,
                      decorationColor: AppColors.textOnDark.withValues(
                        alpha: 0.5,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ];
  }
}

// ── Editorial header ────────────────────────────────────────────────────

// Primary Tab Header Consistency Step 1: top padding is CsSpacing.lg,
// matching Wishlist's reference title position — was CsSpacing.sm, which
// started "EXPLORE" noticeably higher than the other primary tabs.
class _ExploreHeader extends StatelessWidget {
  const _ExploreHeader();

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        CsSpacing.pageHorizontal,
        CsSpacing.lg,
        CsSpacing.pageHorizontal,
        CsSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Discover',
            style: CsTypography.screenTitle.copyWith(color: AppColors.ivory),
          ),
          const SizedBox(height: CsSpacing.xs),
          Text(
            'Places worth travelling for.',
            style: CsTypography.body.copyWith(color: AppColors.secondaryOnDark),
          ),
        ],
      ),
    ),
  );
}
