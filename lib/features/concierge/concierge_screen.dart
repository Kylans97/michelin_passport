import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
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
import 'concierge_models.dart';

/// The concierge (product owner, 2026-12-04: "a full screen discover just
/// asking a few questions with tappable options with different moods they
/// can press, like different kitchens they can select + location and that
/// we give a few restaurant options", and "it has to be super easy to work
/// and intuitive"). Plan: docs/Architecture/CONCIERGE_PLAN.md.
///
/// Three questions, one per screen, every one skippable, nothing typed;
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
  });

  /// Test seams; each defaults to the real implementation.
  final ConciergeRepository? repository;
  final Future<List<CuisineFamily>> Function()? loadCuisineFamilies;
  final CurrentLocationProvider? locationProvider;
  final Future<List<CatalogueCity>> Function(String countryCode)? loadCities;
  final Future<ConciergePlace?> Function()? upcomingTripCity;
  final Future<void> Function(String text)? share;
  final Future<bool> Function(Uri uri)? openUrl;

  @override
  State<ConciergeScreen> createState() => _ConciergeScreenState();
}

enum _Step { mood, cuisine, place, results }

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
  late final Future<ConciergePlace?> _trip =
      (widget.upcomingTripCity ?? _defaultTripCity)().catchError(
        (Object _) => null,
      );

  bool _locating = false;
  bool _loading = false;
  List<ConciergeSuggestion> _results = const [];
  String? _requestId;
  final Set<String> _saved = {};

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

  Future<void> _search() async {
    setState(() {
      _step = _Step.results;
      _loading = true;
      _results = const [];
      _requestId = null;
    });
    List<ConciergeSuggestion> results;
    try {
      results = await _repo.suggest(_answers);
    } catch (_) {
      results = const [];
    }
    if (!mounted) return;
    setState(() {
      _results = results;
      _loading = false;
    });
    _requestId = await _repo.logRequest(_answers, results);
  }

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
      _search();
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
    _search();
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
              onBack: () => _go(_Step.values[_step.index - 1]),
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
    ),
    _Step.cuisine => FutureBuilder<List<CuisineFamily>>(
      future: _families,
      builder: (context, snap) => _CuisineStep(
        families: snap.data ?? const [],
        loading: snap.connectionState != ConnectionState.done,
        selected: _answers.cuisineFamilies,
        onChanged: (set) =>
            setState(() => _answers = _answers.copyWith(cuisineFamilies: set)),
        onDone: () => _go(_Step.place),
      ),
    ),
    _Step.place => FutureBuilder<List<Object?>>(
      future: Future.wait<Object?>([_trip, _homeCountry, _diet]),
      builder: (context, snap) {
        final trip = snap.data?[0] as ConciergePlace?;
        final home = snap.data?[1] as String?;
        final diet = snap.data?[2] as String?;
        return _PlaceStep(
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
                  _search();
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
                  _search();
                },
          onChooseCity: () => _chooseCity(home ?? 'NL'),
          onAnywhere: () {
            _answers = _answers.copyWith(
              place: const ConciergePlace.anywhere(),
            );
            _search();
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
    _Step.results => _ResultsStep(
      answers: _answers,
      loading: _loading,
      results: _results,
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
  const _Question({required this.title, this.subtitle});
  final String title;
  final String? subtitle;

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
        if (subtitle != null) ...[
          const SizedBox(height: CsSpacing.xs),
          Text(
            subtitle!,
            style: CsTypography.body.copyWith(color: AppColors.secondaryOnDark),
          ),
        ],
      ],
    ),
  );
}

// ── 1 · Mood ───────────────────────────────────────────────────────────

class _MoodStep extends StatelessWidget {
  const _MoodStep({required this.selected, required this.onPick});
  final ConciergeMood? selected;
  final ValueChanged<ConciergeMood?> onPick;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.only(bottom: CsSpacing.xl),
    children: [
      const _Question(title: 'What is the evening for?'),
      // With sixteen moods the list scrolls, so the way past the question
      // sits above it, not under the last tile.
      Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            CsSpacing.pageHorizontal - CsSpacing.sm,
            0,
            CsSpacing.pageHorizontal,
            CsSpacing.sm,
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
                for (final m in ConciergeMood.values)
                  SizedBox(
                    width: w,
                    child: _Tile(
                      label: m.label,
                      hint: m.hint,
                      selected: selected == m,
                      onTap: () => onPick(m),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    ],
  );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    this.hint,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final String? hint;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: hint == null ? label : '$label. $hint',
    excludeSemantics: true,
    child: Material(
      color: selected ? AppColors.ivory : AppColors.darkGreen,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 92),
          padding: const EdgeInsets.all(CsSpacing.base),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.hairlineOnGreen),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: CsTypography.bodyMedium.copyWith(
                  color: selected ? AppColors.deepGreen : AppColors.ivory,
                  fontSize: 16,
                ),
              ),
              if (hint != null) ...[
                const SizedBox(height: CsSpacing.xs),
                Text(
                  hint!,
                  style: CsTypography.metadata.copyWith(
                    color: selected
                        ? AppColors.textSecondary
                        : AppColors.secondaryOnDark,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

// ── 2 · Cuisine ────────────────────────────────────────────────────────

class _CuisineStep extends StatelessWidget {
  const _CuisineStep({
    required this.families,
    required this.loading,
    required this.selected,
    required this.onChanged,
    required this.onDone,
  });

  final List<CuisineFamily> families;
  final bool loading;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const _Question(
        title: 'What would you like to eat?',
        subtitle: 'Choose as many as you like.',
      ),
      Expanded(
        child: loading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.ivory),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: CsSpacing.pageHorizontal,
                ),
                child: Wrap(
                  spacing: CsSpacing.sm,
                  runSpacing: CsSpacing.sm,
                  children: [
                    for (final f in families)
                      _Chip(
                        label: f.name,
                        selected: selected.contains(f.slug),
                        onTap: () {
                          final next = {...selected};
                          next.contains(f.slug)
                              ? next.remove(f.slug)
                              : next.add(f.slug);
                          onChanged(next);
                        },
                      ),
                  ],
                ),
              ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(
          CsSpacing.pageHorizontal,
          CsSpacing.base,
          CsSpacing.pageHorizontal,
          CsSpacing.base,
        ),
        child: selected.isEmpty
            ? CsPrimaryButton(label: 'Anything', onTap: onDone)
            : CsPrimaryButton(label: 'Continue', onTap: onDone),
      ),
    ],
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

// ── Results ────────────────────────────────────────────────────────────

class _ResultsStep extends StatelessWidget {
  const _ResultsStep({
    required this.answers,
    required this.loading,
    required this.results,
    required this.saved,
    required this.onEdit,
    required this.onOpen,
    required this.onBook,
    required this.onSave,
    required this.onWiden,
  });

  final ConciergeAnswers answers;
  final bool loading;
  final List<ConciergeSuggestion> results;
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
    ];
    return ListView(
      padding: const EdgeInsets.only(bottom: CsSpacing.xl),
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
        else if (results.isEmpty)
          _Empty(answers: answers, onWiden: onWiden)
        else ...[
          _Question(
            title: results.length == 1
                ? 'One place for you'
                : '${results.length} places for you',
          ),
          for (final s in results)
            _SuggestionCard(
              suggestion: s,
              saved: saved.contains(s.restaurant.id),
              onOpen: () => onOpen(s),
              onBook:
                  (s.restaurant.bookingUrl ?? s.restaurant.websiteUrl) == null
                  ? null
                  : () => onBook(s),
              onSave: () => onSave(s),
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

class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({
    required this.suggestion,
    required this.saved,
    required this.onOpen,
    required this.onBook,
    required this.onSave,
  });

  final ConciergeSuggestion suggestion;
  final bool saved;
  final VoidCallback onOpen;
  final VoidCallback? onBook;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final r = suggestion.restaurant;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        CsSpacing.pageHorizontal,
        0,
        CsSpacing.pageHorizontal,
        CsSpacing.md,
      ),
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(CsSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    VenueThumbnail(
                      imageUrl: r.cardImageUrl,
                      drawing: HeaderDrawing.restaurant(r.id),
                      framing: r.cardFraming,
                      size: 76,
                    ),
                    const SizedBox(width: CsSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.name,
                            style: CsTypography.placeTitle.copyWith(
                              fontSize: 18,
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
                                  style: CsTypography.metadata,
                                ),
                              ),
                            ],
                          ),
                          if (suggestion.reason != null) ...[
                            const SizedBox(height: CsSpacing.sm),
                            Text(
                              suggestion.reason!,
                              style: CsTypography.metadata.copyWith(
                                color: AppColors.textPrimary,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: CsSpacing.md),
                Row(
                  children: [
                    if (onBook != null)
                      Expanded(
                        child: FilledButton(
                          onPressed: onBook,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.deepGreen,
                            foregroundColor: AppColors.ivory,
                            minimumSize: const Size.fromHeight(44),
                            shape: const StadiumBorder(),
                          ),
                          child: const Text('Book'),
                        ),
                      ),
                    if (onBook != null) const SizedBox(width: CsSpacing.sm),
                    SizedBox(
                      height: 44,
                      child: OutlinedButton.icon(
                        onPressed: saved ? null : onSave,
                        icon: Icon(
                          saved
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          size: 18,
                        ),
                        label: Text(saved ? 'Saved' : 'Save'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.deepGreen,
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
