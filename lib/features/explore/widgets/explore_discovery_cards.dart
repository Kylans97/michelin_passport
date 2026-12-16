import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../core/widgets/cs_header_drawing.dart';
import '../../../core/widgets/key_row.dart';
import '../../../core/widgets/star_row.dart';
import '../../../models/event.dart';
import '../../../models/passport_venue.dart';
import '../../events/event_date_format.dart';
import '../discovery_selectors.dart'
    show FreshFindItem, FreshFindRestaurant, FreshFindHotel, FreshFindEvent;
import '../../../core/widgets/framed_image.dart';
import '../../../models/photo_framing.dart';
import '../../../core/widgets/app_network_image.dart';
import '../../../core/analytics/analytics_properties.dart';
import '../../../core/analytics/impressions.dart';
import '../../events/widgets/event_card.dart' show eventReasonIcon;
import '../../events/widgets/event_status_badges.dart';
import '../../../models/event_relevance_reason.dart';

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

  /// Why this event is high in the Events list ("2 friends going"), one
  /// quiet line under the date. Null on Explore.
  final EventRelevanceReason? reason;

  /// 4:3 on Explore; lower on the Events list, so more show at a time.
  final double aspectRatio;

  /// Explore records the impression itself; the Events list records its
  /// own, for its own surface.
  final bool trackAsExplore;

  /// Tagged Wine or Winemaker: the claret ground (2026-12-02).
  final bool wine;

  const ExploreFeaturedEventCard({
    super.key,
    required this.event,
    required this.onTap,
    this.reason,
    this.aspectRatio = 4 / 3,
    this.trackAsExplore = true,
    this.wine = false,
  });

  @override
  Widget build(BuildContext context) {
    if (trackAsExplore) {
      trackImpression(
        AnalyticsEntityType.event,
        event.id,
        ImpressionSurface.explore,
      );
    }
    final location = [
      if (event.city != null && event.city!.isNotEmpty) event.city!,
      event.countryCode,
    ].join(', ');
    final drawing = HeaderDrawing.event(event.id, event.eventType, wine: wine);
    final fade = event.imageUrl == null
        ? drawing.palette.fade
        : AppColors.darkGreen;

    // The same editorial image card as the rails beside it (2026-12-02),
    // full width: the event's photo or drawing, the name in Spectral over
    // a soft fade, then the date and place. Its states (cancelled, sold
    // out, expected, free entry) stay as small labels above the name.
    final states = [
      if (event.isCancelled) 'CANCELLED',
      ...eventStatusLabels(event),
      if (event.isFreeEntry) 'FREE ENTRY',
    ];
    final meta = CsTypography.metadata.copyWith(
      color: AppColors.textOnDark.withValues(alpha: 0.82),
    );
    return Semantics(
      button: true,
      label: [
        event.name,
        formatEventDateRange(event),
        location,
        ...states,
      ].join(', '),
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(CsRadius.medium),
          child: AspectRatio(
            aspectRatio: aspectRatio,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _DiscoveryImage(
                  imageUrl: event.imageUrl,
                  drawing: drawing,
                  textBand: 110,
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.4, 1],
                      // Into the drawing's own ground, so a claret or
                      // umber card fades into its own colour.
                      colors: [
                        fade.withValues(alpha: 0),
                        fade.withValues(alpha: 0.9),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: CsSpacing.lg,
                  right: CsSpacing.lg,
                  bottom: CsSpacing.lg,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (states.isNotEmpty) ...[
                        Wrap(
                          spacing: CsSpacing.md,
                          children: [
                            for (final state in states)
                              Text(
                                state,
                                style: CsTypography.editorialLabel().copyWith(
                                  color: state == 'CANCELLED'
                                      ? AppColors.terracottaOnDark
                                      : AppColors.textOnDark,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: CsSpacing.sm),
                      ],
                      Text(
                        event.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CsTypography.sectionTitle.copyWith(
                          color: AppColors.textOnDark,
                        ),
                      ),
                      const SizedBox(height: CsSpacing.xs),
                      Text(
                        [
                          formatEventDateRange(event),
                          if (location.isNotEmpty) location,
                        ].join('  ·  '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: meta,
                      ),
                      if (reason case final why?) ...[
                        const SizedBox(height: CsSpacing.xs),
                        Row(
                          children: [
                            Icon(
                              eventReasonIcon(why.type),
                              size: 13,
                              color: AppColors.terracottaOnDark,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                why.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: meta.copyWith(
                                  color: AppColors.textOnDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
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

  /// The height of the text over the bottom of the card: a drawing is
  /// fitted above it, so its subject isn't hidden behind the name.
  final double textBand;
  const _DiscoveryImage({
    required this.imageUrl,
    required this.drawing,
    this.framing = PhotoFraming.center,
    this.textBand = 0,
  });

  @override
  Widget build(BuildContext context) {
    if (imageUrl == null || imageUrl!.isEmpty) {
      return CsHeaderDrawing(
        drawing: drawing,
        bottomInset: textBand,
        warm: true,
      );
    }
    return FramedImage(
      framing: framing,
      builder: (alignment) => AppNetworkImage(
        imageUrl!,
        zoom: framing.zoom,
        fit: BoxFit.cover,
        alignment: alignment,
        errorBuilder: (_, _, _) => CsHeaderDrawing(
          drawing: drawing,
          bottomInset: textBand,
          warm: true,
        ),
      ),
    );
  }
}

/// The Selection's name in the app. The brand name is still being
/// settled, so it lives in this one constant and never in an identifier
/// or the database.
const mantelierSelectionLabel = 'Mantelier Selection';

/// The Selection label with the restaurant's categories, main one first:
/// "Mantelier Selection · Wine bar · Bistro" (product owner, 2026-12-16:
/// "show it on the cards"). Just the label when it has none yet. Never
/// gold: it is our editorial judgement, not an award.
String mantelierSelectionLine(List<String> categoryNames) =>
    [mantelierSelectionLabel, ...categoryNames].join(' · ');

/// Explore's one card (DESIGN.md "Editorial image card", 2026-12-02,
/// product owner: "Start with Explore" on the proposal for one shape
/// across the feed): the venue's card photo, or its line drawing, filling
/// the card, with the text set over a soft fade at the bottom. The name in
/// Spectral, one line of stars or Keys and the city, then at most two
/// quiet lines saying why the card is here. No ivory panel, no border,
/// no empty band under the text.
class ExploreImageCard extends StatelessWidget {
  final String? imageUrl;
  final PhotoFraming framing;
  final HeaderDrawing drawing;
  final String name;

  /// Stars, Keys or a rank, before the city on the metadata line.
  final Widget? award;

  /// A word before the city when the award line has no award to carry,
  /// e.g. "Mantelier Selection" or "Hotel".
  final String? label;
  final String location;

  /// The first quiet line: what this card is about ("3 members saved it").
  final String? note;

  /// The second, italic line: why it is here for this member.
  final String? reason;
  final VoidCallback onTap;

  /// The card's own width; [width] by default, narrower on New at
  /// Mantelier's smaller cards.
  final double cardWidth;

  static const double width = 220;

  /// New at Mantelier's smaller cards (2026-12-02).
  static const double compactWidth = 176;

  const ExploreImageCard({
    super.key,
    this.cardWidth = width,
    required this.imageUrl,
    required this.drawing,
    required this.name,
    required this.location,
    required this.onTap,
    this.framing = PhotoFraming.center,
    this.award,
    this.label,
    this.note,
    this.reason,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(CsRadius.medium);
    final fade = imageUrl == null ? drawing.palette.fade : AppColors.darkGreen;
    final meta = CsTypography.metadata.copyWith(
      color: AppColors.textOnDark.withValues(alpha: 0.82),
    );
    final metaText = [?label, if (location.isNotEmpty) location].join('  ·  ');
    return Semantics(
      button: true,
      label: [name, ?label, location, ?note, ?reason].join(', '),
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: cardWidth,
          child: ClipRRect(
            borderRadius: radius,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _DiscoveryImage(
                  imageUrl: imageUrl,
                  drawing: drawing,
                  framing: framing,
                  textBand: 96,
                ),
                // A soft fade so the text reads over any photo; no band.
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.3, 0.95],
                      colors: [
                        fade.withValues(alpha: 0),
                        fade.withValues(alpha: 0.92),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: CsSpacing.base,
                  right: CsSpacing.base,
                  bottom: CsSpacing.base,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CsTypography.placeTitle.copyWith(
                          color: AppColors.textOnDark,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: CsSpacing.xs),
                      Row(
                        children: [
                          if (award case final a?) ...[
                            a,
                            if (metaText.isNotEmpty)
                              const SizedBox(width: CsSpacing.sm),
                          ],
                          Flexible(
                            child: Text(
                              metaText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: meta,
                            ),
                          ),
                        ],
                      ),
                      if (note case final n?) ...[
                        const SizedBox(height: 2),
                        Text(
                          n,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: meta.copyWith(color: AppColors.textOnDark),
                        ),
                      ],
                      if (reason case final r?) ...[
                        const SizedBox(height: 2),
                        Text(
                          r,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: meta.copyWith(fontStyle: FontStyle.italic),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A Fresh Finds card: one restaurant, hotel or event from a
/// missing-listing report (see [FreshFindItem]), in the same card as the
/// rest of Explore, with its kind ("Restaurant", "Hotel", "Event") before
/// the city instead of an eyebrow above the name.
class ExploreFreshFindCard extends StatelessWidget {
  final FreshFindItem item;
  final VoidCallback onTap;

  static const double width = ExploreImageCard.width;

  /// See [ExploreImageCard.cardWidth].
  final double cardWidth;

  const ExploreFreshFindCard({
    super.key,
    required this.item,
    required this.onTap,
    this.cardWidth = ExploreImageCard.width,
  });

  String get _kind => switch (item) {
    FreshFindRestaurant() => 'Restaurant',
    FreshFindHotel() => 'Hotel',
    FreshFindEvent() => 'Event',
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
    return ExploreImageCard(
      imageUrl: item.cardImageUrl,
      framing: item.cardFraming,
      drawing: switch (item) {
        FreshFindRestaurant(:final restaurant) => HeaderDrawing.restaurant(
          restaurant.id,
        ),
        FreshFindHotel(:final hotel) => HeaderDrawing.hotel(hotel.id),
        FreshFindEvent(:final event) => HeaderDrawing.event(
          event.id,
          event.eventType,
        ),
      },
      name: item.name,
      label: _kind,
      location: _locationOf(flagEmoji: item.flagEmoji, cityName: item.cityName),
      cardWidth: cardWidth,
      onTap: onTap,
    );
  }
}

/// One card in Explore's social sections ("From your friends", "Your
/// friends' favourites", "Popular with members", "Most saved by
/// members"): the same card, for a restaurant or a hotel, with [note]
/// saying why it is here.
///
/// [photoUrl] is a friend's own visit photo on "From your friends"; it
/// stays on this card and never becomes the venue's photo anywhere else.
/// Without one, the venue's card photo, else its line drawing.
class ExploreSocialVenueCard extends StatelessWidget {
  final PassportVenue venue;
  final String? note;
  final String? photoUrl;
  final VoidCallback onTap;

  /// A second, quiet line under [note]. Null shows nothing.
  final String? detail;

  static const double width = ExploreImageCard.width;

  /// See [ExploreImageCard.cardWidth].
  final double cardWidth;

  const ExploreSocialVenueCard({
    super.key,
    required this.venue,
    required this.onTap,
    this.note,
    this.photoUrl,
    this.detail,
    this.cardWidth = ExploreImageCard.width,
  });

  @override
  Widget build(BuildContext context) {
    final (location, drawing, award) = switch (venue) {
      RestaurantVenue(:final restaurant) => (
        _locationOf(
          flagEmoji: restaurant.flagEmoji,
          cityName: restaurant.cityName,
        ),
        HeaderDrawing.restaurant(restaurant.id),
        restaurant.hasMichelinStar
            ? StarRow(count: restaurant.michelinStars!, size: 12)
            : null,
      ),
      HotelVenue(:final hotel) => (
        _locationOf(flagEmoji: hotel.flagEmoji, cityName: hotel.cityName),
        HeaderDrawing.hotel(hotel.id),
        hotel.hasMichelinKeys
            ? KeyRow(count: hotel.michelinKeys!, size: 12)
            : null,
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
    return ExploreImageCard(
      imageUrl: ownPhoto ?? venue.cardImageUrl,
      framing: ownPhoto != null ? PhotoFraming.center : venue.cardFraming,
      drawing: drawing,
      name: venue.name,
      award: award,
      location: location,
      note: note,
      reason: detail,
      cardWidth: cardWidth,
      onTap: onTap,
    );
  }
}
