import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_surface_context.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/cs_filter_chip.dart';
import '../../core/widgets/editorial_back_button.dart';
import 'fifty_best_hotel_guide_screen.dart';
import 'fifty_best_restaurant_guide_screen.dart';
import 'gault_millau_restaurant_guide_screen.dart';
import 'michelin_hotel_guide_screen.dart';
import 'michelin_restaurant_guide_screen.dart';
import 'selection_restaurant_guide_screen.dart';
import '../../data/repositories/vineyard_repository.dart';
import '../../models/vineyard_recognition.dart';
import '../vineyards/vineyards_screen.dart';
import 'shared_guide_restaurant_screen.dart';
import 'widgets/guide_destination_row.dart';
import 'widgets/guide_family_section.dart';

/// Guides — "Help me find something." The structured, reference-driven
/// counterpart to Explore's editorial "Inspire me." An editorial index of
/// the guide families Mantelier currently has real data for (Michelin,
/// The World's 50 Best, Gault&Millau) — never a settings menu, never a grid
/// of generic buttons, and never a family the app can't yet back with real
/// content. Gault&Millau (Step 2D) has exactly one destination,
/// Restaurants — no Hotels entry, since production's Gault&Millau data is
/// restaurant-only (see the Step 2D data audit). Germany remains deferred
/// and is never shown, even as a placeholder — see
/// RestaurantGaultMillauRepository.getCountries, which derives its country
/// list from data actually present, not a hardcoded launch-market list.
///
/// A real [Scaffold] of its own (TRIPS+GUIDES DEVICE-FIX PASS) — reached
/// via a direct [Navigator.push] from Explore's "Browse the Guides" row
/// (Navigation Step 1), which puts this screen's whole subtree in a NEW
/// route in the [Navigator]'s [Overlay], a sibling of — never a
/// descendant of — the calling screen's own Scaffold. A bare [ColoredBox]
/// here previously left every [Text] with no [Material] ancestor
/// anywhere above it (confirmed by an on-device A/B rebuild: identical
/// widgets, wrapped in a [Scaffold] vs. not, only underline when not),
/// which is what produced the faint underline artifact under "GUIDES",
/// its intro line and each family title — [GuideDestinationRow]'s own
/// labels were never affected, since that widget wraps its own local
/// [Material]. Matches [GuideCatalogueLayout]'s own established pattern.
///
/// Green Token Consistency Migration: AppColors.deepGreen, not
/// forestGreen — the canonical primary brand dark surface, matching
/// Explore/Passport/Event Detail's hero.
class GuidesScreen extends StatelessWidget {
  const GuidesScreen({super.key, this.loadClassificationSchemes});

  /// Which official classifications have estates (test seam). Defaults to
  /// reading `vineyard_recognitions`; empty on any failure.
  final Future<Set<String>> Function()? loadClassificationSchemes;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.deepGreen,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                CsSpacing.base,
                CsSpacing.xs,
                CsSpacing.base,
                0,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: EditorialBackButton(color: AppColors.ivory),
              ),
            ),
            Expanded(
              child: _GuidesBody(
                loadClassificationSchemes:
                    loadClassificationSchemes ?? _loadClassificationSchemes,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The schemes that have at least one estate; empty before the
/// recognitions migration, or without a connection, so the card stays away.
Future<Set<String>> _loadClassificationSchemes() async {
  try {
    final rows = await VineyardRepository(
      Supabase.instance.client,
    ).getRecognitions();
    return {for (final r in rows) r.scheme};
  } catch (_) {
    return const {};
  }
}

class _GuidesBody extends StatefulWidget {
  const _GuidesBody({required this.loadClassificationSchemes});

  final Future<Set<String>> Function() loadClassificationSchemes;

  @override
  State<_GuidesBody> createState() => _GuidesBodyState();
}

/// What the Guides page shows: one kind of place at a time (product
/// owner, 2026-12-02: "Misschien moet er wel een keuze komen voor hotels,
/// wijn, restaurants").
enum GuideKind {
  restaurants('Restaurants'),
  hotels('Hotels'),
  wine('Wine');

  const GuideKind(this.label);
  final String label;
}

class _GuidesBodyState extends State<_GuidesBody> {
  Set<String> _schemes = const {};
  GuideKind _kind = GuideKind.restaurants;

  @override
  void initState() {
    super.initState();
    widget.loadClassificationSchemes().then((schemes) {
      if (mounted) setState(() => _schemes = schemes);
    });
  }

  void _open(BuildContext context, Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  GuideDestinationRow _row(String label, String descriptor, Widget screen) =>
      GuideDestinationRow(
        surface: CsSurface.dark,
        label: label,
        descriptor: descriptor,
        onTap: () => _open(context, screen),
      );

  // Since 2026-12-02 each kind lists the guides themselves by name, under
  // a choice of Restaurants, Hotels and Wine, instead of every guide as an
  // ivory box with "Restaurants" and "Hotels" rows inside.
  List<Widget> _sections() => switch (_kind) {
    GuideKind.restaurants => [
      GuideFamilySection(
        destinations: [
          _row(
            'Mantelier Selection',
            'Chosen by our own editors.',
            const SelectionRestaurantGuideScreen(),
          ),
          _row(
            'MICHELIN Guide',
            "The world's most celebrated tables.",
            const MichelinRestaurantGuideScreen(),
          ),
          _row(
            "The World's 50 Best",
            'The restaurants shaping global dining.',
            const FiftyBestRestaurantGuideScreen(),
          ),
          _row(
            'Gault&Millau',
            'Distinctive restaurants recognised by Gault&Millau.',
            const GaultMillauRestaurantGuideScreen(),
          ),
          _row(
            'Guía Repsol',
            'Restaurants in Spain awarded Repsol Soles.',
            const SharedGuideRestaurantScreen(
              guideCode: 'guia_repsol',
              source: 'Guía Repsol',
              title: 'Restaurants',
              subtitle: 'Restaurants in Spain awarded Repsol Soles.',
            ),
          ),
        ],
      ),
      const SizedBox(height: CsSpacing.section),
      GuideFamilySection(
        title: 'Regional 50 Best',
        destinations: [
          for (final region in _regionalFiftyBest)
            _row(
              region.label,
              region.descriptor,
              SharedGuideRestaurantScreen(
                guideCode: region.guideCode,
                source: "The World's 50 Best",
                title: region.label,
                subtitle: region.descriptor,
              ),
            ),
        ],
      ),
    ],
    GuideKind.hotels => [
      GuideFamilySection(
        destinations: [
          _row(
            'MICHELIN Guide',
            'Exceptional stays recognised with Michelin Keys.',
            const MichelinHotelGuideScreen(),
          ),
          _row(
            "The World's 50 Best",
            "The world's most remarkable stays.",
            const FiftyBestHotelGuideScreen(),
          ),
        ],
      ),
    ],
    GuideKind.wine => [
      GuideFamilySection(
        destinations: [
          _row(
            "The World's 50 Best",
            "The World's 50 Best Vineyards, estate by estate.",
            const VineyardsScreen(),
          ),
        ],
      ),
      if (_classifications.isNotEmpty) ...[
        const SizedBox(height: CsSpacing.section),
        GuideFamilySection(
          title: 'Bordeaux classifications',
          destinations: [
            for (final scheme in _classifications)
              _row(
                scheme.label,
                scheme.descriptor,
                VineyardsScreen(scheme: scheme),
              ),
          ],
        ),
      ],
    ],
  };

  List<RecognitionScheme> get _classifications => [
    for (final scheme in bordeauxClassifications)
      if (_schemes.contains(scheme.code)) scheme,
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        CsSpacing.pageHorizontal,
        CsSpacing.sm,
        CsSpacing.pageHorizontal,
        CsSpacing.hero,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _GuidesHeader(),
          const SizedBox(height: CsSpacing.xl),
          Wrap(
            spacing: CsSpacing.sm,
            runSpacing: CsSpacing.sm,
            children: [
              for (final kind in GuideKind.values)
                CsFilterChip(
                  label: kind.label,
                  selected: kind == _kind,
                  onTap: () => setState(() => _kind = kind),
                ),
            ],
          ),
          const SizedBox(height: CsSpacing.xl),
          ..._sections(),
        ],
      ),
    );
  }
}

const _regionalFiftyBest = [
  (
    guideCode: 'asia_50_best',
    label: 'Asia',
    descriptor: "Asia's 50 Best Restaurants.",
  ),
  (
    guideCode: 'latin_america_50_best',
    label: 'Latin America',
    descriptor: "Latin America's 50 Best Restaurants.",
  ),
  (
    guideCode: 'north_america_50_best',
    label: 'North America',
    descriptor: "North America's 50 Best Restaurants.",
  ),
];

// ── Editorial header ────────────────────────────────────────────────────

class _GuidesHeader extends StatelessWidget {
  const _GuidesHeader();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Guides',
        style: CsTypography.screenTitle.copyWith(color: AppColors.ivory),
      ),
      const SizedBox(height: CsSpacing.xs),
      Text(
        'Exceptional places, recognised by the world\'s leading guides.',
        style: CsTypography.body.copyWith(color: AppColors.secondaryOnDark),
      ),
    ],
  );
}
