import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../core/widgets/venue_visit_row.dart' show formatVenueVisitDate;
import '../../../data/repositories/visit_wine_repository.dart';
import '../../../models/my_wines_map.dart';
import '../../../models/wine_atlas.dart';
import '../../vineyards/vineyard_detail_screen.dart';
import '../../visits/widgets/visit_wines.dart' show WineRow;

/// Tapping a region on the My wines globe (product owner, 2026-11-29):
/// the glasses from there, by village, newest first; each opens its
/// estate. The region's grapes page is one tap further, at the bottom.
Future<void> showMyWinesRegionSheet(
  BuildContext context, {
  required WineRegion region,
  required List<MyWinesVillage> villages,
  required VoidCallback onOpenRegion,
  String? ownerName,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: AppColors.background,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
  ),
  builder: (sheetContext) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.55,
    minChildSize: 0.35,
    maxChildSize: 0.94,
    builder: (_, controller) => MyWinesRegionDetail(
      region: region,
      villages: villages,
      ownerName: ownerName,
      scrollController: controller,
      onOpenRegion: () {
        Navigator.pop(sheetContext);
        onOpenRegion();
      },
    ),
  ),
);

class MyWinesRegionDetail extends StatelessWidget {
  final WineRegion region;
  final List<MyWinesVillage> villages;
  final VoidCallback onOpenRegion;

  /// Set on a friend's globe: the heading names them.
  final String? ownerName;
  final ScrollController? scrollController;

  const MyWinesRegionDetail({
    super.key,
    required this.region,
    required this.villages,
    required this.onOpenRegion,
    this.ownerName,
    this.scrollController,
  });

  int get _count =>
      [for (final v in villages) v.wines.length].fold(0, (a, b) => a + b);

  void _openEstate(BuildContext context, CellarWine wine) {
    final id = wine.wine.vineyardId;
    if (id == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => VineyardDetailScreen(vineyardId: id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final country = region.countryName ?? region.countryCode;
    final glasses = _count == 1 ? '1 wine' : '$_count wines';
    final whose = ownerName == null ? 'Your' : "$ownerName's";
    // Village headings only when they tell something: more than one
    // group, or one named village.
    final showHeadings = villages.length > 1 || villages.first.code != null;
    final withYear = villages.any(
      (v) => v.wines.any((w) => w.wine.yearLabel != null),
    );
    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(
        CsSpacing.pageHorizontal,
        CsSpacing.md,
        CsSpacing.pageHorizontal,
        CsSpacing.hero,
      ),
      children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.subtleBorderLight,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: CsSpacing.lg),
        Text(
          '${whose.toUpperCase()} GLASSES · ${country.toUpperCase()}',
          style: CsTypography.eyebrow.copyWith(color: AppColors.claret),
        ),
        const SizedBox(height: CsSpacing.xs),
        Text(
          region.name,
          style: CsTypography.screenTitle.copyWith(
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: CsSpacing.xs),
        Text(
          glasses,
          style: CsTypography.body.copyWith(color: AppColors.taupe),
        ),
        for (final village in villages) ...[
          if (showHeadings)
            Padding(
              padding: const EdgeInsets.only(
                top: CsSpacing.lg,
                bottom: CsSpacing.xs,
              ),
              child: Text(
                (village.name ?? 'Elsewhere in ${region.name}').toUpperCase(),
                style: CsTypography.eyebrow.copyWith(color: AppColors.taupe),
              ),
            )
          else
            const SizedBox(height: CsSpacing.md),
          for (final wine in village.wines)
            WineRow(
              wine: wine.wine,
              showYearColumn: withYear,
              detail: wine.date == null
                  ? null
                  : formatVenueVisitDate(wine.date!),
              onTap: () => _openEstate(context, wine),
            ),
        ],
        const SizedBox(height: CsSpacing.lg),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: onOpenRegion,
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            child: Text(
              'About ${region.name}: its grapes and how they taste',
              style: CsTypography.bodyMedium.copyWith(color: AppColors.claret),
            ),
          ),
        ),
      ],
    );
  }
}
