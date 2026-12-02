import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../core/widgets/venue_thumbnail.dart';
import '../../../core/widgets/cs_header_drawing.dart';
import '../../../models/photo_framing.dart';

/// One row of a personal ranking (Passport's own Ranking, and a friend's
/// verdicts on their profile): rank in the serif, the place's photo or
/// drawing, its name, stars or Keys before the city, and the score on the
/// right. Since 2026-12-02 the same numbered row on the green as the
/// Community ranking, with a hairline above each, instead of an ivory card
/// with the image down its left edge and a rank badge on it: two rankings
/// in the app now read as one kind of list. The name and props stay, so
/// every caller is unchanged. [rank] must always be the venue's actual
/// position in the caller's already-sorted ranking, never invented.
class RankingEditorialCard extends StatelessWidget {
  /// Null for a list that isn't a ranking (Friend Profile's verdicts):
  /// the row then has no rank column.
  final int? rank;
  final String? imageUrl;
  final PhotoFraming imageFraming;

  /// Shown in place of a missing photo, see [VenueThumbnail.drawing].
  final HeaderDrawing? drawing;
  final String title;
  final String subtitle;
  final Widget? recognition;

  /// Null when there is no score to show (an unrated visit): the right
  /// side then holds [visitText] alone, never a fabricated number.
  final String? scoreText;
  final String visitText;
  final VoidCallback onTap;

  const RankingEditorialCard({
    super.key,
    this.rank,
    required this.imageUrl,
    this.imageFraming = PhotoFraming.center,
    this.drawing,
    required this.title,
    required this.subtitle,
    this.recognition,
    required this.scoreText,
    required this.visitText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final meta = CsTypography.metadata.copyWith(
      color: AppColors.secondaryOnDark,
    );
    return Semantics(
      button: true,
      label: [
        if (rank != null) 'Number $rank',
        title,
        subtitle,
        if (scoreText != null) 'score $scoreText',
        visitText,
      ].join(', '),
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.hairlineOnGreen)),
          ),
          padding: const EdgeInsets.symmetric(vertical: CsSpacing.md),
          child: Row(
            children: [
              if (rank != null)
                SizedBox(
                  width: 28,
                  child: Text(
                    '$rank',
                    style: CsTypography.placeTitle.copyWith(
                      color: AppColors.secondaryOnDark,
                    ),
                  ),
                ),
              VenueThumbnail(
                imageUrl: imageUrl,
                framing: imageFraming,
                drawing: drawing,
                size: 52,
              ),
              const SizedBox(width: CsSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CsTypography.placeTitle.copyWith(
                        color: AppColors.ivory,
                        fontSize: 16.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        if (recognition case final r?) ...[
                          r,
                          const SizedBox(width: CsSpacing.sm),
                        ],
                        Flexible(
                          child: Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: meta,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: CsSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (scoreText case final score?)
                    Text(
                      score,
                      style: CsTypography.editorialTitle(
                        size: 20,
                      ).copyWith(color: AppColors.ivory),
                    ),
                  Text(visitText, style: meta.copyWith(fontSize: 11)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
