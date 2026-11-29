import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../core/widgets/cs_header_drawing.dart';
import '../../../core/widgets/venue_thumbnail.dart';
import '../../../models/member_list.dart';
import '../../../models/photo_framing.dart';

/// One list in an overview, on the deep green: its first photo, its
/// title and one quiet line ("12 places · Your friends", or "Elise ·
/// 12 places" for someone else's).
class MemberListTile extends StatelessWidget {
  final MemberListSummary list;
  final VoidCallback onTap;

  /// On ivory (a friend's profile) rather than the deep green.
  final bool onLight;

  const MemberListTile({
    super.key,
    required this.list,
    required this.onTap,
    this.onLight = false,
  });

  static String placesLabel(int count) =>
      count == 1 ? '1 place' : '$count places';

  String get _meta {
    final places = placesLabel(list.itemCount);
    if (list.visibility != null) return '$places · ${list.visibility!.label}';
    final owner = list.ownerName;
    return owner == null || owner.isEmpty ? places : '$owner · $places';
  }

  @override
  Widget build(BuildContext context) {
    final cover = list.cover;
    final titleColor = onLight ? AppColors.forestGreen : AppColors.textOnDark;
    final metaColor = onLight ? AppColors.taupe : AppColors.secondaryOnDark;
    return Semantics(
      button: true,
      label: '${list.title}, $_meta',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: CsSpacing.sm),
          child: Row(
            children: [
              VenueThumbnail(
                imageUrl: cover?.photoUrl,
                size: 60,
                framing: cover?.framing ?? PhotoFraming.center,
                drawing: cover == null
                    ? HeaderDrawing.restaurant(list.id)
                    : cover.entityType == 'hotel'
                    ? HeaderDrawing.hotel(cover.entityId)
                    : HeaderDrawing.restaurant(cover.entityId),
              ),
              const SizedBox(width: CsSpacing.base),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      list.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CsTypography.placeTitle.copyWith(
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CsTypography.metadata.copyWith(color: metaColor),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: metaColor),
            ],
          ),
        ),
      ),
    );
  }
}
