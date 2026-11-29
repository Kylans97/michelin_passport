// "From your friends" photos on Restaurant/Hotel Detail
// (VenueFriendsPhotos): nothing at all without photos, each photo
// labelled with the friend's name, a photo opens the viewer, the name
// opens the friend's visit.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/core/widgets/section_divider.dart';
import 'package:michelin_passport/features/friends/widgets/venue_friends_photos.dart';
import 'package:michelin_passport/features/photos/photo_viewer_screen.dart';
import 'package:michelin_passport/models/friend_venue_photo.dart';
import 'package:michelin_passport/models/friendship.dart';
import 'package:michelin_passport/models/visit.dart';
import 'package:michelin_passport/models/visit_photo.dart';

Friendship _friend(String name) =>
    Friendship(friendshipId: 'fs-$name', friendId: name, displayName: name);

Visit _visit(String id, String userId) => Visit(
  id: id,
  userId: userId,
  entityType: 'restaurant',
  entityId: 'r1',
  visitedOn: DateTime(2026, 11, 1),
  visibility: VisitVisibility.friends,
);

FriendVenuePhoto _photo(String id, Friendship friend, Visit visit) =>
    FriendVenuePhoto(
      friend: friend,
      visit: visit,
      photo: VisitPhoto(
        id: id,
        userId: friend.friendId,
        visitId: visit.id,
        storagePath: '${friend.friendId}/${visit.id}/$id.jpg',
        isPublic: true,
      ),
    );

Widget _wrap(
  FriendVenuePhotos photos, {
  ValueChanged<Visit>? onOpenVisit,
  double textScale = 1,
}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(
      size: const Size(390, 844),
      textScaler: TextScaler.linear(textScale),
    ),
    child: Scaffold(
      body: SingleChildScrollView(
        child: VenueFriendsPhotos(
          entityType: 'restaurant',
          entityId: 'r1',
          onOpenVisit: onOpenVisit ?? (_) {},
          loadPhotos: () async => photos,
        ),
      ),
    ),
  ),
);

void main() {
  final anna = _friend('Anna');
  final bas = _friend('Bas');
  final annaVisit = _visit('va', 'Anna');
  final basVisit = _visit('vb', 'Bas');
  // No URLs: the tiles show their plain placeholder, so no network image
  // is loaded in the test.
  final photos = FriendVenuePhotos(
    items: [
      _photo('p1', anna, annaVisit),
      _photo('p2', anna, annaVisit),
      _photo('p3', bas, basVisit),
    ],
    urls: const {},
    thumbnails: const {},
  );

  testWidgets('renders nothing, not even the divider, without photos', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(FriendVenuePhotos.empty));
    await tester.pumpAndSettle();
    expect(find.text('FROM YOUR FRIENDS'), findsNothing);
    expect(find.byType(SectionDivider), findsNothing);
  });

  testWidgets('a failed load also renders nothing', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VenueFriendsPhotos(
            entityType: 'hotel',
            entityId: 'h1',
            onOpenVisit: (_) {},
            loadPhotos: () async => throw Exception('offline'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('FROM YOUR FRIENDS'), findsNothing);
  });

  testWidgets('labels every photo with the friend who took it', (tester) async {
    await tester.pumpWidget(_wrap(photos));
    await tester.pumpAndSettle();
    expect(find.text('FROM YOUR FRIENDS'), findsOneWidget);
    expect(find.byType(SectionDivider), findsOneWidget);
    expect(find.text('Anna'), findsNWidgets(2));
    expect(find.text('Bas'), findsOneWidget);
  });

  testWidgets('tapping a photo opens it full screen at that photo', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(photos));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Photo by Bas'));
    await tester.pumpAndSettle();
    final viewer = tester.widget<PhotoViewerScreen>(
      find.byType(PhotoViewerScreen),
    );
    expect(viewer.photos, hasLength(3));
    expect(viewer.initialIndex, 2);
  });

  testWidgets("tapping the name opens that friend's visit", (tester) async {
    Visit? opened;
    await tester.pumpWidget(_wrap(photos, onOpenVisit: (v) => opened = v));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bas'));
    expect(opened, same(basVisit));
  });

  testWidgets('fits at large text', (tester) async {
    await tester.pumpWidget(_wrap(photos, textScale: 2));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
