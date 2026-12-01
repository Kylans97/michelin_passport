// Favourites and the photo across the top of a member's profile
// (20261102160000; product owner, 2026-11-30: "Favoriete restaurant,
// hotel, en wijn als opties om in te vullen bij profiel", with a large
// photo at the top), and YouTube and TikTok beside Instagram.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/data/repositories/member_social_repository.dart';
import 'package:michelin_passport/features/friends/widgets/member_profile_hero.dart';
import 'package:michelin_passport/features/profile/widgets/favourite_pickers.dart';
import 'package:michelin_passport/models/hotel.dart';
import 'package:michelin_passport/models/restaurant.dart';
import 'package:michelin_passport/models/visit_wine.dart';

const _restaurant = Restaurant(
  id: 'r1',
  restaurantCode: 'rest_0001',
  name: 'De Librije',
  michelinStars: 3,
  inclusionReason: 'michelin_star',
  cityName: 'Zwolle',
  countryCode: 'NL',
  countryName: 'Netherlands',
  flagEmoji: '🇳🇱',
  address: 'Spinhuisplein 1',
  isInHotel: false,
  hotelName: null,
  worlds50BestRank: null,
);

const _hotel = Hotel(
  id: 'h1',
  hotelCode: 'hotel_0001',
  name: 'Les Roches Rouges',
  michelinKeys: 2,
  cityName: 'Saint-Raphaël',
  countryCode: 'FR',
  countryName: 'France',
  flagEmoji: '🇫🇷',
  address: '90 Boulevard de la 36e Division du Texas',
  hasMichelinRestaurant: false,
  restaurantCount: 0,
  worlds50BestRank: null,
);

Widget _dark(Widget child) => MaterialApp(
  home: Scaffold(
    backgroundColor: Colors.black,
    body: SingleChildScrollView(child: child),
  ),
);

void main() {
  test('favourites read from a row; blank wine is no wine', () {
    final f = MemberFavourites.fromRow({
      'favourite_restaurant_id': 'r1',
      'favourite_hotel_id': null,
      'favourite_wine': '  ',
    });
    expect(f.restaurantId, 'r1');
    expect(f.hotelId, isNull);
    expect(f.wine, isNull);
    expect(f.isEmpty, isFalse);
    expect(MemberFavourites.empty.isEmpty, isTrue);
    expect(
      const MemberFavourites(restaurantId: 'r1', wine: 'Krug'),
      const MemberFavourites(restaurantId: 'r1', wine: 'Krug'),
    );
    expect(
      const MemberFavourites(restaurantId: 'r1') ==
          const MemberFavourites(hotelId: 'r1'),
      isFalse,
    );
  });

  test('YouTube and TikTok handles from @name, name or a profile link', () {
    expect(normalizeYoutubeHandle('@Mantelier.App'), 'mantelier.app');
    expect(normalizeYoutubeHandle('mantelier-dines'), 'mantelier-dines');
    expect(
      normalizeYoutubeHandle('https://www.youtube.com/@Mantelier'),
      'mantelier',
    );
    expect(
      normalizeYoutubeHandle('youtube.com/@mantelier/videos'),
      'mantelier',
    );
    expect(
      normalizeYoutubeHandle('https://www.youtube.com/channel/UC123'),
      isNull,
    );
    expect(normalizeYoutubeHandle('ab'), isNull);
    expect(normalizeYoutubeHandle('Mantelier Dines'), isNull);
    expect(normalizeYoutubeHandle('https://example.com/@mantelier'), isNull);

    expect(normalizeTiktokHandle('@Mantelier'), 'mantelier');
    expect(
      normalizeTiktokHandle('https://www.tiktok.com/@mantelier.app'),
      'mantelier.app',
    );
    expect(normalizeTiktokHandle('mantelier-app'), isNull);
    expect(normalizeTiktokHandle('a' * 25), isNull);

    expect(
      youtubeChannelUri('mantelier').toString(),
      'https://www.youtube.com/@mantelier',
    );
    expect(
      tiktokProfileUri('mantelier').toString(),
      'https://www.tiktok.com/@mantelier',
    );
    expect(
      MemberChannels.fromRow({'youtube_handle': 'a.b', 'tiktok_handle': ' '}),
      const MemberChannels(youtube: 'a.b'),
    );
  });

  testWidgets('Online shows Instagram, YouTube and TikTok', (tester) async {
    await tester.pumpWidget(
      _dark(
        const MemberProfileSections(
          about: MemberAbout.empty,
          favourites: MemberFavourites.empty,
          instagramHandle: 'kylan',
          channels: MemberChannels(
            youtube: 'mantelier',
            tiktok: 'mantelier.app',
          ),
        ),
      ),
    );
    expect(find.text('ONLINE'), findsOneWidget);
    expect(find.text('@kylan'), findsOneWidget);
    expect(find.text('@mantelier'), findsOneWidget);
    expect(find.text('@mantelier.app'), findsOneWidget);
  });

  testWidgets('a creator with only YouTube still gets Online', (tester) async {
    await tester.pumpWidget(
      _dark(
        const MemberProfileSections(
          about: MemberAbout.empty,
          favourites: MemberFavourites.empty,
          channels: MemberChannels(youtube: 'mantelier'),
        ),
      ),
    );
    expect(find.text('ONLINE'), findsOneWidget);
    expect(find.text('@mantelier'), findsOneWidget);
  });

  test('a Cellar wine becomes one line: producer, then wine and year', () {
    expect(
      favouriteWineLine(
        const VisitWine(
          producer: 'Domaine Leflaive',
          wineName: 'Puligny-Montrachet',
          vintage: 2017,
        ),
      ),
      'Domaine Leflaive, Puligny-Montrachet 2017',
    );
    expect(
      favouriteWineLine(
        const VisitWine(
          producer: 'Krug',
          wineName: 'Grande Cuvée',
          nonVintage: true,
        ),
      ),
      'Krug, Grande Cuvée NV',
    );
    expect(
      favouriteWineLine(const VisitWine(producer: 'Egly-Ouriet')),
      'Egly-Ouriet',
    );
    expect(
      favouriteWineLine(
        VisitWine(producer: 'A' * 90, wineName: 'B' * 90),
      ).length,
      lessThanOrEqualTo(memberFavouriteWineMaxLength),
    );
  });

  testWidgets('favourites show the restaurant, hotel and wine', (tester) async {
    await tester.pumpWidget(
      _dark(
        MemberProfileSections(
          about: MemberAbout.empty,
          favourites: const MemberFavourites(
            restaurantId: 'r1',
            hotelId: 'h1',
            wine: 'Domaine Leflaive, Puligny-Montrachet 2017',
          ),
          loadRestaurant: (id) async => id == 'r1' ? _restaurant : null,
          loadHotel: (id) async => id == 'h1' ? _hotel : null,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('FAVOURITES'), findsOneWidget);
    expect(find.text('Restaurant'), findsOneWidget);
    expect(find.text('De Librije'), findsOneWidget);
    expect(find.text('Hotel'), findsOneWidget);
    expect(find.text('Les Roches Rouges'), findsOneWidget);
    expect(find.text('Wine'), findsOneWidget);
    expect(
      find.text('Domaine Leflaive, Puligny-Montrachet 2017'),
      findsOneWidget,
    ); // Without photos, both get the ivory mark, not the green monogram.
    expect(find.byType(FavouriteVenueMark), findsNWidgets(2));
  });

  testWidgets('a favourite venue that no longer loads simply drops', (
    tester,
  ) async {
    await tester.pumpWidget(
      _dark(
        MemberProfileSections(
          about: MemberAbout.empty,
          favourites: const MemberFavourites(restaurantId: 'gone'),
          loadRestaurant: (_) async => null,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Restaurant'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final size in const [Size(390, 844), Size(320, 568), Size(1024, 1366)]) {
    testWidgets(
      'the hero fits at ${size.width}x${size.height}, initials without a photo',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          _dark(
            MemberProfileHero(
              photoUrl: null,
              name: 'Sophie de Vries',
              line: '@SOPHIE · 34 STAMPS · 12 STARS',
              leading: HeroRoundButton(
                icon: Icons.arrow_back_ios_new_rounded,
                semanticLabel: 'Back',
                onTap: () {},
              ),
              trailing: HeroPillButton(
                icon: Icons.edit_outlined,
                label: 'Edit',
                onTap: () {},
              ),
            ),
          ),
        );
        expect(find.text('Sophie de Vries'), findsOneWidget);
        expect(find.text('@SOPHIE · 34 STAMPS · 12 STARS'), findsOneWidget);
        expect(find.text('SD'), findsOneWidget);
        expect(find.text('Edit'), findsOneWidget);
        expect(tester.takeException(), isNull);
        final hero = tester.getRect(find.byType(MemberProfileHero));
        expect(hero.width, size.width);
        // Without a photo the hero is compact since 2026-12-02: a round
        // monogram beside the name, not half a screen of empty green.
        expect(hero.height, lessThan(220));
      },
    );
  }

  testWidgets('with a photo on its way, the hero is the tall photo hero', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _dark(
        const MemberProfileHero(
          photoUrl: null,
          hasPhoto: true,
          name: 'Sophie de Vries',
        ),
      ),
    );
    final hero = tester.getRect(find.byType(MemberProfileHero));
    expect(hero.height, inInclusiveRange(320, 480));
    expect(tester.takeException(), isNull);
  });
}
