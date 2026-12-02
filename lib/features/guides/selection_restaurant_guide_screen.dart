import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/cs_header_drawing.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_surface_context.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/country_filter_control.dart';
import '../../core/widgets/cs_search_field.dart';
import '../../core/widgets/star_row.dart';
import '../../data/repositories/editorial_selection_repository.dart';
import '../../models/cuisine_family.dart';
import '../../models/venue_country.dart';
import '../../data/repositories/missing_listing_repository.dart';
import '../explore/widgets/explore_discovery_cards.dart'
    show mantelierSelectionLabel;
import '../reports/widgets/report_missing_listing_sheet.dart';
import '../restaurants/restaurant_detail_screen.dart';
import 'widgets/guide_catalogue_layout.dart';
import 'widgets/guide_catalogue_states.dart';
import 'widgets/guide_cuisine_filter.dart';
import 'widgets/guide_venue_card.dart';
import '../../core/analytics/analytics_properties.dart';
import '../../core/analytics/impressions.dart';

/// Every restaurant in our own editorial Selection, newest first — the
/// Guides counterpart to Explore's "Mantelier's latest". Same catalogue
/// layout as the MICHELIN/50 Best/Gault&Millau guides.
///
/// The Selection is small and chosen one restaurant at a time, so it loads
/// once and search/country/cuisine narrow it on the device. The country
/// list comes from the Selection itself (country codes), never a fixed
/// market list; the cuisine list likewise offers only the families its
/// restaurants have, with counts (see guide_cuisine_filter.dart). Search
/// matches cuisine too, on the same cuisine_search text Explore uses.
///
/// The list ends with one quiet line inviting a suggestion, which opens
/// the existing missing-listing sheet with "restaurant" chosen: the same
/// report and review path as Explore's empty search, nothing new.
class SelectionRestaurantGuideScreen extends StatefulWidget {
  /// Overridable for tests; production passes nothing.
  final Future<List<SelectionEntry>> Function()? load;

  /// Overridable for tests; production reads the cuisine families.
  final Future<List<CuisineFamily>> Function()? loadCuisineFamilies;

  const SelectionRestaurantGuideScreen({
    super.key,
    this.load,
    this.loadCuisineFamilies,
  });

  @override
  State<SelectionRestaurantGuideScreen> createState() =>
      _SelectionRestaurantGuideScreenState();
}

class _SelectionRestaurantGuideScreenState
    extends State<SelectionRestaurantGuideScreen> {
  final _searchCtrl = TextEditingController();
  late final _repo = EditorialSelectionRepository(Supabase.instance.client);

  String _query = '';
  VenueCountry? _country;
  Set<String> _cuisines = const {};
  List<SelectionEntry>? _all;
  late final Future<List<CuisineFamily>> _cuisineCatalogue =
      (widget.loadCuisineFamilies ?? loadGuideCuisineCatalogue)();
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = false);
    try {
      final entries = await (widget.load ?? _repo.loadCurrent)();
      if (!mounted) return;
      setState(() => _all = entries);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = true);
    }
  }

  List<VenueCountry> get _countries {
    final byCode = <String, VenueCountry>{};
    for (final e in _all ?? const <SelectionEntry>[]) {
      final r = e.restaurant;
      byCode.putIfAbsent(
        r.countryCode,
        () => VenueCountry(
          name: r.countryName,
          code: r.countryCode,
          flag: r.flagEmoji,
        ),
      );
    }
    return byCode.values.toList()..sort((a, b) => a.name.compareTo(b.name));
  }

  // Search and country, before the cuisine filter: what the cuisine
  // picker counts.
  List<SelectionEntry> get _searched {
    final words = _query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty);
    return [
      for (final e in _all ?? const <SelectionEntry>[])
        if (_country == null || e.restaurant.countryCode == _country!.code)
          if (words.every(
            (w) => [
              e.restaurant.name,
              e.restaurant.cityName,
              e.restaurant.countryName,
              e.restaurant.cuisineSearch ?? e.restaurant.cuisineNames ?? '',
            ].any((field) => field.toLowerCase().contains(w)),
          ))
            e,
    ];
  }

  void _open(SelectionEntry entry) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => RestaurantDetailScreen(
        restaurant: entry.restaurant,
        openSource: AnalyticsOpenSource.guides,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final all = _all;
    final searched = _searched;
    final results = [
      for (final e in searched)
        if (matchesGuideCuisines(e.restaurant, _cuisines)) e,
    ];
    return GuideCatalogueLayout(
      source: mantelierSelectionLabel,
      title: 'Restaurants',
      subtitle: 'Chosen by our own editors.',
      content: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: CsSpacing.pageHorizontal,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CsSearchField(
              controller: _searchCtrl,
              hintText: 'Search restaurants, cities & cuisines',
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: CsSpacing.sm),
            Wrap(
              spacing: CsSpacing.sm,
              runSpacing: CsSpacing.sm,
              children: [
                CountryFilterControl(
                  selected: _country,
                  countries: _countries,
                  onChanged: (c) => setState(() => _country = c),
                  surface: CsSurface.light,
                ),
                GuideCuisineFilter(
                  catalogue: _cuisineCatalogue,
                  restaurants: [for (final e in searched) e.restaurant],
                  selected: _cuisines,
                  onChanged: (c) => setState(() => _cuisines = c),
                ),
              ],
            ),
            if (all != null) ...[
              const SizedBox(height: CsSpacing.base),
              Text(
                results.length == 1 ? '1 place' : '${results.length} places',
                style: CsTypography.metadata.copyWith(color: AppColors.taupe),
              ),
            ],
            const SizedBox(height: CsSpacing.sm),
            Expanded(
              child: _error && all == null
                  ? GuideCatalogueErrorState(onRetry: _load)
                  : all == null
                  ? const GuideCatalogueLoading()
                  : results.isEmpty
                  ? GuideCatalogueEmptyState(
                      hasActiveFilters:
                          _query.trim().isNotEmpty ||
                          _country != null ||
                          _cuisines.isNotEmpty,
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.only(bottom: CsSpacing.xxl),
                      itemCount: results.length + 1,
                      separatorBuilder: (_, _) => const GuideVenueCardDivider(),
                      itemBuilder: (context, index) {
                        if (index == results.length) {
                          return const _SuggestRestaurantLine();
                        }
                        final entry = results[index];
                        final r = entry.restaurant;
                        // A star is still a star: gold StarRow, the only
                        // gold here. Never an empty star row.
                        trackImpression(
                          AnalyticsEntityType.restaurant,
                          r.id,
                          ImpressionSurface.guides,
                        );
                        return GuideVenueCard(
                          title: r.name,
                          imageUrl: r.cardImageUrl,
                          drawing: HeaderDrawing.restaurant(r.id),
                          imageFraming: r.cardFraming,
                          inlineRecognition: r.hasMichelinStar
                              ? StarRow(count: r.michelinStars!, size: 12)
                              : null,
                          // The cuisine, not "Mantelier Selection" again on
                          // every row of the Selection's own page
                          // (2026-12-02).
                          metadataLine: switch (r.cuisineLabel) {
                            final c? => Text(
                              c,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: CsTypography.metadata.copyWith(
                                color: AppColors.taupe,
                              ),
                            ),
                            null => null,
                          },
                          cityName: r.cityName,
                          countryName: r.countryName,
                          flagEmoji: r.flagEmoji,
                          recognitionSemanticLabel: mantelierSelectionLabel,
                          onTap: () => _open(entry),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Know a table that belongs here? Tell us." Text, not a button or a
/// banner: an invitation at the end of the list, in the guide's own
/// restrained register.
class _SuggestRestaurantLine extends StatelessWidget {
  const _SuggestRestaurantLine();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: CsSpacing.lg),
    child: Center(
      child: TextButton(
        onPressed: () => showReportMissingListingSheet(
          context,
          initialQuery: '',
          initialType: MissingListingSubjectType.restaurant,
        ),
        child: Text(
          'Know a table that belongs here? Tell us.',
          textAlign: TextAlign.center,
          style: CsTypography.metadata.copyWith(color: AppColors.forestGreen),
        ),
      ),
    ),
  );
}
