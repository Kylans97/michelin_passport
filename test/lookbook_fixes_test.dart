// Four things the lookbook's screenshots showed up (2026-11-04): the status
// bar on green app bars, the Explore card rails, and Hottest Places' photo.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/core/widgets/editorial_back_button.dart';
import 'package:michelin_passport/core/widgets/venue_detail_hero.dart';
import 'package:michelin_passport/models/ranking_entry.dart';

void main() {

  testWidgets('a venue hero keeps the status bar light over its photo', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              VenueDetailHero(
                title: 'A Venue',
                isWishlisted: false,
                wishlistSaving: false,
                onTapWishlist: () {},
              ),
            ],
          ),
        ),
      ),
    );
    final bar = tester.widget<SliverAppBar>(find.byType(SliverAppBar));
    expect(bar.systemOverlayStyle, SystemUiOverlayStyle.light);
  });

  testWidgets('a hero back arrow sits on a dark circle, a flat one does not', (
    tester,
  ) async {
    Material materialOf(Finder button) => tester.widget<Material>(
      find.descendant(of: button, matching: find.byType(Material)).first,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              VenueDetailHero(
                title: 'A Venue',
                isWishlisted: false,
                wishlistSaving: false,
                onTapWishlist: () {},
              ),
            ],
          ),
        ),
      ),
    );
    final hero = materialOf(find.byType(EditorialBackButton));
    expect(hero.shape, isA<CircleBorder>());
    expect(hero.color, Colors.black.withValues(alpha: 0.24));

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: EditorialBackButton())),
    );
    expect(
      materialOf(find.byType(EditorialBackButton)).color,
      Colors.transparent,
    );
  });

  test('a community ranking entry reads its card photo', () {
    final entry = CommunityRankingEntry.fromJson({
      'restaurant_id': 'r1',
      'name': 'A Venue',
      'card_photo_url': 'https://example.test/p.jpg',
      'card_focus_x': 0.2,
    });
    expect(entry.imageUrl, 'https://example.test/p.jpg');
    expect(entry.imageFraming.focusX, 0.2);
  });
}
