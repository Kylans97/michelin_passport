import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/repositories/hotel_repository.dart';
import '../../data/repositories/restaurant_repository.dart';
import '../../data/repositories/visited_repository.dart';
import '../../models/group.dart';
import '../events/event_detail_screen.dart';
import '../hotels/hotel_detail_screen.dart';
import '../restaurants/restaurant_detail_screen.dart';
import '../stays/stay_detail_screen.dart';
import '../vineyards/vineyard_detail_screen.dart';
import '../visits/visit_detail_screen.dart';

/// Opens what a group post shares on its real screen, never a group copy
/// of it:
///   a venue or an event   its own detail page;
///   a visit or stay       the Visit or Stay page when the viewer may read
///                         the visit itself (their own, or a friend's
///                         visit shared with friends), else the venue's
///                         page: the post already shows what was shared;
///   a wine                its estate's page when the wine names one, else
///                         the venue it was drunk at, else nothing.
Future<void> openGroupPost(BuildContext context, GroupPost post) async {
  if (!post.isAvailable) return;
  switch (post.kind) {
    case GroupPostKind.restaurant:
    case GroupPostKind.hotel:
      await openGroupVenue(context, post.entityType, post.entityId);
    case GroupPostKind.event:
      final id = post.eventId ?? post.subjectId;
      await Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => EventDetailScreen(eventId: id)),
      );
    case GroupPostKind.visit:
      if (post.canOpenVisit && await _openVisit(context, post)) return;
      if (!context.mounted) return;
      await openGroupVenue(context, post.entityType, post.entityId);
    case GroupPostKind.wine:
      final vineyard = post.vineyardId;
      if (vineyard != null) {
        await Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => VineyardDetailScreen(vineyardId: vineyard),
          ),
        );
        return;
      }
      await openGroupVenue(context, post.entityType, post.entityId);
  }
}

/// A restaurant's or hotel's page, read when tapped. Nothing when it is
/// gone.
Future<void> openGroupVenue(
  BuildContext context,
  String? entityType,
  String? entityId,
) async {
  if (entityType == null || entityId == null) return;
  final client = Supabase.instance.client;
  final navigator = Navigator.of(context);
  try {
    if (entityType == 'hotel') {
      final hotel = await HotelRepository(client).getById(entityId);
      if (hotel == null) return;
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => HotelDetailScreen(hotel: hotel),
        ),
      );
    } else {
      final restaurant = await RestaurantRepository(client).getById(entityId);
      if (restaurant == null) return;
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => RestaurantDetailScreen(restaurant: restaurant),
        ),
      );
    }
  } catch (_) {
    // Best effort: the post already shows what was shared.
  }
}

Future<bool> _openVisit(BuildContext context, GroupPost post) async {
  final client = Supabase.instance.client;
  final navigator = Navigator.of(context);
  try {
    final visit = await VisitedRepository(client).loadVisitById(post.subjectId);
    if (visit == null) return false;
    if (post.entityType == 'hotel') {
      final hotel = await HotelRepository(client).getById(visit.entityId);
      if (hotel == null) return false;
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => StayDetailScreen(hotel: hotel, stay: visit),
        ),
      );
    } else {
      final restaurant = await RestaurantRepository(
        client,
      ).getById(visit.entityId);
      if (restaurant == null) return false;
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) =>
              VisitDetailScreen(restaurant: restaurant, visit: visit),
        ),
      );
    }
    return true;
  } catch (_) {
    return false;
  }
}
