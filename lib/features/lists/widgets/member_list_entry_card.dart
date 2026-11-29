import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../core/widgets/cs_header_drawing.dart';
import '../../../core/widgets/key_row.dart';
import '../../../core/widgets/star_row.dart';
import '../../../core/widgets/venue_thumbnail.dart';
import '../../../models/member_list.dart';

/// One restaurant or hotel on a list: an ivory card on the deep green
/// with its card photo, name, stars or Keys (gold, the only gold here),
/// place, and the maker's note under it.
class MemberListEntryCard extends StatelessWidget {
  final MemberListEntry entry;
  final VoidCallback? onTap;

  /// The owner's "..." on the card: edit the note, remove. Null hides it.
  final VoidCallback? onMore;

  /// Shown at the end while reordering, in place of [onMore].
  final Widget? dragHandle;

  const MemberListEntryCard({
    super.key,
    required this.entry,
    this.onTap,
    this.onMore,
    this.dragHandle,
  });

  @override
  Widget build(BuildContext context) {
    final stars = entry.michelinStars ?? 0;
    final keys = entry.michelinKeys ?? 0;
    final note = entry.note;
    return Material(
      color: AppColors.ivory,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(CsSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  VenueThumbnail(
                    imageUrl: entry.photoUrl,
                    size: 64,
                    framing: entry.framing,
                    drawing: entry.isHotel
                        ? HeaderDrawing.hotel(entry.entityId)
                        : HeaderDrawing.restaurant(entry.entityId),
                  ),
                  const SizedBox(width: CsSpacing.base),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: CsTypography.placeTitle.copyWith(
                            color: AppColors.forestGreen,
                          ),
                        ),
                        if (stars > 0 || keys > 0) ...[
                          const SizedBox(height: 4),
                          if (stars > 0)
                            StarRow(count: stars, size: 12)
                          else
                            KeyRow(count: keys, size: 12),
                        ],
                        if (entry.place.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            entry.place,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CsTypography.metadata.copyWith(
                              color: AppColors.taupe,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (dragHandle != null)
                    dragHandle!
                  else if (onMore != null)
                    IconButton(
                      onPressed: onMore,
                      tooltip: 'Note or remove',
                      icon: const Icon(Icons.more_horiz_rounded),
                      color: AppColors.taupe,
                    ),
                ],
              ),
              if (note != null && note.isNotEmpty) ...[
                const SizedBox(height: CsSpacing.sm),
                Text(
                  note,
                  style: CsTypography.reading.copyWith(
                    color: AppColors.charcoal,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
