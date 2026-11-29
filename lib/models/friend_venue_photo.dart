import 'friendship.dart';
import 'visit.dart';
import 'visit_photo.dart';

/// One photo a friend took on a visit they shared with friends, at the
/// venue being viewed. A member's photo, never the venue's: it is shown
/// only in "From your friends" and never joins the venue's own gallery or
/// cover (CLAUDE.md, venue-supplied content).
class FriendVenuePhoto {
  final Friendship friend;
  final Visit visit;
  final VisitPhoto photo;

  const FriendVenuePhoto({
    required this.friend,
    required this.visit,
    required this.photo,
  });
}

/// Friends' photos of one venue plus their signed URLs: [urls] holds the
/// originals for the full screen viewer, [thumbnails] what the tiles show
/// (the small copy where there is one, else the original).
class FriendVenuePhotos {
  final List<FriendVenuePhoto> items;
  final Map<String, String> urls;
  final Map<String, String> thumbnails;

  const FriendVenuePhotos({
    required this.items,
    required this.urls,
    required this.thumbnails,
  });

  static const empty = FriendVenuePhotos(items: [], urls: {}, thumbnails: {});

  bool get isEmpty => items.isEmpty;
}
