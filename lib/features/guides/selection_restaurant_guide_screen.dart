import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/cs_header_drawing.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_fonts.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_surface_context.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/country_filter_control.dart';
import '../../core/widgets/cs_search_field.dart';
import '../../core/widgets/star_row.dart';
import '../../data/repositories/editorial_selection_repository.dart';
import '../../models/cuisine_family.dart';
import '../../models/selection_category.dart';
import '../../models/venue_country.dart';
import '../../data/repositories/missing_listing_repository.dart';
import '../explore/widgets/explore_discovery_cards.dart'
    show mantelierSelectionLabel, mantelierSelectionLine;
import '../reports/widgets/report_missing_listing_sheet.dart';
import '../restaurants/restaurant_detail_screen.dart';
import 'selection_map_screen.dart';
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
/// Chapters (2026-12-16, SELECTION_CATEGORIES_PLAN.md "In the app"): the
/// list is set in the Selection's kinds of place, in display order, each
/// with its intro when one is written. A place with two kinds appears in
/// both chapters; a chapter with no place after search and filters is
/// skipped; places without a kind yet close the list under "Also in the
/// Selection". The count says how many places, each counted once. Without
/// categories (an older server, or a failed lookup) it is one plain list.
///
/// A Map control beside the filters opens the whole Selection on a map,
/// around the member (selection_map_screen.dart).
///
/// The list ends with one quiet line inviting a suggestion, which opens
/// the existing missing-listing sheet with "restaurant" chosen: the same
/// report and review path as Explore's empty search, nothing new.
class SelectionRestaurantGuideScreen extends StatefulWidget {
  /// Overridable for tests; production passes nothing.
  final Future<List<SelectionEntry>> Function()? load;

  /// Overridable for tests; production reads the cuisine families.
  final Future<List<CuisineFamily>> Function()? loadCuisineFamilies;

  /// Overridable for tests; production reads selection_categories.
  final Future<List<SelectionCategory>> Function()? loadCategories;

  const SelectionRestaurantGuideScreen({
    super.key,
    this.load,
    this.loadCuisineFamilies,
    this.loadCategories,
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
  List<SelectionCategory> _categories = const [];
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
      final (entries, categories) = await (
        (widget.load ?? _repo.loadCurrent)(),
        // The chapters are a way of reading the list, not the list itself:
        // without them the guide is one plain list.
        Future(
          () => (widget.loadCategories ?? _repo.loadCategories)(),
        ).catchError((Object _) => const <SelectionCategory>[]),
      ).wait;
      if (!mounted) return;
      setState(() {
        _all = entries;
        _categories = categories;
      });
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

  /// The list as chapters, or one plain list without categories.
  List<_Row> _rows(List<SelectionEntry> results) {
    final rows = <_Row>[];
    void chapter(String? title, String? intro, List<SelectionEntry> list) {
      if (list.isEmpty) return;
      if (title != null) {
        rows.add(_ChapterRow(title, intro, first: rows.isEmpty));
      }
      for (var i = 0; i < list.length; i++) {
        rows.add(_CardRow(list[i], divider: i > 0));
      }
    }

    if (_categories.isEmpty) {
      chapter(null, null, results);
    } else {
      for (final c in _categories) {
        chapter(c.name, c.intro, [
          for (final e in results)
            if (e.restaurant.selectionCategorySlugs.contains(c.slug)) e,
        ]);
      }
      final known = {for (final c in _categories) c.slug};
      final rest = [
        for (final e in results)
          if (!e.restaurant.selectionCategorySlugs.any(known.contains)) e,
      ];
      // A heading only when chapters came before it; alone, the rest is
      // simply the list.
      chapter(rows.isEmpty ? null : 'Also in the Selection', null, rest);
    }
    rows.add(const _SuggestRow());
    return rows;
  }

  Widget _card(SelectionEntry entry) {
    final r = entry.restaurant;
    // A star is still a star: gold StarRow, the only gold here. Never an
    // empty star row.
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
      // The cuisine, not "Mantelier Selection" again on every row of the
      // Selection's own page (2026-12-02); the chapter says the kind.
      metadataLine: switch (r.cuisineLabel) {
        final c? => Text(
          c,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: CsTypography.metadata.copyWith(color: AppColors.taupe),
        ),
        null => null,
      },
      cityName: r.cityName,
      countryName: r.countryName,
      flagEmoji: r.flagEmoji,
      recognitionSemanticLabel: mantelierSelectionLine(
        r.selectionCategoryNames,
      ),
      onTap: () => _open(entry),
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    final searched = _searched;
    final results = [
      for (final e in searched)
        if (matchesGuideCuisines(e.restaurant, _cuisines)) e,
    ];
    final rows = _rows(results);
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
                // The Selection on a map, around you (2026-12-19).
                if (all != null && all.isNotEmpty)
                  _MapPill(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => SelectionMapScreen(
                          entries: all,
                          categories: _categories,
                        ),
                      ),
                    ),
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
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: CsSpacing.xxl),
                      itemCount: rows.length,
                      itemBuilder: (context, index) => switch (rows[index]) {
                        _ChapterRow(:final title, :final intro, :final first) =>
                          _ChapterHeading(
                            title: title,
                            intro: intro,
                            first: first,
                          ),
                        _CardRow(:final entry, :final divider) => Column(
                          children: [
                            if (divider) const GuideVenueCardDivider(),
                            _card(entry),
                          ],
                        ),
                        _SuggestRow() => const Column(
                          children: [
                            GuideVenueCardDivider(),
                            _SuggestRestaurantLine(),
                          ],
                        ),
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

/// One line of the guide's list.
sealed class _Row {
  const _Row();
}

class _ChapterRow extends _Row {
  final String title;
  final String? intro;
  final bool first;
  const _ChapterRow(this.title, this.intro, {required this.first});
}

class _CardRow extends _Row {
  final SelectionEntry entry;
  final bool divider;
  const _CardRow(this.entry, {required this.divider});
}

class _SuggestRow extends _Row {
  const _SuggestRow();
}

/// A chapter's name in the serif, its intro under it when written. Space
/// above it, so the chapters read as sections of one page.
class _ChapterHeading extends StatelessWidget {
  final String title;
  final String? intro;
  final bool first;
  const _ChapterHeading({
    required this.title,
    required this.intro,
    required this.first,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
      top: first ? CsSpacing.sm : CsSpacing.xl,
      bottom: CsSpacing.sm,
    ),
    child: Semantics(
      header: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: CsTypography.sectionTitle),
          if (intro case final text?) ...[
            const SizedBox(height: CsSpacing.xs),
            Text(
              text,
              style: CsTypography.body.copyWith(color: AppColors.taupe),
            ),
          ],
        ],
      ),
    ),
  );
}

/// "Map", drawn like the country control beside it so the row reads as
/// one set of controls.
class _MapPill extends StatelessWidget {
  final VoidCallback onTap;
  const _MapPill({required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.subtleBorderLight, width: 0.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // As tall as the country control's arrow, so the two line up.
            const SizedBox(height: 20),
            const Icon(Icons.map_outlined, size: 15, color: AppColors.taupe),
            const SizedBox(width: 6),
            Text(
              'Map',
              style: CsFonts.sans(
                color: AppColors.forestGreen,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
