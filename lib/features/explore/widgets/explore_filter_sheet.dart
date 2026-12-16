import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/cs_fonts.dart';
import '../../../core/theme/cs_surface_context.dart';
import '../../../core/widgets/cs_primary_button.dart';
import '../../../models/cuisine_family.dart';
import '../../../models/restaurant_price.dart';
import '../../../models/selection_category.dart';
import '../models/explore_filters.dart';

// Explore's one Filters affordance (2026-12-02, product owner: "het zijn er
// vooral heel veel, kan dat anders en mooier?"). Search mode shows the
// type chips, then Country and a single "Filters" pill; everything that
// refines further lives here, the way the Events screen does it: a draft
// in the sheet, "Show results" commits, a dismiss changes nothing. The
// pill counts what is set, so the active filters stay in view without a
// row of chips (CLAUDE.md, UI principle).
//
// Restaurants: Award (one choice), Price, Cuisine and the Selection's
// kinds of place (any number of each).
// Hotels: Keys (one choice). Stars and Keys are words here, never gold
// and never emoji: the glyphs belong to the places themselves.

/// What the restaurant sheet commits.
class RestaurantFilterChoice {
  final RestaurantAwardFilter award;
  final Set<int> priceBands;
  final Set<String> cuisineFamilies;

  /// Selection category slugs: only Selection restaurants of any chosen
  /// kind (2026-12-16).
  final Set<String> selectionCategories;

  const RestaurantFilterChoice({
    required this.award,
    required this.priceBands,
    required this.cuisineFamilies,
    this.selectionCategories = const {},
  });

  /// How many dimensions narrow the search: the number on the pill.
  int get activeCount =>
      (award == RestaurantAwardFilter.all ? 0 : 1) +
      (priceBands.isEmpty ? 0 : 1) +
      (cuisineFamilies.isEmpty ? 0 : 1) +
      (selectionCategories.isEmpty ? 0 : 1);
}

String restaurantAwardWords(RestaurantAwardFilter f) => switch (f) {
  RestaurantAwardFilter.all => 'Any',
  RestaurantAwardFilter.oneStar => '1 star',
  RestaurantAwardFilter.twoStars => '2 stars',
  RestaurantAwardFilter.threeStars => '3 stars',
  RestaurantAwardFilter.worlds50Best => "World's 50 Best",
  RestaurantAwardFilter.hallOfFame => 'Hall of Fame',
};

String hotelKeysWords(HotelKeysFilter f) => switch (f) {
  HotelKeysFilter.all => 'Any',
  HotelKeysFilter.oneKey => '1 Key',
  HotelKeysFilter.twoKeys => '2 Keys',
  HotelKeysFilter.threeKeys => '3 Keys',
  HotelKeysFilter.worlds50Best => "World's 50 Best",
};

Future<RestaurantFilterChoice?> showRestaurantFilterSheet(
  BuildContext context, {
  required RestaurantFilterChoice committed,
  required List<CuisineFamily> families,
  List<SelectionCategory> selectionCategories = const [],
}) => showModalBottomSheet<RestaurantFilterChoice>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  builder: (_) => _RestaurantFilterSheet(
    committed: committed,
    families: families,
    selectionCategories: selectionCategories,
  ),
);

Future<HotelKeysFilter?> showHotelFilterSheet(
  BuildContext context, {
  required HotelKeysFilter committed,
}) => showModalBottomSheet<HotelKeysFilter>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  builder: (_) => _HotelFilterSheet(committed: committed),
);

class _RestaurantFilterSheet extends StatefulWidget {
  final RestaurantFilterChoice committed;
  final List<CuisineFamily> families;
  final List<SelectionCategory> selectionCategories;
  const _RestaurantFilterSheet({
    required this.committed,
    required this.families,
    required this.selectionCategories,
  });

  @override
  State<_RestaurantFilterSheet> createState() => _RestaurantFilterSheetState();
}

class _RestaurantFilterSheetState extends State<_RestaurantFilterSheet> {
  late RestaurantAwardFilter _award = widget.committed.award;
  late final Set<int> _bands = {...widget.committed.priceBands};
  late final Set<String> _cuisines = {...widget.committed.cuisineFamilies};
  late final Set<String> _kinds = {...widget.committed.selectionCategories};

  @override
  Widget build(BuildContext context) => _SheetFrame(
    onClear: () => setState(() {
      _award = RestaurantAwardFilter.all;
      _bands.clear();
      _cuisines.clear();
      _kinds.clear();
    }),
    onApply: () => Navigator.pop(
      context,
      RestaurantFilterChoice(
        award: _award,
        priceBands: {..._bands},
        cuisineFamilies: {..._cuisines},
        selectionCategories: {..._kinds},
      ),
    ),
    groups: [
      _Group(
        title: 'AWARD',
        child: _Options(
          options: [
            for (final f in RestaurantAwardFilter.values)
              _Option(
                label: restaurantAwardWords(f),
                selected: _award == f,
                onTap: () => setState(() => _award = f),
              ),
          ],
        ),
      ),
      // Right under Award: short, and our own (2026-12-16).
      if (widget.selectionCategories.isNotEmpty)
        _Group(
          title: 'MANTELIER SELECTION',
          child: _Options(
            options: [
              for (final c in widget.selectionCategories)
                _Option(
                  label: c.name,
                  selected: _kinds.contains(c.slug),
                  onTap: () => setState(
                    () => _kinds.remove(c.slug) || _kinds.add(c.slug),
                  ),
                ),
            ],
          ),
        ),
      _Group(
        title: 'PRICE',
        note:
            'By the lowest dinner menu a restaurant publishes, per person, '
            'without drinks.',
        child: _Options(
          options: [
            for (final band in priceBandOptions)
              _Option(
                label: '${priceBandLabel(band)}  ${priceBandRange(band)}',
                selected: _bands.contains(band),
                onTap: () =>
                    setState(() => _bands.remove(band) || _bands.add(band)),
              ),
          ],
        ),
      ),
      if (widget.families.isNotEmpty)
        _Group(
          title: 'CUISINE',
          child: _Options(
            options: [
              for (final f in widget.families)
                _Option(
                  label: f.name,
                  selected: _cuisines.contains(f.slug),
                  onTap: () => setState(
                    () => _cuisines.remove(f.slug) || _cuisines.add(f.slug),
                  ),
                ),
            ],
          ),
        ),
    ],
  );
}

class _HotelFilterSheet extends StatefulWidget {
  final HotelKeysFilter committed;
  const _HotelFilterSheet({required this.committed});

  @override
  State<_HotelFilterSheet> createState() => _HotelFilterSheetState();
}

class _HotelFilterSheetState extends State<_HotelFilterSheet> {
  late HotelKeysFilter _keys = widget.committed;

  @override
  Widget build(BuildContext context) => _SheetFrame(
    onClear: () => setState(() => _keys = HotelKeysFilter.all),
    onApply: () => Navigator.pop(context, _keys),
    groups: [
      _Group(
        title: 'RECOGNITION',
        child: _Options(
          options: [
            for (final f in HotelKeysFilter.values)
              _Option(
                label: hotelKeysWords(f),
                selected: _keys == f,
                onTap: () => setState(() => _keys = f),
              ),
          ],
        ),
      ),
    ],
  );
}

/// The light sheet both share: handle, "Filters" and "Clear all", the
/// groups with a hairline between them, and "Show results".
class _SheetFrame extends StatelessWidget {
  final List<Widget> groups;
  final VoidCallback onClear;
  final VoidCallback onApply;
  const _SheetFrame({
    required this.groups,
    required this.onClear,
    required this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final maxHeight = (mediaQuery.size.height - mediaQuery.padding.top) * 0.9;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Container(
          decoration: const BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 14),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.divider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 18, 12, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          'Filters',
                          style: AppTypography.editorialHeading,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: onClear,
                      child: Text(
                        'Clear all',
                        style: CsFonts.sans(
                          color: AppColors.textSecondary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
                  // Full width, so a short sheet (hotels: one group) lines
                  // up under "Filters" instead of shrinking to the centre.
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < groups.length; i++) ...[
                        if (i > 0)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 18),
                            child: Divider(
                              height: 1,
                              thickness: 0.5,
                              color: AppColors.divider,
                            ),
                          ),
                        groups[i],
                      ],
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                child: CsPrimaryButton(
                  label: 'Show results',
                  onTap: onApply,
                  surface: CsSurface.light,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  final String title;
  final String? note;
  final Widget child;
  const _Group({required this.title, required this.child, this.note});

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: title,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppTypography.sectionHeading),
        if (note != null) ...[
          const SizedBox(height: 4),
          Text(
            note!,
            style: CsFonts.sans(
              color: AppColors.textSecondary,
              fontSize: 12.5,
              height: 1.4,
            ),
          ),
        ],
        const SizedBox(height: 10),
        child,
      ],
    ),
  );
}

class _Options extends StatelessWidget {
  final List<_Option> options;
  const _Options({required this.options});

  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: 8, runSpacing: 8, children: options);
}

/// One restrained toggle, as on the Events sheet: a thin border, brand
/// green and a tick when chosen, no fill colour beyond a whisper, no gold.
class _Option extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Option({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        constraints: const BoxConstraints(minHeight: 36),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.brandGreen.withValues(alpha: 0.08)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? AppColors.brandGreen.withValues(alpha: 0.5)
                : AppColors.cardBorder,
            width: selected ? 1.0 : 0.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected) ...[
              const Icon(
                Icons.check_rounded,
                size: 14,
                color: AppColors.brandGreen,
              ),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: CsFonts.sans(
                  color: selected
                      ? AppColors.brandGreen
                      : AppColors.textSecondary,
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The pill beside Country: "Filters", or "Filters · 2" in terracotta when
/// something narrows the search. Same as the Events screen's.
class ExploreFiltersPill extends StatelessWidget {
  final int activeCount;
  final VoidCallback onTap;
  const ExploreFiltersPill({
    super.key,
    required this.activeCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final active = activeCount > 0;
    return Semantics(
      button: true,
      label: active ? 'Filters, $activeCount active' : 'Filters',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: active
                  ? AppColors.terracottaOnDark.withValues(alpha: 0.16)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: active
                    ? AppColors.terracottaOnDark
                    : AppColors.subtleBorderDark,
                width: active ? 1 : 0.5,
              ),
            ),
            // 20pt tall inside, like Country's dropdown arrow, so the two
            // pills on the row are the same height.
            child: SizedBox(
              height: 20,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.tune_rounded,
                    size: 15,
                    color: active ? AppColors.ivory : AppColors.secondaryOnDark,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    active ? 'Filters · $activeCount' : 'Filters',
                    style: CsFonts.sans(
                      color: active ? AppColors.ivory : AppColors.textOnDark,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
