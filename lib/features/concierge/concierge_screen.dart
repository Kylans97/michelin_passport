import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/analytics/analytics_properties.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/cs_header_drawing.dart';
import '../../core/widgets/cs_primary_button.dart';
import '../../core/widgets/star_row.dart';
import '../../core/widgets/venue_thumbnail.dart';
import '../../data/repositories/concierge_repository.dart';
import '../../data/repositories/planned_trips_repository.dart';
import '../../data/repositories/restaurant_repository.dart';
import '../../data/repositories/wishlist_repository.dart';
import '../../models/cuisine_family.dart';
import '../events/current_location_provider.dart';
import '../events/geolocator_current_location_provider.dart';
import '../restaurants/restaurant_detail_screen.dart';
import '../trips/widgets/city_picker_sheet.dart';
import '../../data/repositories/events_repository.dart';
import '../../models/event.dart';
import '../events/event_detail_screen.dart';
import 'concierge_models.dart';
import 'cuisine_glyph.dart';

/// The concierge (product owner, 2026-12-04: "a full screen discover just
/// asking a few questions with tappable options with different moods they
/// can press, like different kitchens they can select + location and that
/// we give a few restaurant options", and "it has to be super easy to work
/// and intuitive"). Plan: docs/Architecture/CONCIERGE_PLAN.md.
///
/// Four questions, one per screen, every one skippable, nothing typed
/// (what for, what to eat, where, when and for how many);
/// then three to five places with one reason each and a way to book on
/// the venue's own site. The answers stay at the top as chips; tapping
/// one goes back to that question without losing the rest. When nothing
/// fits, it says so and offers a wider search instead of padding the list.
class ConciergeScreen extends StatefulWidget {
  const ConciergeScreen({
    super.key,
    this.repository,
    this.loadCuisineFamilies,
    this.locationProvider,
    this.loadCities,
    this.upcomingTripCity,
    this.share,
    this.openUrl,
    this.now,
    this.loadEvents,
  });

  /// Test seams; each defaults to the real implementation.
  final ConciergeRepository? repository;
  final Future<List<CuisineFamily>> Function()? loadCuisineFamilies;
  final CurrentLocationProvider? locationProvider;
  final Future<List<CatalogueCity>> Function(String countryCode)? loadCities;
  final Future<ConciergePlace?> Function()? upcomingTripCity;
  final Future<void> Function(String text)? share;
  final Future<bool> Function(Uri uri)? openUrl;

  /// The clock, for "Tonight" and "This weekend". Tests pass one.
  final DateTime Function()? now;

  /// Events on the chosen day in the chosen place; defaults to the
  /// published events. Tests pass a stand-in.
  final Future<List<Event>> Function(ConciergeAnswers answers)? loadEvents;

  @override
  State<ConciergeScreen> createState() => _ConciergeScreenState();
}

enum _Step { mood, particular, cuisine, place, when, results }

const _countryNames = {
  'NL': 'the Netherlands',
  'BE': 'Belgium',
  'LU': 'Luxembourg',
  'FR': 'France',
  'ES': 'Spain',
  'PT': 'Portugal',
  'IT': 'Italy',
  'DE': 'Germany',
  'GB': 'the United Kingdom',
};

const _pageSize = 5;
const _poolSize = 10;

class _ConciergeScreenState extends State<ConciergeScreen> {
  late final ConciergeRepository _repo =
      widget.repository ?? ConciergeRepository(Supabase.instance.client);

  _Step _step = _Step.mood;
  ConciergeAnswers _answers = const ConciergeAnswers();

  late final Future<List<CuisineFamily>> _families =
      (widget.loadCuisineFamilies ??
              () => RestaurantRepository(
                Supabase.instance.client,
              ).getCuisineFamilyCatalogue())()
          .catchError((Object _) => const <CuisineFamily>[]);
  late final Future<String?> _homeCountry = _repo.homeCountryCode();
  late final Future<String?> _diet = _repo.dietaryPreference();
  late final Future<List<String>> _interests = _repo
      .cuisineInterests()
      .catchError((Object _) => const <String>[]);
  late final Future<ConciergeHabits> _habits = _repo.habits().catchError(
    (Object _) => ConciergeHabits.none,
  );

  /// The cuisines shown first this time; fixed once per visit so the
  /// grid does not reshuffle while the member chooses.
  List<String>? _shownCuisines;

  /// The families and the six to show first, worked out once per visit;
  /// a FutureBuilder needs the same future on every rebuild, or each tap
  /// would load the step again.
  late final Future<(List<CuisineFamily>, List<String>)> _cuisineStepData =
      _families.then((f) async => (f, await _cuisineChoices(f)));
  bool _allCuisines = false;
  final _cuisineText = TextEditingController();
  late final Future<ConciergePlace?> _trip =
      (widget.upcomingTripCity ?? _defaultTripCity)().catchError(
        (Object _) => null,
      );

  bool _locating = false;
  bool _loading = false;
  List<ConciergeSuggestion> _results = const [];

  /// Everything the concierge would choose for these answers, best first
  /// (up to ten); [_results] is the five on screen. "Not for me" shows the
  /// next five from here.
  List<ConciergeSuggestion> _pool = const [];
  int _round = 0;
  List<Event> _events = const [];
  String? _requestId;
  final Set<String> _saved = {};

  @override
  void initState() {
    super.initState();
    // Start the cuisine step's reads now, while the member is still on the
    // first question, so that step is ready when they get there.
    _cuisineStepData.ignore();
    // What the member usually asks: their usual moment and party are
    // where the When question starts.
    _habits.then((h) {
      if (!mounted) return;
      setState(() {
        _answers = _answers.copyWith(
          slot: h.usualSlot ?? _answers.slot,
          partySize: h.usualParty ?? _answers.partySize,
        );
      });
    });
  }

  @override
  void dispose() {
    _cuisineText.dispose();
    super.dispose();
  }

  static const _lastCuisinesKey = 'concierge_last_cuisines';

  /// Works out [_shownCuisines] once, from interests, habits and the six
  /// shown last time (kept on the device), and remembers this six.
  Future<List<String>> _cuisineChoices(List<CuisineFamily> families) async {
    if (_shownCuisines != null) return _shownCuisines!;
    // Never hold the step for long: without an answer in two seconds it
    // shows the changing six instead.
    const wait = Duration(seconds: 2);
    final interests = await _interests.timeout(
      wait,
      onTimeout: () => const <String>[],
    );
    final habits = await _habits.timeout(
      wait,
      onTimeout: () => ConciergeHabits.none,
    );
    var last = const <String>[];
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      last = prefs.getStringList(_lastCuisinesKey) ?? const [];
    } catch (_) {}
    final shown = conciergeCuisineChoices(
      allSlugs: [for (final f in families) f.slug],
      interests: interests,
      habitual: habits.cuisineFamilies,
      lastShown: last,
    );
    try {
      await prefs?.setStringList(_lastCuisinesKey, shown);
    } catch (_) {}
    return _shownCuisines = shown;
  }

  Future<ConciergePlace?> _defaultTripCity() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return null;
    final trips = await PlannedTripsRepository(
      Supabase.instance.client,
    ).loadTrips(userId);
    final now = DateTime.now();
    final soon =
        trips
            .where(
              (t) =>
                  !t.endDate.isBefore(DateTime(now.year, now.month, now.day)) &&
                  t.startDate.isBefore(now.add(const Duration(days: 60))),
            )
            .toList()
          ..sort((a, b) => a.startDate.compareTo(b.startDate));
    for (final trip in soon) {
      for (final d in trip.destinations) {
        if (d.cityId != null && (d.cityName?.isNotEmpty ?? false)) {
          return ConciergePlace.city(
            cityId: d.cityId!,
            label: d.cityName!,
            fromTrip: true,
          );
        }
      }
    }
    return null;
  }

  void _go(_Step step) => setState(() => _step = step);

  /// Back one question. "Something in particular" is a side step: an
  /// occasion goes straight to the cuisine, so back from there returns to
  /// whichever list the answer came from.
  void _back() => _go(switch (_step) {
    _Step.cuisine =>
      conciergeParticulars.contains(_answers.mood)
          ? _Step.particular
          : _Step.mood,
    _Step.particular => _Step.mood,
    _ => _Step.values[_step.index - 1],
  });

  Future<void> _search() async {
    setState(() {
      _step = _Step.results;
      _loading = true;
      _results = const [];
      _pool = const [];
      _round = 0;
      _events = const [];
      _requestId = null;
    });
    final asked = _answers;
    final eventsFuture = (widget.loadEvents ?? _defaultEvents)(
      asked,
    ).catchError((Object _) => const <Event>[]);
    List<ConciergeSuggestion> results;
    try {
      results = await _repo.suggest(asked, limit: _poolSize);
    } catch (_) {
      results = const [];
    }
    final events = await eventsFuture;
    if (!mounted) return;
    setState(() {
      _pool = results;
      _results = results.take(_pageSize).toList();
      _events = events;
      _loading = false;
    });
    _requestId = await _repo.logRequest(_answers, _results);
  }

  bool get _hasMore => _pool.length > (_round + 1) * _pageSize;

  /// "Not for me": the next five, logged as a new request that follows the
  /// one turned down, so what a member skips and what they take after it
  /// can be read together.
  Future<void> _notForMe() async {
    if (!_hasMore) return;
    HapticFeedback.selectionClick();
    final previous = _requestId;
    setState(() {
      _round++;
      _results = _pool.skip(_round * _pageSize).take(_pageSize).toList();
      _requestId = null;
    });
    _requestId = await _repo.logRequest(
      _answers,
      _results,
      followsRequestId: previous,
    );
  }

  /// Published events on the chosen day (or the next two weeks without
  /// one) in the chosen place: within the radius for "near me", the city
  /// for a city or trip, the country for a country. At most two.
  Future<List<Event>> _defaultEvents(ConciergeAnswers a) async {
    final now = widget.now?.call() ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final from = a.date ?? today;
    final to = a.date ?? today.add(const Duration(days: 14));
    final place = a.place;
    final events = await EventsRepository(
      Supabase.instance.client,
    ).loadEvents(from: from, to: to, countryCode: place.countryCode);
    return conciergeEventsFor(events, a).take(2).toList();
  }

  void _openEvent(Event e) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => EventDetailScreen(eventId: e.id)),
  );

  Future<void> _chooseNearMe() async {
    setState(() => _locating = true);
    final provider =
        widget.locationProvider ?? GeolocatorCurrentLocationProvider();
    final result = await provider.getCurrentLocation();
    if (!mounted) return;
    setState(() => _locating = false);
    if (result is CurrentLocationSuccess) {
      _answers = _answers.copyWith(
        place: ConciergePlace.near(
          latitude: result.coordinate.latitude,
          longitude: result.coordinate.longitude,
        ),
      );
      _go(_Step.when);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "We couldn't find your location. Choose a city instead.",
          ),
        ),
      );
    }
  }

  Future<void> _chooseCity(String countryCode) async {
    final loader =
        widget.loadCities ??
        (code) =>
            PlannedTripsRepository(Supabase.instance.client).loadCities(code);
    final choice = await showTripCityPicker(
      context,
      countryLabel: _countryNames[countryCode] ?? countryCode,
      cities: loader(countryCode),
    );
    if (choice == null || !mounted) return;
    final city = choice.city;
    _answers = _answers.copyWith(
      place: city == null
          ? ConciergePlace.country(
              countryCode: countryCode,
              label: 'Anywhere in ${_countryNames[countryCode] ?? countryCode}',
            )
          : ConciergePlace.city(cityId: city.id, label: city.name),
    );
    _go(_Step.when);
  }

  Future<void> _openBooking(ConciergeSuggestion s) async {
    final link = s.restaurant.bookingUrl ?? s.restaurant.websiteUrl;
    if (link == null) return;
    final uri = Uri.tryParse(link);
    if (uri == null) return;
    _repo.logOutcome(
      requestId: _requestId,
      suggestion: s,
      action: ConciergeAction.bookingOpened,
    );
    await (widget.openUrl ??
        (u) => launchUrl(u, mode: LaunchMode.externalApplication))(uri);
  }

  Future<void> _save(ConciergeSuggestion s) async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null || _saved.contains(s.restaurant.id)) return;
    HapticFeedback.selectionClick();
    setState(() => _saved.add(s.restaurant.id));
    _repo.logOutcome(
      requestId: _requestId,
      suggestion: s,
      action: ConciergeAction.saved,
    );
    try {
      await WishlistRepository(
        Supabase.instance.client,
      ).add(userId: userId, restaurantId: s.restaurant.id);
    } catch (_) {
      if (mounted) setState(() => _saved.remove(s.restaurant.id));
    }
  }

  void _open(ConciergeSuggestion s) {
    _repo.logOutcome(
      requestId: _requestId,
      suggestion: s,
      action: ConciergeAction.opened,
    );
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RestaurantDetailScreen(
          restaurant: s.restaurant,
          openSource: AnalyticsOpenSource.explore,
        ),
      ),
    );
  }

  Future<void> _shareResults() async {
    if (_results.isEmpty) return;
    final mood = _answers.mood;
    final where = _answers.place.kind == ConciergePlaceKind.anywhere
        ? ''
        : ' in ${_answers.place.label}';
    final header = mood == null
        ? 'A few places$where, from Mantelier:'
        : '${mood.label}$where, from Mantelier:';
    final lines = [
      header,
      for (final s in _results)
        '• ${s.restaurant.name}, ${s.restaurant.cityName}',
      '',
      'mantelier.app',
    ];
    _repo.logShared(_requestId, _results);
    final text = lines.join('\n');
    if (widget.share != null) {
      await widget.share!(text);
    } else {
      await SharePlus.instance.share(ShareParams(text: text));
    }
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: Scaffold(
      backgroundColor: AppColors.deepGreen,
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(
              canGoBack: _step != _Step.mood,
              onBack: _back,
              onClose: () => Navigator.of(context).maybePop(),
              onShare: _step == _Step.results && _results.isNotEmpty
                  ? _shareResults
                  : null,
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: KeyedSubtree(key: ValueKey(_step), child: _body()),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _body() => switch (_step) {
    _Step.mood => _MoodStep(
      selected: _answers.mood,
      onPick: (mood) {
        _answers = _answers.copyWith(mood: () => mood);
        _go(_Step.cuisine);
      },
      onParticular: () => _go(_Step.particular),
    ),
    _Step.particular => _ParticularStep(
      selected: _answers.mood,
      onPick: (mood) {
        _answers = _answers.copyWith(mood: () => mood);
        _go(_Step.cuisine);
      },
    ),
    _Step.cuisine => FutureBuilder<(List<CuisineFamily>, List<String>)>(
      future: _cuisineStepData,
      builder: (context, snap) => _CuisineStep(
        families: snap.data?.$1 ?? const [],
        shown: snap.data?.$2 ?? const [],
        showAll: _allCuisines,
        onShowAll: () => setState(() => _allCuisines = true),
        loading: snap.connectionState != ConnectionState.done,
        selected: _answers.cuisineFamilies,
        text: _cuisineText,
        onChanged: (set) =>
            setState(() => _answers = _answers.copyWith(cuisineFamilies: set)),
        onDone: () {
          final typed = _cuisineText.text.trim();
          final families = snap.data?.$1 ?? const <CuisineFamily>[];
          final matched = conciergeMatchCuisines(typed, {
            for (final f in families) f.slug: f.name,
          });
          _answers = _answers.copyWith(
            cuisineFamilies: {..._answers.cuisineFamilies, ...matched},
            cuisineText: () => typed.isEmpty
                ? null
                : typed.substring(0, typed.length.clamp(0, 80)),
          );
          _go(_Step.place);
        },
      ),
    ),
    _Step.place => FutureBuilder<List<Object?>>(
      future: Future.wait<Object?>([_trip, _homeCountry, _diet, _habits]),
      builder: (context, snap) {
        final trip = snap.data?[0] as ConciergePlace?;
        final home = snap.data?[1] as String?;
        final diet = snap.data?[2] as String?;
        final usual = (snap.data?[3] as ConciergeHabits?)?.usualCity;
        return _PlaceStep(
          usual: usual != null && usual.cityId != trip?.cityId ? usual : null,
          onUsual: usual == null
              ? null
              : () {
                  _answers = _answers.copyWith(place: usual);
                  _go(_Step.when);
                },
          trip: trip,
          homeCountry: home,
          homeCountryLabel: home == null ? null : _countryNames[home],
          diet: diet,
          dietIgnored: _answers.vegetarian == false && _answers.vegan == false,
          locating: _locating,
          onNearMe: _chooseNearMe,
          onTrip: trip == null
              ? null
              : () {
                  _answers = _answers.copyWith(place: trip);
                  _go(_Step.when);
                },
          onHomeCountry: home == null
              ? null
              : () {
                  _answers = _answers.copyWith(
                    place: ConciergePlace.country(
                      countryCode: home,
                      label: 'Anywhere in ${_countryNames[home] ?? home}',
                    ),
                  );
                  _go(_Step.when);
                },
          onChooseCity: () => _chooseCity(home ?? 'NL'),
          onAnywhere: () {
            _answers = _answers.copyWith(
              place: const ConciergePlace.anywhere(),
            );
            _go(_Step.when);
          },
          onToggleDiet: () => setState(() {
            final ignoring =
                _answers.vegetarian == false && _answers.vegan == false;
            _answers = ignoring
                ? _answers.copyWith(vegetarian: () => null, vegan: () => null)
                : _answers.copyWith(
                    vegetarian: () => false,
                    vegan: () => false,
                  );
          }),
        );
      },
    ),
    _Step.when => _WhenStep(
      answers: _answers,
      now: widget.now?.call() ?? DateTime.now(),
      onSlot: (slot) =>
          setState(() => _answers = _answers.copyWith(slot: slot)),
      onParty: (n) =>
          setState(() => _answers = _answers.copyWith(partySize: n)),
      onDay: (day) {
        _answers = _answers.copyWith(date: () => day);
        _search();
      },
      onPickDate: () async {
        final now = widget.now?.call() ?? DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final picked = await showDatePicker(
          context: context,
          initialDate: today,
          firstDate: today,
          lastDate: today.add(const Duration(days: 365)),
        );
        if (picked == null || !mounted) return;
        _answers = _answers.copyWith(date: () => picked);
        _search();
      },
    ),
    _Step.results => _ResultsStep(
      answers: _answers,
      now: widget.now?.call() ?? DateTime.now(),
      events: _events,
      onOpenEvent: _openEvent,
      loading: _loading,
      results: _results,
      round: _round,
      hasMore: _hasMore,
      onNotForMe: _notForMe,
      onStartAgain: () => _go(_Step.mood),
      saved: _saved,
      onEdit: _go,
      onOpen: _open,
      onBook: _openBooking,
      onSave: _save,
      onWiden: () {
        if (_answers.mood != null) {
          _answers = _answers.copyWith(mood: () => null);
        } else if (_answers.cuisineFamilies.isNotEmpty) {
          _answers = _answers.copyWith(cuisineFamilies: const {});
        } else {
          _answers = _answers.copyWith(place: const ConciergePlace.anywhere());
        }
        _search();
      },
    ),
  };
}

// ── Top bar ────────────────────────────────────────────────────────────

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.canGoBack,
    required this.onBack,
    required this.onClose,
    this.onShare,
  });

  final bool canGoBack;
  final VoidCallback onBack;
  final VoidCallback onClose;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 52,
    child: Row(
      children: [
        if (canGoBack)
          IconButton(
            tooltip: 'Back',
            onPressed: onBack,
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 18,
              color: AppColors.textOnDark,
            ),
          )
        else
          const SizedBox(width: 48),
        const Spacer(),
        if (onShare != null)
          IconButton(
            tooltip: 'Share these places',
            onPressed: onShare,
            icon: const Icon(
              Icons.ios_share_rounded,
              size: 20,
              color: AppColors.textOnDark,
            ),
          ),
        IconButton(
          tooltip: 'Close',
          onPressed: onClose,
          icon: const Icon(
            Icons.close_rounded,
            size: 22,
            color: AppColors.textOnDark,
          ),
        ),
      ],
    ),
  );
}

class _Question extends StatelessWidget {
  const _Question({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      CsSpacing.pageHorizontal,
      CsSpacing.sm,
      CsSpacing.pageHorizontal,
      CsSpacing.lg,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: CsTypography.screenTitle.copyWith(color: AppColors.ivory),
        ),
      ],
    ),
  );
}

// ── 1 · Mood ───────────────────────────────────────────────────────────

class _MoodStep extends StatelessWidget {
  const _MoodStep({
    required this.selected,
    required this.onPick,
    required this.onParticular,
  });
  final ConciergeMood? selected;
  final ValueChanged<ConciergeMood?> onPick;
  final VoidCallback onParticular;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.only(bottom: CsSpacing.xl),
    children: [
      const _Question(title: "What's the occasion?"),
      Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: CsSpacing.pageHorizontal,
        ),
        child: LayoutBuilder(
          builder: (context, c) {
            final w = (c.maxWidth - CsSpacing.md) / 2;
            return Wrap(
              spacing: CsSpacing.md,
              runSpacing: CsSpacing.md,
              children: [
                for (final m in conciergeOccasions)
                  SizedBox(
                    width: w,
                    child: _MoodTile(
                      mood: m,
                      selected: selected == m,
                      onTap: () => onPick(m),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
      const SizedBox(height: CsSpacing.lg),
      _ListRow(
        label: 'Something in particular',
        selected: conciergeParticulars.contains(selected),
        onTap: onParticular,
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            CsSpacing.pageHorizontal - CsSpacing.sm,
            CsSpacing.base,
            CsSpacing.pageHorizontal,
            0,
          ),
          child: TextButton(
            onPressed: () => onPick(null),
            child: Text(
              'Surprise me',
              style: CsTypography.bodyMedium.copyWith(
                color: AppColors.ivory,
                decoration: TextDecoration.underline,
                decorationColor: AppColors.ivory,
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

/// The second, optional list: a feeling or a kind of place. Rows, as every
/// list of names in the app is (DESIGN.md, Layout).
class _ParticularStep extends StatelessWidget {
  const _ParticularStep({required this.selected, required this.onPick});
  final ConciergeMood? selected;
  final ValueChanged<ConciergeMood> onPick;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.only(bottom: CsSpacing.xl),
    children: [
      const _Question(title: 'Something in particular?'),
      for (final m in conciergeParticulars)
        _ListRow(
          label: m.label,
          selected: selected == m,
          onTap: () => onPick(m),
        ),
    ],
  );
}

/// A name in Spectral, a hairline under it, a quiet chevron.
class _ListRow extends StatelessWidget {
  const _ListRow({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(
          horizontal: CsSpacing.pageHorizontal,
        ),
        padding: const EdgeInsets.symmetric(vertical: CsSpacing.base),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.hairlineOnGreen)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: CsTypography.placeTitle.copyWith(
                  color: selected
                      ? AppColors.terracottaOnDark
                      : AppColors.textOnDark,
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.secondaryOnDark,
            ),
          ],
        ),
      ),
    ),
  );
}

/// The photograph behind each occasion (assets/concierge/CREDITS.md).
const occasionPhotos = <ConciergeMood, String>{
  ConciergeMood.celebrate: 'assets/concierge/celebrate.jpg',
  ConciergeMood.dateNight: 'assets/concierge/date_night.jpg',
  ConciergeMood.withFriends: 'assets/concierge/with_friends.jpg',
  ConciergeMood.businessLunch: 'assets/concierge/business_lunch.jpg',
  ConciergeMood.longLunch: 'assets/concierge/long_lunch.jpg',
  ConciergeMood.easyWeeknight: 'assets/concierge/easy_weeknight.jpg',
};

/// An occasion: a photograph that fits it, the name over a soft fade at
/// the foot (DESIGN.md, editorial image card), nothing under it.
class _MoodTile extends StatelessWidget {
  const _MoodTile({
    required this.mood,
    required this.selected,
    required this.onTap,
  });
  final ConciergeMood mood;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    final photo = occasionPhotos[mood];
    return Semantics(
      button: true,
      selected: selected,
      label: mood.label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: radius,
          child: SizedBox(
            height: 132,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (photo != null)
                  Image.asset(
                    photo,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        const ColoredBox(color: AppColors.darkGreen),
                  )
                else
                  const ColoredBox(color: AppColors.darkGreen),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x000E241F), Color(0xD90E241F)],
                      stops: [0.35, 1],
                    ),
                  ),
                ),
                Positioned(
                  left: CsSpacing.md,
                  right: CsSpacing.md,
                  bottom: CsSpacing.md,
                  child: Text(
                    mood.label,
                    style: CsTypography.placeTitle.copyWith(
                      color: AppColors.textOnDark,
                    ),
                  ),
                ),
                if (selected)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: radius,
                      border: Border.all(color: AppColors.ivory, width: 2),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── 2 · Cuisine ────────────────────────────────────────────────────────

class _CuisineStep extends StatelessWidget {
  const _CuisineStep({
    required this.families,
    required this.shown,
    required this.showAll,
    required this.onShowAll,
    required this.loading,
    required this.selected,
    required this.text,
    required this.onChanged,
    required this.onDone,
  });

  final List<CuisineFamily> families;

  /// The slugs shown first: interests, habits, or a changing six.
  final List<String> shown;
  final bool showAll;
  final VoidCallback onShowAll;
  final bool loading;
  final Set<String> selected;
  final TextEditingController text;
  final ValueChanged<Set<String>> onChanged;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final bySlug = {for (final f in families) f.slug: f};
    final first = [
      for (final s in shown)
        if (bySlug[s] != null) bySlug[s]!,
    ];
    // A family chosen earlier stays in view even if it was not shown first.
    final chosenElsewhere = [
      for (final f in families)
        if (selected.contains(f.slug) && !shown.contains(f.slug)) f,
    ];
    final rest = [
      for (final f in families)
        if (!shown.contains(f.slug) && !selected.contains(f.slug)) f,
    ];
    final visible = [...first, ...chosenElsewhere, if (showAll) ...rest];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Question(title: 'What would you like to eat?'),
        Expanded(
          child: loading
              ? const Center(
                  child: CircularProgressIndicator(color: AppColors.ivory),
                )
              : ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: CsSpacing.pageHorizontal,
                  ),
                  children: [
                    LayoutBuilder(
                      builder: (context, c) {
                        final w = (c.maxWidth - CsSpacing.md * 2) / 3;
                        return Wrap(
                          spacing: CsSpacing.md,
                          runSpacing: CsSpacing.md,
                          children: [
                            for (final f in visible)
                              SizedBox(
                                width: w,
                                child: _CuisineTile(
                                  family: f,
                                  selected: selected.contains(f.slug),
                                  onTap: () {
                                    final next = {...selected};
                                    next.contains(f.slug)
                                        ? next.remove(f.slug)
                                        : next.add(f.slug);
                                    onChanged(next);
                                  },
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    if (!showAll && rest.isNotEmpty)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: onShowAll,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              vertical: CsSpacing.base,
                            ),
                          ),
                          child: Text(
                            'All cuisines',
                            style: CsTypography.bodyMedium.copyWith(
                              color: AppColors.ivory,
                              decoration: TextDecoration.underline,
                              decorationColor: AppColors.ivory,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: CsSpacing.base),
                    TextField(
                      controller: text,
                      maxLength: 80,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => onDone(),
                      style: CsTypography.body.copyWith(
                        color: AppColors.textOnDark,
                      ),
                      cursorColor: AppColors.ivory,
                      decoration: InputDecoration(
                        hintText: 'Something else',
                        hintStyle: CsTypography.body.copyWith(
                          color: AppColors.secondaryOnDark,
                        ),
                        counterText: '',
                        filled: true,
                        fillColor: AppColors.darkGreen,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: CsSpacing.base,
                          vertical: CsSpacing.md,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: AppColors.hairlineOnGreen,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.ivory),
                        ),
                      ),
                    ),
                    const SizedBox(height: CsSpacing.base),
                  ],
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            CsSpacing.pageHorizontal,
            CsSpacing.sm,
            CsSpacing.pageHorizontal,
            CsSpacing.base,
          ),
          child: ListenableBuilder(
            listenable: text,
            builder: (context, _) =>
                selected.isEmpty && text.text.trim().isEmpty
                ? CsPrimaryButton(label: 'Anything', onTap: onDone)
                : CsPrimaryButton(label: 'Continue', onTap: onDone),
          ),
        ),
      ],
    );
  }
}

/// One cuisine: its drawing over its name, a quiet tile; chosen, an ivory
/// edge.
class _CuisineTile extends StatelessWidget {
  const _CuisineTile({
    required this.family,
    required this.selected,
    required this.onTap,
  });
  final CuisineFamily family;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: family.name,
    excludeSemantics: true,
    child: Material(
      color: AppColors.darkGreen,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 112,
          padding: const EdgeInsets.all(CsSpacing.sm),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.ivory : AppColors.hairlineOnGreen,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CuisineGlyph(slug: family.slug, size: 44),
              const SizedBox(height: CsSpacing.sm),
              Text(
                family.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: CsTypography.metadata.copyWith(
                  color: AppColors.textOnDark,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(
          horizontal: CsSpacing.base,
          vertical: CsSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.ivory : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppColors.ivory : AppColors.hairlineOnGreen,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: CsTypography.bodyMedium.copyWith(
                color: selected ? AppColors.deepGreen : AppColors.ivory,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// ── 3 · Place ──────────────────────────────────────────────────────────

class _PlaceStep extends StatelessWidget {
  const _PlaceStep({
    this.usual,
    this.onUsual,
    required this.trip,
    required this.homeCountry,
    required this.homeCountryLabel,
    required this.diet,
    required this.dietIgnored,
    required this.locating,
    required this.onNearMe,
    required this.onTrip,
    required this.onHomeCountry,
    required this.onChooseCity,
    required this.onAnywhere,
    required this.onToggleDiet,
  });

  /// The city the member asks about most, shown first.
  final ConciergePlace? usual;
  final VoidCallback? onUsual;
  final ConciergePlace? trip;
  final String? homeCountry;
  final String? homeCountryLabel;
  final String? diet;
  final bool dietIgnored;
  final bool locating;
  final VoidCallback onNearMe;
  final VoidCallback? onTrip;
  final VoidCallback? onHomeCountry;
  final VoidCallback onChooseCity;
  final VoidCallback onAnywhere;
  final VoidCallback onToggleDiet;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.only(bottom: CsSpacing.xl),
    children: [
      const _Question(title: 'Where?'),
      if (usual != null && onUsual != null)
        _Option(
          icon: Icons.history_rounded,
          label: usual!.label,
          onTap: onUsual,
        ),
      _Option(
        icon: Icons.near_me_outlined,
        label: locating ? 'Finding you…' : 'Near me',
        onTap: locating ? null : onNearMe,
      ),
      if (trip != null && onTrip != null)
        _Option(
          icon: Icons.luggage_outlined,
          label: 'Your trip to ${trip!.label}',
          onTap: onTrip,
        ),
      _Option(
        icon: Icons.location_city_outlined,
        label: 'Choose a city',
        onTap: onChooseCity,
      ),
      if (onHomeCountry != null)
        _Option(
          icon: Icons.map_outlined,
          label: 'Anywhere in ${homeCountryLabel ?? homeCountry}',
          onTap: onHomeCountry,
        ),
      _Option(icon: Icons.public_rounded, label: 'Anywhere', onTap: onAnywhere),
      if (diet != null) ...[
        const SizedBox(height: CsSpacing.lg),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: CsSpacing.pageHorizontal,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  dietIgnored
                      ? 'Showing every place, not only ${diet == 'vegan' ? 'vegan' : 'vegetarian'} menus.'
                      : 'Only places with a ${diet == 'vegan' ? 'vegan' : 'vegetarian'} menu, from your profile.',
                  style: CsTypography.metadata.copyWith(
                    color: AppColors.secondaryOnDark,
                  ),
                ),
              ),
              TextButton(
                onPressed: onToggleDiet,
                child: Text(
                  dietIgnored ? 'Use my preference' : 'Show everything',
                  style: CsTypography.metadata.copyWith(color: AppColors.ivory),
                ),
              ),
            ],
          ),
        ),
      ],
    ],
  );
}

class _Option extends StatelessWidget {
  const _Option({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      CsSpacing.pageHorizontal,
      0,
      CsSpacing.pageHorizontal,
      CsSpacing.md,
    ),
    child: Material(
      color: AppColors.darkGreen,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: CsSpacing.base),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.hairlineOnGreen),
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: AppColors.ivory),
              const SizedBox(width: CsSpacing.md),
              Expanded(
                child: Text(
                  label,
                  style: CsTypography.bodyMedium.copyWith(
                    color: AppColors.ivory,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.secondaryOnDark,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

// ── 4 · When ───────────────────────────────────────────────────────────

/// The day, the moment and how many. A day is tapped, the moment and the
/// party sit above it with sensible defaults (dinner, two), so the usual
/// answer stays one tap. "Any day" checks no hours at all.
class _WhenStep extends StatelessWidget {
  const _WhenStep({
    required this.answers,
    required this.now,
    required this.onSlot,
    required this.onParty,
    required this.onDay,
    required this.onPickDate,
  });

  final ConciergeAnswers answers;
  final DateTime now;
  final ValueChanged<ConciergeSlot> onSlot;
  final ValueChanged<int> onParty;
  final ValueChanged<DateTime?> onDay;
  final VoidCallback onPickDate;

  static const parties = [
    (1, '1'),
    (2, '2'),
    (4, '3–4'),
    (8, '5–8'),
    (12, 'More'),
  ];

  @override
  Widget build(BuildContext context) {
    final today = DateTime(now.year, now.month, now.day);
    // Saturday of this week; today when it is Saturday, next when Sunday.
    final toSaturday = (DateTime.saturday - today.weekday) % 7;
    final saturday = today.add(Duration(days: toSaturday));
    final lunch = answers.slot == ConciergeSlot.lunch;
    return ListView(
      padding: const EdgeInsets.only(bottom: CsSpacing.xl),
      children: [
        const _Question(title: 'When?'),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: CsSpacing.pageHorizontal,
          ),
          child: Wrap(
            spacing: CsSpacing.sm,
            runSpacing: CsSpacing.sm,
            children: [
              for (final slot in ConciergeSlot.values)
                _Chip(
                  label: slot.label,
                  selected: answers.slot == slot,
                  onTap: () => onSlot(slot),
                ),
            ],
          ),
        ),
        const SizedBox(height: CsSpacing.md),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: CsSpacing.pageHorizontal,
          ),
          child: Wrap(
            spacing: CsSpacing.sm,
            runSpacing: CsSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'People',
                style: CsTypography.body.copyWith(
                  color: AppColors.secondaryOnDark,
                ),
              ),
              for (final (n, label) in parties)
                _Chip(
                  label: label,
                  selected: answers.partySize == n,
                  onTap: () => onParty(n),
                ),
            ],
          ),
        ),
        const SizedBox(height: CsSpacing.lg),
        _Option(
          icon: Icons.nights_stay_outlined,
          label: lunch ? 'Today' : 'Tonight',
          onTap: () => onDay(today),
        ),
        _Option(
          icon: Icons.wb_twilight_outlined,
          label: 'Tomorrow',
          onTap: () => onDay(today.add(const Duration(days: 1))),
        ),
        if (toSaturday > 1)
          _Option(
            icon: Icons.weekend_outlined,
            label: 'Saturday',
            onTap: () => onDay(saturday),
          ),
        _Option(
          icon: Icons.calendar_month_outlined,
          label: 'Choose a date',
          onTap: onPickDate,
        ),
        _Option(
          icon: Icons.all_inclusive_rounded,
          label: 'Any day',
          onTap: () => onDay(null),
        ),
      ],
    );
  }
}

/// "Tonight", "Tomorrow", "Saturday 12 Dec" or "Any day", for the chip.
String conciergeDayLabel(ConciergeAnswers a, DateTime now) {
  final d = a.date;
  if (d == null) return 'Any day';
  final today = DateTime(now.year, now.month, now.day);
  final diff = DateTime(d.year, d.month, d.day).difference(today).inDays;
  final lunch = a.slot == ConciergeSlot.lunch;
  final day = switch (diff) {
    0 => lunch ? 'Today, lunch' : 'Tonight',
    1 => lunch ? 'Tomorrow, lunch' : 'Tomorrow',
    _ =>
      '${_dayNames[d.weekday - 1]} ${d.day} ${_monthNames[d.month - 1]}'
          '${lunch ? ', lunch' : ''}',
  };
  return a.partySize == 2
      ? day
      : '$day · ${a.partySize >= 12 ? '12+' : a.partySize}';
}

const _dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _monthNames = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

// ── Results ────────────────────────────────────────────────────────────

class _ResultsStep extends StatelessWidget {
  const _ResultsStep({
    required this.answers,
    required this.now,
    required this.events,
    required this.onOpenEvent,
    required this.loading,
    required this.results,
    required this.round,
    required this.hasMore,
    required this.onNotForMe,
    required this.onStartAgain,
    required this.saved,
    required this.onEdit,
    required this.onOpen,
    required this.onBook,
    required this.onSave,
    required this.onWiden,
  });

  final ConciergeAnswers answers;
  final DateTime now;
  final List<Event> events;
  final ValueChanged<Event> onOpenEvent;
  final bool loading;
  final List<ConciergeSuggestion> results;
  final int round;
  final bool hasMore;
  final VoidCallback onNotForMe;
  final VoidCallback onStartAgain;
  final Set<String> saved;
  final ValueChanged<_Step> onEdit;
  final ValueChanged<ConciergeSuggestion> onOpen;
  final ValueChanged<ConciergeSuggestion> onBook;
  final ValueChanged<ConciergeSuggestion> onSave;
  final VoidCallback onWiden;

  @override
  Widget build(BuildContext context) {
    final chips = <(String, _Step)>[
      (answers.mood?.label ?? 'Any mood', _Step.mood),
      (
        answers.cuisineFamilies.isEmpty
            ? 'Any cuisine'
            : answers.cuisineFamilies.length == 1
            ? '1 cuisine'
            : '${answers.cuisineFamilies.length} cuisines',
        _Step.cuisine,
      ),
      (answers.place.label, _Step.place),
      (conciergeDayLabel(answers, now), _Step.when),
    ];
    return ListView(
      // A new key per round starts the next five at the top.
      key: ValueKey(round),
      padding: const EdgeInsets.only(bottom: CsSpacing.hero),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            CsSpacing.pageHorizontal,
            CsSpacing.sm,
            CsSpacing.pageHorizontal,
            CsSpacing.base,
          ),
          child: Wrap(
            spacing: CsSpacing.sm,
            runSpacing: CsSpacing.sm,
            children: [
              for (final (label, step) in chips)
                _Chip(label: label, selected: false, onTap: () => onEdit(step)),
            ],
          ),
        ),
        if (loading)
          const Padding(
            padding: EdgeInsets.only(top: CsSpacing.hero),
            child: Center(
              child: CircularProgressIndicator(color: AppColors.ivory),
            ),
          )
        else if (results.isEmpty && events.isEmpty)
          _Empty(answers: answers, onWiden: onWiden)
        else ...[
          // Events first: a four hands or a winemaker dinner on the day
          // and in the place asked about is the rarest thing to offer.
          if (events.isNotEmpty && round == 0) ...[
            _Question(
              title: answers.date == null ? 'Coming up' : 'On that day',
            ),
            for (final e in events)
              _EventCard(event: e, onTap: () => onOpenEvent(e)),
            const SizedBox(height: CsSpacing.sm),
          ],
          if (results.isEmpty)
            _Empty(answers: answers, onWiden: onWiden)
          else
            _Question(
              title: round > 0
                  ? 'Five more'
                  : results.length == 1
                  ? 'One place for you'
                  : '${results.length} places for you',
            ),
          for (final s in results)
            _SuggestionCard(
              suggestion: s,
              date: answers.date,
              saved: saved.contains(s.restaurant.id),
              onOpen: () => onOpen(s),
              onBook:
                  (s.restaurant.bookingUrl ?? s.restaurant.websiteUrl) == null
                  ? null
                  : () => onBook(s),
              onSave: () => onSave(s),
            ),
          if (results.isNotEmpty)
            _NotForMe(
              hasMore: hasMore,
              onNotForMe: onNotForMe,
              onStartAgain: onStartAgain,
            ),
        ],
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.answers, required this.onWiden});
  final ConciergeAnswers answers;
  final VoidCallback onWiden;

  @override
  Widget build(BuildContext context) {
    final widen = answers.mood != null
        ? 'Try any mood'
        : answers.cuisineFamilies.isNotEmpty
        ? 'Try any cuisine'
        : 'Try anywhere';
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        CsSpacing.pageHorizontal,
        CsSpacing.xl,
        CsSpacing.pageHorizontal,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "We don't know enough places for this yet",
            style: CsTypography.sectionTitle.copyWith(color: AppColors.ivory),
          ),
          const SizedBox(height: CsSpacing.sm),
          Text(
            'We would rather say so than suggest something that does not fit. '
            'We add places every week.',
            style: CsTypography.body.copyWith(color: AppColors.secondaryOnDark),
          ),
          const SizedBox(height: CsSpacing.xl),
          CsPrimaryButton(label: widen, onTap: onWiden),
        ],
      ),
    );
  }
}

/// At the foot of the list: none of these. The next five while there are
/// any; after that, a way back to the questions rather than weaker places.
class _NotForMe extends StatelessWidget {
  const _NotForMe({
    required this.hasMore,
    required this.onNotForMe,
    required this.onStartAgain,
  });
  final bool hasMore;
  final VoidCallback onNotForMe;
  final VoidCallback onStartAgain;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      CsSpacing.pageHorizontal,
      CsSpacing.sm,
      CsSpacing.pageHorizontal,
      0,
    ),
    child: hasMore
        ? OutlinedButton(
            onPressed: onNotForMe,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.ivory,
              side: const BorderSide(color: AppColors.hairlineOnGreen),
              minimumSize: const Size.fromHeight(52),
              shape: const StadiumBorder(),
              textStyle: CsTypography.bodyMedium,
            ),
            child: const Text('Not for me'),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "That's all we would choose for this.",
                style: CsTypography.editorialLead().copyWith(
                  color: AppColors.textOnDark,
                ),
              ),
              const SizedBox(height: CsSpacing.sm),
              TextButton(
                onPressed: onStartAgain,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  foregroundColor: AppColors.ivory,
                ),
                child: Text(
                  'Change the occasion',
                  style: CsTypography.bodyMedium.copyWith(
                    color: AppColors.ivory,
                    decoration: TextDecoration.underline,
                    decorationColor: AppColors.ivory,
                  ),
                ),
              ),
            ],
          ),
  );
}

/// One suggestion as an editorial block on the green ground (DESIGN.md,
/// Components): the venue's photo or its drawing full width with the name
/// set over a soft fade, then the day's facts and the price in one quiet
/// line, and the two actions as text and a glyph rather than a pair of
/// buttons.
class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({
    required this.suggestion,
    required this.date,
    required this.saved,
    required this.onOpen,
    required this.onBook,
    required this.onSave,
  });

  final ConciergeSuggestion suggestion;
  final DateTime? date;
  final bool saved;
  final VoidCallback onOpen;
  final VoidCallback? onBook;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final r = suggestion.restaurant;
    final facts = conciergeFactsLine(suggestion, date);
    final radius = BorderRadius.circular(12);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        CsSpacing.pageHorizontal,
        0,
        CsSpacing.pageHorizontal,
        CsSpacing.section,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            button: true,
            label: 'Open ${r.name}',
            child: GestureDetector(
              onTap: onOpen,
              child: ClipRRect(
                borderRadius: radius,
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // The venue's own photo, or its drawing lit warm as on
                      // every other card (candlelight, lit windows).
                      if (r.cardImageUrl == null || r.cardImageUrl!.isEmpty)
                        CsHeaderDrawing(
                          drawing: HeaderDrawing.restaurant(r.id),
                          warm: true,
                        )
                      else
                        LayoutBuilder(
                          builder: (context, c) => VenueThumbnail(
                            imageUrl: r.cardImageUrl,
                            drawing: HeaderDrawing.restaurant(r.id),
                            framing: r.cardFraming,
                            width: c.maxWidth,
                            height: c.maxHeight,
                            borderRadius: BorderRadius.zero,
                          ),
                        ),
                      // A soft fade toward dark green, only to keep the
                      // name legible over the image.
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x000E241F), Color(0xD90E241F)],
                            stops: [0.45, 1],
                          ),
                        ),
                      ),
                      Positioned(
                        left: CsSpacing.base,
                        right: CsSpacing.base,
                        bottom: CsSpacing.base,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              r.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: CsTypography.sectionTitle.copyWith(
                                color: AppColors.textOnDark,
                              ),
                            ),
                            const SizedBox(height: CsSpacing.xs),
                            Row(
                              children: [
                                if (r.hasMichelinStar) ...[
                                  StarRow(count: r.michelinStars!, size: 11),
                                  const SizedBox(width: CsSpacing.sm),
                                ],
                                Expanded(
                                  child: Text(
                                    r.cityName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: CsTypography.metadata.copyWith(
                                      color: AppColors.textOnDark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Why the concierge chose it (the occasion, friends, members)
          // stays in the background (product owner, 2026-12-04): under
          // the image only the day's facts and the price.
          if (facts != null) ...[
            const SizedBox(height: CsSpacing.md),
            Text(
              facts,
              style: CsTypography.metadata.copyWith(
                color: AppColors.secondaryOnDark,
              ),
            ),
          ],
          const SizedBox(height: CsSpacing.sm),
          Row(
            children: [
              if (onBook != null)
                TextButton.icon(
                  onPressed: onBook,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.ivory,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 0,
                      vertical: CsSpacing.sm,
                    ),
                    textStyle: CsTypography.bodyMedium,
                  ),
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.north_east_rounded, size: 16),
                  label: const Text('Book'),
                ),
              const Spacer(),
              IconButton(
                onPressed: saved ? null : onSave,
                tooltip: saved ? 'Saved' : 'Save',
                color: AppColors.ivory,
                disabledColor: AppColors.ivory,
                icon: Icon(
                  saved
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.event, required this.onTap});
  final Event event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = event.startDate;
    final when =
        '${_dayNames[d.weekday - 1]} ${d.day} ${_monthNames[d.month - 1]}';
    final where = [
      if (event.venueName?.isNotEmpty ?? false) event.venueName!,
      if (event.city?.isNotEmpty ?? false) event.city!,
    ].join(', ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        CsSpacing.pageHorizontal,
        0,
        CsSpacing.pageHorizontal,
        CsSpacing.md,
      ),
      child: Semantics(
        button: true,
        child: Material(
          color: AppColors.darkGreen,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.all(CsSpacing.md),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.hairlineOnGreen),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${event.eventType.label.toUpperCase()} · $when',
                    style: CsTypography.eyebrow.copyWith(
                      color: AppColors.terracottaOnDark,
                    ),
                  ),
                  const SizedBox(height: CsSpacing.xs),
                  Text(
                    event.name,
                    style: CsTypography.placeTitle.copyWith(
                      color: AppColors.ivory,
                      fontSize: 18,
                    ),
                  ),
                  if (where.isNotEmpty) ...[
                    const SizedBox(height: CsSpacing.xs),
                    Text(
                      where,
                      style: CsTypography.metadata.copyWith(
                        color: AppColors.secondaryOnDark,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The events that fit the place asked about, soonest first. Never
/// cancelled ones. A city matches the event's own city field; a point,
/// the distance from the event's coordinates.
List<Event> conciergeEventsFor(List<Event> events, ConciergeAnswers a) {
  final place = a.place;
  bool fits(Event e) {
    if (e.cancelledAt != null) return false;
    switch (place.kind) {
      case ConciergePlaceKind.near:
        final lat = e.latitude, lng = e.longitude;
        if (lat == null || lng == null) return false;
        return _km(place.latitude!, place.longitude!, lat, lng) <=
            (place.radiusKm ?? 40);
      case ConciergePlaceKind.city:
      case ConciergePlaceKind.trip:
        return (e.city ?? '').trim().toLowerCase() ==
            place.label.trim().toLowerCase();
      case ConciergePlaceKind.country:
        return e.countryCode == place.countryCode;
      case ConciergePlaceKind.anywhere:
        return true;
    }
  }

  return events.where(fits).toList()
    ..sort((x, y) => x.startDate.compareTo(y.startDate));
}

double _km(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1), dLng = rad(lng2 - lng1);
  final h =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  return 2 * r * math.asin(math.sqrt(h));
}
