import '../../../core/analytics/analytics_event.dart';
import '../../../core/analytics/screen_usage.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../core/widgets/app_network_image.dart';
import '../../../core/widgets/section_divider.dart';
import '../../../data/repositories/friend_activity_repository.dart';
import '../../../models/friend_venue_photo.dart';
import '../../../models/visit.dart';
import '../../photos/photo_viewer_screen.dart';

/// "From your friends" on Restaurant/Hotel Detail: photos friends took on
/// visits they shared with friends, each labelled with the friend's name.
/// Tapping a photo opens it full screen; tapping the name under it opens
/// that friend's visit.
///
/// Asked for by testers on 2026-11-29 ("dat wanneer je foto's beschikbaar
/// stelt voor vrienden dat vrienden die foto's ook zien als ze naar een
/// restaurant gaan"). No new permission: visits_read, photos_read and the
/// `visit_photos_read_friends` storage policy already let an accepted
/// friend see the photos of a visit marked `friends`, and nothing else.
///
/// These are members' photos, never the venue's. They stay in their own
/// section and never join the venue's gallery, cover or card photo
/// (CLAUDE.md, venue-supplied content).
///
/// Loads itself and renders nothing at all, divider included, until there
/// is at least one photo: never an empty state, never a spinner.
class VenueFriendsPhotos extends StatefulWidget {
  /// `restaurant` or `hotel`, as in `visits.entity_type`.
  final String entityType;
  final String entityId;

  /// Opens the friend's visit (VisitDetailScreen/StayDetailScreen); the
  /// venue page owns that, since it holds the Restaurant or Hotel.
  final ValueChanged<Visit> onOpenVisit;

  /// Test seam; defaults to
  /// [FriendActivityRepository.loadFriendPhotosAtVenue].
  final Future<FriendVenuePhotos> Function()? loadPhotos;

  const VenueFriendsPhotos({
    super.key,
    required this.entityType,
    required this.entityId,
    required this.onOpenVisit,
    this.loadPhotos,
  });

  static const double tileSize = 112;

  @override
  State<VenueFriendsPhotos> createState() => _VenueFriendsPhotosState();
}

class _VenueFriendsPhotosState extends State<VenueFriendsPhotos> {
  FriendVenuePhotos _photos = FriendVenuePhotos.empty;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final load =
          widget.loadPhotos ??
          () => FriendActivityRepository(Supabase.instance.client)
              .loadFriendPhotosAtVenue(
                entityType: widget.entityType,
                entityId: widget.entityId,
              );
      final photos = await load();
      if (mounted) setState(() => _photos = photos);
    } catch (_) {
      // Friends' photos are optional: a failure just leaves them out.
    }
  }

  void _openPhoto(int index) {
    trackFeatureUsed(AnalyticsEvent.friendPhotoOpened);
    _pushPhoto(index);
  }

  void _pushPhoto(int index) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => PhotoViewerScreen(
        photos: [for (final item in _photos.items) item.photo],
        urls: _photos.urls,
        initialIndex: index,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final items = _photos.items;
    if (items.isEmpty) return const SizedBox.shrink();
    // Tile plus the name line under it, at any text size.
    final rowHeight =
        VenueFriendsPhotos.tileSize +
        CsSpacing.xs +
        MediaQuery.textScalerOf(context).scale(22) +
        8;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionDivider(),
        Text(
          'FROM YOUR FRIENDS',
          style: CsTypography.eyebrow.copyWith(color: AppColors.taupe),
        ),
        const SizedBox(height: CsSpacing.md),
        SizedBox(
          height: rowHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: CsSpacing.sm),
            itemBuilder: (context, i) => _FriendPhotoTile(
              item: items[i],
              url: _photos.thumbnails[items[i].photo.storagePath],
              onOpenPhoto: () => _openPhoto(i),
              onOpenVisit: () => widget.onOpenVisit(items[i].visit),
            ),
          ),
        ),
      ],
    );
  }
}

class _FriendPhotoTile extends StatelessWidget {
  final FriendVenuePhoto item;
  final String? url;
  final VoidCallback onOpenPhoto;
  final VoidCallback onOpenVisit;

  const _FriendPhotoTile({
    required this.item,
    required this.url,
    required this.onOpenPhoto,
    required this.onOpenVisit,
  });

  @override
  Widget build(BuildContext context) {
    const size = VenueFriendsPhotos.tileSize;
    final name = item.friend.label;
    return SizedBox(
      width: size,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            button: true,
            label: 'Photo by $name',
            excludeSemantics: true,
            child: GestureDetector(
              onTap: onOpenPhoto,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(CsRadius.small),
                child: SizedBox(
                  width: size,
                  height: size,
                  child: url == null
                      ? const ColoredBox(color: AppColors.warmWhite)
                      : AppNetworkImage(
                          url!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              const ColoredBox(color: AppColors.warmWhite),
                        ),
                ),
              ),
            ),
          ),
          const SizedBox(height: CsSpacing.xs),
          Semantics(
            button: true,
            label: "Open $name's visit",
            excludeSemantics: true,
            child: InkWell(
              onTap: onOpenVisit,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CsTypography.metadata.copyWith(
                    color: AppColors.forestGreen,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
