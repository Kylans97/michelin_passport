import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../core/widgets/cs_header_drawing.dart';
import '../../../core/widgets/key_row.dart';
import '../../../core/widgets/star_row.dart';
import '../../../core/widgets/venue_thumbnail.dart';
import '../../../data/repositories/chapeau_repository.dart';
import '../../../models/event.dart' show EventType;
import '../../../models/group.dart';
import '../../community/widgets/chapeau_button.dart';

/// One post in a group's feed, on the deep green: who shared it and
/// when, their note, then what they shared as a calm ivory card that opens
/// its real page, and the Chapeau line under it.
class GroupPostCard extends StatelessWidget {
  const GroupPostCard({
    super.key,
    required this.post,
    required this.onOpen,
    this.onTapAuthor,
    this.onDelete,
    this.photoUrls = const {},
    this.chapeaus,
    this.now,
  });

  final GroupPost post;
  final VoidCallback onOpen;
  final VoidCallback? onTapAuthor;

  /// The poster's or the group creator's "Remove". Null hides it.
  final VoidCallback? onDelete;

  /// Signed URLs for [GroupPost.photoPaths], path to URL.
  final Map<String, String> photoUrls;

  /// For tests: the Chapeau repository the button reads.
  final ChapeauRepository? chapeaus;

  /// For tests: the moment ages are measured from.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final note = post.note?.trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: CsSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: onTapAuthor,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: post.authorName,
                          style: CsTypography.bodyMedium.copyWith(
                            color: AppColors.ivory,
                          ),
                        ),
                        TextSpan(
                          text: '  ${postAge(post.createdAt, now: now)}',
                          style: CsTypography.metadata.copyWith(
                            color: AppColors.secondaryOnDark,
                          ),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              if (onDelete != null)
                IconButton(
                  onPressed: onDelete,
                  tooltip: 'Remove from the group',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.more_horiz_rounded),
                  color: AppColors.secondaryOnDark,
                ),
            ],
          ),
          if (note != null && note.isNotEmpty) ...[
            const SizedBox(height: CsSpacing.xs),
            Text(
              note,
              style: CsTypography.reading.copyWith(color: AppColors.ivory),
            ),
          ],
          const SizedBox(height: CsSpacing.sm),
          _SubjectCard(post: post, onTap: onOpen, photoUrls: photoUrls),
          const SizedBox(height: CsSpacing.xs),
          ChapeauButton(
            subject: ChapeauSubject.groupPost,
            subjectId: post.id,
            repository: chapeaus,
          ),
        ],
      ),
    );
  }
}

class _SubjectCard extends StatelessWidget {
  const _SubjectCard({
    required this.post,
    required this.onTap,
    required this.photoUrls,
  });

  final GroupPost post;
  final VoidCallback onTap;
  final Map<String, String> photoUrls;

  HeaderDrawing get _drawing => switch (post.kind) {
    GroupPostKind.hotel => HeaderDrawing.hotel(post.subjectId),
    GroupPostKind.event => HeaderDrawing.event(
      post.subjectId,
      EventType.dinner,
    ),
    GroupPostKind.wine => HeaderDrawing.vineyard(post.subjectId),
    GroupPostKind.visit =>
      post.entityType == 'hotel'
          ? HeaderDrawing.hotel(post.entityId ?? post.subjectId)
          : HeaderDrawing.restaurant(post.entityId ?? post.subjectId),
    GroupPostKind.restaurant => HeaderDrawing.restaurant(post.subjectId),
  };

  String? get _eyebrow => switch (post.kind) {
    GroupPostKind.event => 'EVENT',
    GroupPostKind.visit => post.entityType == 'hotel' ? 'A STAY' : 'AN EVENING',
    GroupPostKind.wine => 'A WINE',
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final stars = post.michelinStars ?? 0;
    final keys = post.michelinKeys ?? 0;
    final subtitle = post.subtitle;
    final eyebrow = _eyebrow;
    final visitNote = post.visitNote;
    final verdict = post.wineVerdict;
    final tasting = post.tastingNote;
    final photos = [
      for (final p in post.photoPaths)
        if (photoUrls[p] case final String url) url,
    ];
    final firstPhoto = photos.isEmpty ? null : photos.first;
    return Material(
      color: AppColors.ivory,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: post.isAvailable ? onTap : null,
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
                    imageUrl: post.kind == GroupPostKind.visit
                        ? firstPhoto
                        : post.photoUrl,
                    size: 64,
                    framing: post.framing,
                    drawing: _drawing,
                  ),
                  const SizedBox(width: CsSpacing.base),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (eyebrow != null) ...[
                          Text(
                            eyebrow,
                            style: CsTypography.eyebrow.copyWith(
                              color: AppColors.taupe,
                            ),
                          ),
                          const SizedBox(height: 2),
                        ],
                        Text(
                          post.title,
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
                        if (subtitle != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: CsTypography.metadata.copyWith(
                              color: AppColors.taupe,
                            ),
                          ),
                        ],
                        if (verdict != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            verdict,
                            style: CsTypography.metadata.copyWith(
                              color: AppColors.forestGreen,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              for (final text in [visitNote, tasting])
                if (text != null && text.isNotEmpty) ...[
                  const SizedBox(height: CsSpacing.sm),
                  Text(
                    text,
                    style: CsTypography.reading.copyWith(
                      color: AppColors.charcoal,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              if (photos.length > 1) ...[
                const SizedBox(height: CsSpacing.sm),
                SizedBox(
                  height: 72,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: photos.length - 1,
                    separatorBuilder: (_, _) =>
                        const SizedBox(width: CsSpacing.xs),
                    itemBuilder: (_, i) =>
                        VenueThumbnail(imageUrl: photos[i + 1], size: 72),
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
