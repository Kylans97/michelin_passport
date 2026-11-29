import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../core/widgets/cs_header_drawing.dart';
import '../../../core/widgets/key_row.dart';
import '../../../core/widgets/star_row.dart';
import '../../../models/event.dart';
import '../../../models/hotel.dart';
import '../../../models/passport_venue.dart';
import '../../../models/restaurant.dart';
import '../../events/event_date_format.dart';
import '../discovery_selectors.dart'
    show FreshFindItem, FreshFindRestaurant, FreshFindHotel, FreshFindEvent;
import '../../../core/widgets/framed_image.dart';
import '../../../models/photo_framing.dart';
import '../../../core/widgets/app_network_image.dart';
import '../../../core/analytics/analytics_properties.dart';
import '../../../core/analytics/impressions.dart';
import '../../events/widgets/event_status_badges.dart';

String _locationOf({required String flagEmoji, required String cityName}) =>
    [if (flagEmoji.isNotEmpty) flagEmoji, cityName].join('  ');

/// The single large card leading "WHAT'S ON" — the soonest upcoming,
/// non-cancelled event (see [selectFeaturedEvent] in
/// ../discovery_selectors.dart). A real photo when [Event.imageUrl] is
/// populated, otherwise the branded [CsImagePlaceholder] — same fallback
/// EventCard already uses, just at a larger, more editorial scale here.
///
/// Deliberately leaves room to grow: a future "8 interested · 3 friends
/// going" line (see the task's event-social-readiness note) would slot in
/// directly below the date/location block as one more line in the same
/// Column, without restructuring anything above it. No placeholder or fake
/// count is rendered for that today.
class ExploreFeaturedEventCard extends StatelessWidget {
  final Event event;
  final VoidCallback onTap;

  const ExploreFeaturedEventCard({
    super.key,
    required this.event,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    trackImpression(
      AnalyticsEntityType.event,
      event.id,
      ImpressionSurface.explore,
    );
    final location = [
      if (event.city != null && event.city!.isNotEmpty) event.city!,
      event.countryCode,
    ].join(', ');

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(CsRadius.card),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.ivory,
            borderRadius: BorderRadius.circular(CsRadius.card),
            border: Border.all(color: AppColors.subtleBorderLight, width: 0.5),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: _DiscoveryImage(
                  imageUrl: event.imageUrl,
                  drawing: HeaderDrawing.event(event.id, event.eventType),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(CsSpacing.cardPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            event.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: CsTypography.placeTitle,
                          ),
                        ),
                        if (event.isCancelled) ...[
                          const SizedBox(width: CsSpacing.sm),
                          const _CancelledBadge(),
                        ],
                      ],
                    ),
                    const SizedBox(height: CsSpacing.xs),
                    Text(
                      formatEventDateRange(event),
                      style: CsTypography.metadata,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      location,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CsTypography.metadata,
                    ),
                    if (eventStatusLabels(event).isNotEmpty) ...[
                      const SizedBox(height: CsSpacing.sm),
                      EventStatusBadges(event: event),
                    ],
                    if (event.isFreeEntry) ...[
                      const SizedBox(height: CsSpacing.sm),
                      const _FreeEntryBadge(),
                    ],
                    // A future attendance line ("8 interested · 3 friends
                    // going") would be one more Text/Row here — see this
                    // widget's own doc comment.
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Shared image slot for every discovery card in this file (event, "Worth
// the Journey", "Stay a Little Longer", Fresh Finds) — a real photo via
// Image.network when [imageUrl] is populated, the place's line drawing
// ([CsHeaderDrawing]) otherwise or on a failed load. Not VenueThumbnail itself: these cards each
// have their own AspectRatio/fixed-size frame rather than VenueThumbnail's
// own fixed square/rect shape.
class _DiscoveryImage extends StatelessWidget {
  final String? imageUrl;
  final HeaderDrawing drawing;
  final PhotoFraming framing;
  const _DiscoveryImage({
    required this.imageUrl,
    required this.drawing,
    this.framing = PhotoFraming.center,
  });

  @override
  Widget build(BuildContext context) {
    if (imageUrl == null || imageUrl!.isEmpty) {
      return CsHeaderDrawing(drawing: drawing);
    }
    return FramedImage(
      framing: framing,
      builder: (alignment) => AppNetworkImage(
        imageUrl!,
        zoom: framing.zoom,
        fit: BoxFit.cover,
        alignment: alignment,
        errorBuilder: (_, _, _) => CsHeaderDrawing(drawing: drawing),
      ),
    );
  }
}

class _FreeEntryBadge extends StatelessWidget {
  const _FreeEntryBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: AppColors.deepGreen.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(CsRadius.pill),
      border: Border.all(color: AppColors.deepGreen.withValues(alpha: 0.25)),
    ),
    child: Text(
      'FREE ENTRY',
      style: CsTypography.eyebrow.copyWith(
        color: AppColors.deepGreen,
        fontSize: 11,
        letterSpacing: 0.6,
      ),
    ),
  );
}

class _CancelledBadge extends StatelessWidget {
  const _CancelledBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: AppColors.error.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(CsRadius.pill),
      border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
    ),
    child: Text(
      'CANCELLED',
      style: CsTypography.eyebrow.copyWith(
        color: AppColors.error,
        fontSize: 11,
        letterSpacing: 0.6,
      ),
    ),
  );
}

/// One "Worth the Journey" card — image on top, content below. Fixed width
/// for a horizontally-scrolling row. Shows only what's essential for a
/// discovery browse (name, location, Michelin distinction, World's 50 Best
/// where genuinely relevant) — never a dense catalogue-row treatment.
/// The Selection's name in the app. The brand name is still being
/// settled, so it lives in this one constant and never in an identifier
/// or the database.
const mantelierSelectionLabel = 'Mantelier Selection';

class ExploreDiscoveryRestaurantCard extends StatelessWidget {
  final Restaurant restaurant;
  final VoidCallback onTap;

  /// In our own editorial Selection — shown as a "Mantelier Selection"
  /// line when there's no star or World's 50 Best rank to show instead.
  /// Forest green, never gold: editorial judgement, not an award.
  final bool inSelection;

  /// Why this card is here for this member ("For your trip to Lisbon in
  /// March"), one quiet line under everything else. Null shows nothing.
  final String? reason;

  static const double width = 200;

  const ExploreDiscoveryRestaurantCard({
    super.key,
    required this.restaurant,
    required this.onTap,
    this.inSelection = false,
    this.reason,
  });

  @override
  Widget build(BuildContext context) {
    trackImpression(
      AnalyticsEntityType.restaurant,
      restaurant.id,
      ImpressionSurface.explore,
    );
    final location = _locationOf(
      flagEmoji: restaurant.flagEmoji,
      cityName: restaurant.cityName,
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(CsRadius.card),
        child: Container(
          width: width,
          decoration: BoxDecoration(
            color: AppColors.ivory,
            borderRadius: BorderRadius.circular(CsRadius.card),
            border: Border.all(color: AppColors.subtleBorderLight, width: 0.5),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 4 / 3,
                child: _DiscoveryImage(
                  imageUrl: restaurant.cardImageUrl,
                  drawing: HeaderDrawing.restaurant(restaurant.id),
                  framing: restaurant.cardFraming,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(CsSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      restaurant.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CsTypography.bodyMedium,
                    ),
                    const SizedBox(height: 2),
                    if (location.isNotEmpty)
                      Text(
                        location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CsTypography.metadata,
                      ),
                    if (restaurant.hasMichelinStar) ...[
                      const SizedBox(height: CsSpacing.xs),
                      StarRow(count: restaurant.michelinStars!, size: 12),
                    ] else if (restaurant.isWorlds50Best) ...[
                      const SizedBox(height: CsSpacing.xs),
                      Text(
                        "World's 50 Best · #${restaurant.worlds50BestRank}",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CsTypography.metadata.copyWith(
                          color: AppColors.mutedBrassOnLight,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ] else if (inSelection) ...[
                      const SizedBox(height: CsSpacing.xs),
                      Text(
                        mantelierSelectionLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CsTypography.metadata.copyWith(
                          color: AppColors.forestGreen,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    if (reason != null) _PersonalReasonLine(reason!),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One "Stay a Little Longer" card — a horizontal row layout (image left,
/// content right) rather than "Worth the Journey"'s image-on-top layout,
/// so the two discovery sections read as visually distinct even though
/// both are horizontally-scrolling rows of ivory cards.
class ExploreDiscoveryHotelCard extends StatelessWidget {
  final Hotel hotel;
  final VoidCallback onTap;

  /// Why this card is here for this member; see
  /// [ExploreDiscoveryRestaurantCard.reason].
  final String? reason;

  static const double width = 240;

  const ExploreDiscoveryHotelCard({
    super.key,
    required this.hotel,
    required this.onTap,
    this.reason,
  });

  @override
  Widget build(BuildContext context) {
    trackImpression(
      AnalyticsEntityType.hotel,
      hotel.id,
      ImpressionSurface.explore,
    );
    final location = _locationOf(
      flagEmoji: hotel.flagEmoji,
      cityName: hotel.cityName,
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(CsRadius.card),
        child: Container(
          width: width,
          padding: const EdgeInsets.all(CsSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.ivory,
            borderRadius: BorderRadius.circular(CsRadius.card),
            border: Border.all(color: AppColors.subtleBorderLight, width: 0.5),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.all(
                  Radius.circular(CsRadius.medium),
                ),
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: _DiscoveryImage(
                    imageUrl: hotel.cardImageUrl,
                    drawing: HeaderDrawing.hotel(hotel.id),
                    framing: hotel.cardFraming,
                  ),
                ),
              ),
              const SizedBox(width: CsSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hotel.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CsTypography.bodyMedium,
                    ),
                    const SizedBox(height: 2),
                    if (location.isNotEmpty)
                      Text(
                        location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CsTypography.metadata,
                      ),
                    if (hotel.hasMichelinKeys) ...[
                      const SizedBox(height: CsSpacing.xs),
                      KeyRow(count: hotel.michelinKeys!, size: 12),
                    ] else if (hotel.isWorlds50Best) ...[
                      const SizedBox(height: CsSpacing.xs),
                      Text(
                        "World's 50 Best · #${hotel.worlds50BestRank}",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CsTypography.metadata.copyWith(
                          color: AppColors.mutedBrassOnLight,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    if (reason != null) _PersonalReasonLine(reason!),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A "Fresh Finds" card — one restaurant, hotel, or event, sourced from a
/// missing-listing report (see [FreshFindItem]/selectFreshFinds in
/// discovery_selectors.dart). Deliberately its own single compact shape
/// rather than reusing [ExploreDiscoveryRestaurantCard]/
/// [ExploreDiscoveryHotelCard]/[ExploreFeaturedEventCard] directly: those
/// three have different widths/heights/layouts (image-top vs image-left
/// vs full-width hero), and mixing them in one horizontal row would read
/// as visually inconsistent — a Fresh Finds row is explicitly a single
/// feed of "what changed," not three different card languages side by
/// side. Same width as [ExploreDiscoveryRestaurantCard] so it sits
/// comfortably in the same kind of horizontal row. Shows a type tag
/// (RESTAURANT/HOTEL/EVENT) instead of a stars/Keys/rank line — a
/// freshly-added venue is, by definition, unlikely to have that
/// recognition yet, and the type tag is what actually varies across a
/// mixed-type row.
class ExploreFreshFindCard extends StatelessWidget {
  final FreshFindItem item;
  final VoidCallback onTap;

  static const double width = 200;

  const ExploreFreshFindCard({
    super.key,
    required this.item,
    required this.onTap,
  });

  String get _typeTag => switch (item) {
    FreshFindRestaurant() => 'RESTAURANT',
    FreshFindHotel() => 'HOTEL',
    FreshFindEvent() => 'EVENT',
  };

  @override
  Widget build(BuildContext context) {
    switch (item) {
      case FreshFindRestaurant(:final restaurant):
        trackImpression(
          AnalyticsEntityType.restaurant,
          restaurant.id,
          ImpressionSurface.explore,
        );
      case FreshFindHotel(:final hotel):
        trackImpression(
          AnalyticsEntityType.hotel,
          hotel.id,
          ImpressionSurface.explore,
        );
      case FreshFindEvent(:final event):
        trackImpression(
          AnalyticsEntityType.event,
          event.id,
          ImpressionSurface.explore,
        );
    }
    final location = _locationOf(
      flagEmoji: item.flagEmoji,
      cityName: item.cityName,
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(CsRadius.card),
        child: Container(
          width: width,
          decoration: BoxDecoration(
            color: AppColors.ivory,
            borderRadius: BorderRadius.circular(CsRadius.card),
            border: Border.all(color: AppColors.subtleBorderLight, width: 0.5),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 4 / 3,
                child: _DiscoveryImage(
                  imageUrl: item.cardImageUrl,
                  drawing: switch (item) {
                    FreshFindRestaurant(:final restaurant) =>
                      HeaderDrawing.restaurant(restaurant.id),
                    FreshFindHotel(:final hotel) => HeaderDrawing.hotel(
                      hotel.id,
                    ),
                    FreshFindEvent(:final event) => HeaderDrawing.event(
                      event.id,
                      event.eventType,
                    ),
                  },
                  framing: item.cardFraming,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(CsSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _typeTag,
                      style: CsTypography.eyebrow.copyWith(
                        color: AppColors.mutedBrassOnLight,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CsTypography.bodyMedium,
                    ),
                    const SizedBox(height: 2),
                    if (location.isNotEmpty)
                      Text(
                        location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CsTypography.metadata,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One card in Explore's social sections ("From your friends", "Your
/// friends' favourites", "Popular with members"): the same shape as
/// [ExploreDiscoveryRestaurantCard], for a restaurant or a hotel, with one
/// line saying why it is here ([note]) in place of the award line.
///
/// [photoUrl] is a friend's own visit photo on "From your friends"; it
/// stays on this card and never becomes the venue's photo anywhere else.
/// Without one, the venue's card photo, else its line drawing.
class ExploreSocialVenueCard extends StatelessWidget {
  final PassportVenue venue;
  final String note;
  final String? photoUrl;
  final VoidCallback onTap;

  /// A second, quiet line under [note]: why it stands out ("Most saved
  /// by members"). Null shows nothing.
  final String? detail;

  static const double width = ExploreDiscoveryRestaurantCard.width;

  const ExploreSocialVenueCard({
    super.key,
    required this.venue,
    required this.note,
    required this.onTap,
    this.photoUrl,
    this.detail,
  });

  @override
  Widget build(BuildContext context) {
    final (location, drawing) = switch (venue) {
      RestaurantVenue(:final restaurant) => (
        _locationOf(
          flagEmoji: restaurant.flagEmoji,
          cityName: restaurant.cityName,
        ),
        HeaderDrawing.restaurant(restaurant.id),
      ),
      HotelVenue(:final hotel) => (
        _locationOf(flagEmoji: hotel.flagEmoji, cityName: hotel.cityName),
        HeaderDrawing.hotel(hotel.id),
      ),
    };
    switch (venue) {
      case RestaurantVenue(:final restaurant):
        trackImpression(
          AnalyticsEntityType.restaurant,
          restaurant.id,
          ImpressionSurface.explore,
        );
      case HotelVenue(:final hotel):
        trackImpression(
          AnalyticsEntityType.hotel,
          hotel.id,
          ImpressionSurface.explore,
        );
    }
    final ownPhoto = photoUrl;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(CsRadius.card),
        child: Container(
          width: width,
          decoration: BoxDecoration(
            color: AppColors.ivory,
            borderRadius: BorderRadius.circular(CsRadius.card),
            border: Border.all(color: AppColors.subtleBorderLight, width: 0.5),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 4 / 3,
                child: ownPhoto != null
                    ? _DiscoveryImage(imageUrl: ownPhoto, drawing: drawing)
                    : _DiscoveryImage(
                        imageUrl: venue.cardImageUrl,
                        drawing: drawing,
                        framing: venue.cardFraming,
                      ),
              ),
              Padding(
                padding: const EdgeInsets.all(CsSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      venue.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CsTypography.bodyMedium,
                    ),
                    const SizedBox(height: 2),
                    if (location.isNotEmpty)
                      Text(
                        location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CsTypography.metadata,
                      ),
                    const SizedBox(height: CsSpacing.xs),
                    Text(
                      note,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CsTypography.metadata.copyWith(
                        color: AppColors.forestGreen,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (detail != null) _PersonalReasonLine(detail!),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The one quiet line saying why a card is here for this member: forest
/// green, never gold (it is not an award), one line, no badge.
class _PersonalReasonLine extends StatelessWidget {
  final String text;
  const _PersonalReasonLine(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: CsSpacing.xs),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: CsTypography.metadata.copyWith(
        color: AppColors.forestGreen,
        fontStyle: FontStyle.italic,
      ),
    ),
  );
}
