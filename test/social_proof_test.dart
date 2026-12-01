// Social proof (testers, 2026-11-29: "ik wil ook weten waarom een plek
// bijzonder is volgens andere mensen"): friends' recommendations on the
// venue page, their notes in Explore, "Most saved by members" with a why
// line, and a venue's signature dish with its review item.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/core/widgets/section_divider.dart';
import 'package:michelin_passport/core/widgets/venue_signature_dish_section.dart';
import 'package:michelin_passport/data/repositories/venue_recommendation_repository.dart';
import 'package:michelin_passport/data/repositories/venue_signature_dish_repository.dart';
import 'package:michelin_passport/features/explore/social_selectors.dart';
import 'package:michelin_passport/features/explore/widgets/explore_social_sections.dart';
import 'package:michelin_passport/features/friends/widgets/venue_recommendations_section.dart';
import 'package:michelin_passport/features/profile/venue_signature_dish_screen.dart';
import 'package:michelin_passport/models/friendship.dart';
import 'package:michelin_passport/models/hotel.dart';
import 'package:michelin_passport/models/managed_venue.dart';
import 'package:michelin_passport/models/passport_venue.dart';
import 'package:michelin_passport/models/restaurant.dart';
import 'package:michelin_passport/models/review_item.dart';
import 'package:michelin_passport/models/venue_about_submission.dart';
import 'package:michelin_passport/models/venue_signature_dish.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Restaurant _restaurant(String id, {String? name}) => Restaurant(
  id: id,
  restaurantCode: id,
  name: name ?? 'Restaurant $id',
  michelinStars: null,
  inclusionReason: 'michelin_star',
  cityName: 'Paris',
  countryCode: 'FR',
  countryName: 'France',
  flagEmoji: '🇫🇷',
  address: '1 Rue de Test',
);

Hotel _hotel(String id) => Hotel(
  id: id,
  hotelCode: id,
  name: 'Hotel $id',
  michelinKeys: null,
  cityName: 'Paris',
  countryCode: 'FR',
  countryName: 'France',
  flagEmoji: '🇫🇷',
  address: '1 Rue de Test',
  hasMichelinRestaurant: false,
  restaurantCount: 0,
);

Friendship _friend(String name) =>
    Friendship(friendshipId: 'fs-$name', friendId: name, displayName: name);

FriendRecommendation _rec(String name, String note) => FriendRecommendation(
  friend: _friend(name),
  note: note,
  updatedAt: DateTime(2026, 11, 1),
);

Widget _wrap(Widget child, {double textScale = 1}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(
      size: const Size(390, 844),
      textScaler: TextScaler.linear(textScale),
    ),
    child: Scaffold(body: SingleChildScrollView(child: child)),
  ),
);

Widget _recs(
  VenueRecommendations data, {
  bool canRecommend = false,
  Future<void> Function(String)? save,
  Future<void> Function()? remove,
}) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(
      child: VenueRecommendationsSection(
        entityType: 'restaurant',
        entityId: 'r1',
        canRecommend: canRecommend,
        load: () async => data,
        save: save ?? (_) async {},
        remove: remove ?? () async {},
      ),
    ),
  ),
);

class _FakeDishRepo extends VenueSignatureDishRepository {
  _FakeDishRepo({this.mine})
    : super(SupabaseClient(
          'https://test.supabase.co',
          'test-anon-key',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ));

  final SignatureDish? current = null;
  SignatureDishSubmission? mine;
  SignatureDish? submitted;
  bool removed = false;

  @override
  Future<SignatureDish?> loadCurrent({
    required String venueType,
    required String venueId,
  }) async => current;

  @override
  Future<SignatureDishSubmission?> loadMyLatest({
    required String venueType,
    required String venueId,
  }) async => mine;

  @override
  Future<void> submit({
    required String venueType,
    required String venueId,
    required SignatureDish dish,
  }) async => submitted = dish;

  @override
  Future<void> remove({
    required String venueType,
    required String venueId,
  }) async => removed = true;
}

void main() {
  group('VenueRecommendationsSection', () {
    testWidgets('nothing at all without notes, a count or a visit', (
      tester,
    ) async {
      await tester.pumpWidget(_recs(VenueRecommendations.empty));
      await tester.pumpAndSettle();
      expect(find.byType(SectionDivider), findsNothing);
      expect(find.textContaining('Recommend'), findsNothing);
    });

    testWidgets('friends by name, others only as a count', (tester) async {
      await tester.pumpWidget(
        _recs(
          VenueRecommendations(
            friends: [
              _rec('Anna', 'Order the eel.'),
              _rec('Bas', 'Sit at the counter.'),
              _rec('Cas', 'Go for lunch.'),
              _rec('Dirk', 'Ask for the cellar.'),
            ],
            memberCount: 12,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('RECOMMENDED BY YOUR FRIENDS'), findsOneWidget);
      expect(find.text('“Order the eel.”'), findsOneWidget);
      expect(find.text('Anna'), findsOneWidget);
      // Three shown, the fourth folded away.
      expect(find.text('Dirk'), findsNothing);
      expect(find.text('And 1 more friend'), findsOneWidget);
      expect(find.text('12 members recommend it'), findsOneWidget);
    });

    testWidgets('a count alone shows no header and no names', (tester) async {
      await tester.pumpWidget(
        _recs(const VenueRecommendations(memberCount: 3)),
      );
      await tester.pumpAndSettle();
      expect(find.text('RECOMMENDED BY YOUR FRIENDS'), findsNothing);
      expect(find.text('3 members recommend it'), findsOneWidget);
    });

    testWidgets('after a visit, the member writes their own note', (
      tester,
    ) async {
      String? saved;
      await tester.pumpWidget(
        _recs(
          VenueRecommendations.empty,
          canRecommend: true,
          save: (note) async => saved = note,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Recommend it to your friends'));
      await tester.pumpAndSettle();
      expect(find.text('Recommend to your friends'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '  Order the eel.  ');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(saved, 'Order the eel.');
      expect(find.text('YOUR RECOMMENDATION'), findsOneWidget);
      expect(find.text('“Order the eel.”'), findsOneWidget);
    });

    testWidgets('the member can take their note back', (tester) async {
      var removed = false;
      await tester.pumpWidget(
        _recs(
          const VenueRecommendations(mine: 'Order the eel.'),
          canRecommend: true,
          remove: () async => removed = true,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove my recommendation'));
      await tester.pumpAndSettle();
      expect(removed, isTrue);
      expect(find.text('YOUR RECOMMENDATION'), findsNothing);
      expect(find.text('Recommend it to your friends'), findsOneWidget);
    });
  });

  group('notes in Explore', () {
    final r1 = RestaurantVenue(_restaurant('r1', name: 'Boury'));
    final r2 = RestaurantVenue(_restaurant('r2', name: 'Zilte'));
    final r3 = RestaurantVenue(_restaurant('r3', name: 'Hertog Jan'));
    final anna = _friend('Anna');
    final bas = _friend('Bas');

    test('a friend\'s note joins, or takes over, a favourite', () {
      final list = attachFriendNotes(
        favourites: [
          FriendFavourite(venue: r1, friends: [anna], topScore: 9),
          FriendFavourite(venue: r2, friends: [bas], topScore: 9),
        ],
        notes: [
          (venueKey: 'r:r2', by: bas, note: 'The langoustine.'),
          (venueKey: 'r:r3', by: anna, note: 'Worth the drive.'),
          (venueKey: 'r:r3', by: bas, note: 'Older note.'),
          (venueKey: 'r:visited', by: anna, note: 'Been there.'),
        ],
        venuesByKey: {
          'r:r3': r3,
          'r:visited': RestaurantVenue(_restaurant('visited')),
        },
        viewerVisitedKeys: {'r:visited'},
      );
      expect(
        [for (final f in list) f.venue.name],
        ['Zilte', 'Hertog Jan', 'Boury'],
      );
      expect(list[0].note, 'The langoustine.');
      expect(list[1].note, 'Worth the drive.');
      expect(list[2].note, isNull);
    });

    test('labels', () {
      expect(friendNoteLabel('Order the eel.', anna), 'Anna: “Order the eel.”');
      expect(savedLabel(8), '8 members saved it');
    });

    test('firstSentence takes the venue\'s own first sentence', () {
      expect(
        firstSentence('A kitchen by the sea.  We cook what lands.'),
        'A kitchen by the sea.',
      );
      expect(firstSentence('   '), isNull);
      expect(firstSentence(null), isNull);
      final long = List.filled(40, 'word').join(' ');
      final cut = firstSentence(long)!;
      expect(cut.endsWith('…'), isTrue);
      expect(cut.length, lessThanOrEqualTo(141));
    });

    testWidgets('favourites show a friend\'s note in place of Loved by', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          FriendsFavouritesSection(
            favourites: [
              FriendFavourite(
                venue: r1,
                friends: [anna],
                topScore: 9,
              ).withNote('Order the eel.', anna),
            ],
            onTapVenue: (_) {},
          ),
        ),
      );
      expect(find.text('Anna: “Order the eel.”'), findsOneWidget);
      expect(find.textContaining('Loved by'), findsNothing);
    });

    testWidgets('Most saved shows the total and why, never a stranger', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          MostSavedSection(
            venues: [
              PopularVenue(
                venue: r1,
                memberCount: 8,
                why: 'A kitchen by the sea.',
              ),
              PopularVenue(venue: HotelVenue(_hotel('h1')), memberCount: 5),
            ],
            onTapVenue: (_) {},
          ),
        ),
      );
      expect(find.text('Most saved by members'), findsOneWidget);
      expect(find.text('8 members saved it'), findsOneWidget);
      expect(find.text('A kitchen by the sea.'), findsOneWidget);
      expect(find.text('5 members saved it'), findsOneWidget);
    });

    testWidgets('Most saved renders nothing when empty', (tester) async {
      await tester.pumpWidget(
        _wrap(MostSavedSection(venues: const [], onTapVenue: (_) {})),
      );
      expect(find.text('Most saved by members'), findsNothing);
    });

    for (final scale in [1.0, 1.6, 2.0]) {
      testWidgets('Most saved with a why fits at text scale $scale', (
        tester,
      ) async {
        await tester.pumpWidget(
          _wrap(
            MostSavedSection(
              venues: [
                PopularVenue(
                  venue: r1,
                  memberCount: 18,
                  why: 'Anna: “A very long note that will not fit at all.”',
                ),
              ],
              onTapVenue: (_) {},
            ),
            textScale: scale,
          ),
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('signature dish', () {
    const dish = SignatureDish(
      dishName: 'Smoked eel',
      story: 'From the IJsselmeer, smoked over beech.',
      homeVersion: 'Smoke it lightly over beech chips for ten minutes.',
    );

    testWidgets('shows the dish and opens the home version', (tester) async {
      await tester.pumpWidget(
        _wrap(const VenueSignatureDishSection(dish: dish)),
      );
      expect(find.text('SIGNATURE DISH'), findsOneWidget);
      expect(find.text('Smoked eel'), findsOneWidget);
      await tester.tap(find.text('Make it at home'));
      await tester.pumpAndSettle();
      expect(find.text('MAKE IT AT HOME'), findsOneWidget);
      expect(
        find.text('Smoke it lightly over beech chips for ten minutes.'),
        findsOneWidget,
      );
    });

    testWidgets('no home version, no Make it at home', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const VenueSignatureDishSection(
            dish: SignatureDish(dishName: 'Eel', story: 'Story.'),
          ),
        ),
      );
      expect(find.text('Make it at home'), findsNothing);
    });

    test('a blank home version reads as none', () {
      final d = SignatureDish.fromJson({
        'dish_name': 'Eel',
        'story': 'Story.',
        'home_version': '   ',
      });
      expect(d.homeVersion, isNull);
    });

    test('the review queue reads a signature dish', () {
      final item = ReviewItem.fromJson({
        'kind': 'venue_signature_dish',
        'item_id': 'i1',
        'venue_type': 'restaurant',
        'venue_id': 'r1',
        'venue_name': 'Test R1',
        'submitted_by': 'u1',
        'submitter_label': 'Kylan',
        'submitted_at': '2026-11-29T12:00:00Z',
        'dish_name': 'Smoked eel',
        'dish_story': 'Story.',
        'dish_home_version': 'At home.',
      })!;
      expect(item.kind, ReviewKind.venueSignatureDish);
      expect(item.kind.topic, ReviewTopic.profiles);
      expect(item.dishName, 'Smoked eel');
      expect(item.dishHomeVersion, 'At home.');
    });

    test('the landing page summary', () {
      expect(VenueSignatureDishScreen.summary(null, null), 'No dish shown yet');
      expect(
        VenueSignatureDishScreen.summary(
          dish,
          SignatureDishSubmission(
            id: 's1',
            dish: dish,
            status: VenueAboutSubmissionStatus.pending,
            submittedAt: DateTime(2026, 11, 29),
          ),
        ),
        'Smoked eel · Awaiting review',
      );
    });

    testWidgets('a manager submits a dish for review', (tester) async {
      final repo = _FakeDishRepo();
      await tester.pumpWidget(
        MaterialApp(
          home: VenueSignatureDishScreen(
            venue: ManagedRestaurant(_restaurant('r1')),
            repository: repo,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit for review'));
      await tester.pumpAndSettle();
      expect(find.text('Give the dish a name and its story.'), findsOneWidget);
      expect(repo.submitted, isNull);

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Smoked eel');
      await tester.enterText(fields.at(1), 'From the IJsselmeer.');
      await tester.tap(find.text('Submit for review'));
      await tester.pumpAndSettle();
      expect(repo.submitted?.dishName, 'Smoked eel');
      expect(repo.submitted?.homeVersion, isNull);
    });

    testWidgets('a rejected dish shows the reviewer\'s note, prefilled', (
      tester,
    ) async {
      final repo = _FakeDishRepo(
        mine: SignatureDishSubmission(
          id: 's1',
          dish: dish,
          status: VenueAboutSubmissionStatus.rejected,
          submittedAt: DateTime(2026, 11, 29),
          reviewNote: 'Please write it in English.',
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: VenueSignatureDishScreen(
            venue: ManagedRestaurant(_restaurant('r1')),
            repository: repo,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Please write it in English.'), findsOneWidget);
      expect(find.text('Smoked eel'), findsOneWidget);
    });
  });
}
