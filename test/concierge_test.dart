// The concierge (2026-12-04): reason lines, and the flow of three
// questions to an answer, with a stand-in for the database.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/data/repositories/concierge_repository.dart';
import 'package:michelin_passport/features/concierge/concierge_entry_card.dart';
import 'package:michelin_passport/features/concierge/concierge_models.dart';
import 'package:michelin_passport/features/concierge/concierge_screen.dart';
import 'package:michelin_passport/features/events/current_location_provider.dart';
import 'package:michelin_passport/models/cuisine_family.dart';
import 'package:michelin_passport/models/geo_coordinate.dart';
import 'package:michelin_passport/models/restaurant.dart';

Restaurant _restaurant(String id, String name, {String? booking}) =>
    Restaurant.fromJson({
      'id': id,
      'restaurant_code': 'rest_$id',
      'name': name,
      'city_name': 'Amsterdam',
      'country_code': 'NL',
      'booking_url': booking,
    });

class _FakeRepo extends ConciergeRepository {
  _FakeRepo({this.results = const [], this.diet}) : super.forTesting();

  final List<ConciergeSuggestion> results;
  final String? diet;
  final List<ConciergeAnswers> asked = [];
  final List<ConciergeAction> actions = [];

  @override
  Future<List<ConciergeSuggestion>> suggest(
    ConciergeAnswers answers, {
    int limit = 5,
  }) async {
    asked.add(answers);
    return results;
  }

  @override
  Future<String?> homeCountryCode() async => 'NL';

  @override
  Future<String?> dietaryPreference() async => diet;

  @override
  Future<String?> logRequest(
    ConciergeAnswers answers,
    List<ConciergeSuggestion> results,
  ) async => 'request-1';

  @override
  Future<void> logOutcome({
    required String? requestId,
    required ConciergeSuggestion suggestion,
    required ConciergeAction action,
  }) async => actions.add(action);
}

class _Here implements CurrentLocationProvider {
  @override
  Future<CurrentLocationResult> getCurrentLocation() async =>
      CurrentLocationSuccess(GeoCoordinate(latitude: 52.37, longitude: 4.89));
}

Widget _app(_FakeRepo repo, {Future<bool> Function(Uri)? openUrl}) =>
    MaterialApp(
      home: ConciergeScreen(
        repository: repo,
        loadCuisineFamilies: () async => [
          CuisineFamily.fromJson({'slug': 'japanese', 'name': 'Japanese'}),
          CuisineFamily.fromJson({'slug': 'italian', 'name': 'Italian'}),
        ],
        locationProvider: _Here(),
        upcomingTripCity: () async => null,
        openUrl: openUrl,
      ),
    );

void main() {
  group('reason lines', () {
    test('friends by first name, members by number, a place you loved', () {
      expect(
        conciergeReasonLine(kind: 'friend_recommended', friendName: 'Sophie'),
        'Recommended by Sophie',
      );
      expect(
        conciergeReasonLine(
          kind: 'friends_loved',
          value: 1,
          friendName: 'Daan',
        ),
        'Daan loved it',
      );
      expect(
        conciergeReasonLine(
          kind: 'friends_loved',
          value: 3,
          friendName: 'Daan',
        ),
        'Daan and 2 friends loved it',
      );
      expect(
        conciergeReasonLine(kind: 'members_rate', value: 9.04),
        'Members rate it 9.0',
      );
      expect(
        conciergeReasonLine(kind: 'like_loved', lovedName: 'Tacite'),
        'Like Tacite, which you loved',
      );
      expect(
        conciergeReasonLine(kind: 'stars', value: 2),
        'Two MICHELIN stars',
      );
      expect(
        conciergeReasonLine(kind: 'opened', ref: '2026-05-01'),
        'Opened in May 2026',
      );
      expect(
        conciergeReasonLine(kind: 'mood', ref: 'date_night'),
        'Right for a date night',
      );
    });

    test('nothing is guessed when a name or value is missing', () {
      expect(conciergeReasonLine(kind: 'like_loved'), isNull);
      expect(conciergeReasonLine(kind: 'members_rate'), isNull);
      expect(conciergeReasonLine(kind: 'unknown'), isNull);
      expect(conciergeReasonLine(kind: null), isNull);
      expect(
        conciergeReasonLine(kind: 'friend_recommended'),
        'Recommended by a friend',
      );
    });

    test('every mood has a reason line and the slugs match the table', () {
      expect(ConciergeMood.values.length, 16);
      for (final m in ConciergeMood.values) {
        expect(conciergeReasonLine(kind: 'mood', ref: m.slug), isNotNull);
        expect(ConciergeMood.fromSlug(m.slug), m);
      }
    });

    test('no reason line uses a dash', () {
      for (final m in ConciergeMood.values) {
        final line = conciergeReasonLine(kind: 'mood', ref: m.slug)!;
        expect(line, isNot(contains('—')));
        expect(m.hint, isNot(contains('—')));
      }
    });
  });

  test('the entry card becomes a weekend note from Thursday to Saturday', () {
    // 2026-12-07 is a Monday.
    expect(
      conciergeEntryCopy(DateTime(2026, 12, 7)).title,
      'Where shall we go?',
    );
    expect(
      conciergeEntryCopy(DateTime(2026, 12, 10)).title,
      'Plans for the weekend?',
    );
    expect(
      conciergeEntryCopy(DateTime(2026, 12, 11)).title,
      'Plans for the weekend?',
    );
    expect(
      conciergeEntryCopy(DateTime(2026, 12, 12)).title,
      'Where shall we go tonight?',
    );
    expect(
      conciergeEntryCopy(DateTime(2026, 12, 13)).title,
      'Where shall we go?',
    );
  });

  group('the flow', () {
    testWidgets(
      'three taps from mood to an answer, the answers kept as chips',
      (tester) async {
        final repo = _FakeRepo(
          results: [
            ConciergeSuggestion(
              restaurant: _restaurant(
                'a',
                'Tacite',
                booking: 'https://tacite.nl/book',
              ),
              rank: 1,
              reason: 'Recommended by Sophie',
            ),
          ],
        );
        await tester.pumpWidget(_app(repo));
        await tester.pumpAndSettle();
        expect(find.text('What is the evening for?'), findsOneWidget);

        await tester.tap(find.text('Date night'));
        await tester.pumpAndSettle();
        expect(find.text('What would you like to eat?'), findsOneWidget);
        await tester.tap(find.text('Japanese'));
        await tester.pump();
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();

        expect(find.text('Where?'), findsOneWidget);
        await tester.tap(find.text('Near me'));
        await tester.pumpAndSettle();

        expect(repo.asked.single.mood, ConciergeMood.dateNight);
        expect(repo.asked.single.cuisineFamilies, {'japanese'});
        expect(repo.asked.single.place.kind, ConciergePlaceKind.near);
        expect(find.text('Tacite'), findsOneWidget);
        expect(find.text('Recommended by Sophie'), findsOneWidget);
        expect(find.text('Date night'), findsOneWidget); // the chip
        expect(find.text('1 cuisine'), findsOneWidget);
        expect(find.text('Near me'), findsOneWidget);
      },
    );

    testWidgets('every question can be skipped', (tester) async {
      final repo = _FakeRepo();
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Surprise me'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anything'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anywhere'));
      await tester.pumpAndSettle();
      expect(repo.asked.single.mood, isNull);
      expect(repo.asked.single.cuisineFamilies, isEmpty);
      expect(repo.asked.single.place.kind, ConciergePlaceKind.anywhere);
    });

    testWidgets('an honest empty answer, with one way to widen it', (
      tester,
    ) async {
      final repo = _FakeRepo();
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cosy night'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anything'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anywhere in the Netherlands'));
      await tester.pumpAndSettle();
      expect(
        find.text("We don't know enough places for this yet"),
        findsOneWidget,
      );
      await tester.tap(find.text('Try any mood'));
      await tester.pumpAndSettle();
      expect(repo.asked.last.mood, isNull);
      expect(repo.asked.last.place.countryCode, 'NL');
    });

    testWidgets('tapping a chip goes back to that question only', (
      tester,
    ) async {
      final repo = _FakeRepo(
        results: [
          ConciergeSuggestion(
            restaurant: _restaurant('a', 'Tacite'),
            rank: 1,
            reason: null,
          ),
        ],
      );
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Wine first'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anything'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anywhere'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Any cuisine'));
      await tester.pumpAndSettle();
      expect(find.text('What would you like to eat?'), findsOneWidget);
    });

    testWidgets('a dietary preference is shown and can be set aside', (
      tester,
    ) async {
      final repo = _FakeRepo(diet: 'vegetarian');
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Surprise me'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anything'));
      await tester.pumpAndSettle();
      expect(
        find.text('Only places with a vegetarian menu, from your profile.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Show everything'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anywhere'));
      await tester.pumpAndSettle();
      expect(repo.asked.single.vegetarian, isFalse);
      expect(repo.asked.single.vegan, isFalse);
    });

    testWidgets('Book opens the venue link and is recorded', (tester) async {
      Uri? opened;
      final repo = _FakeRepo(
        results: [
          ConciergeSuggestion(
            restaurant: _restaurant(
              'a',
              'Tacite',
              booking: 'https://tacite.nl/book',
            ),
            rank: 1,
            reason: null,
          ),
        ],
      );
      await tester.pumpWidget(
        _app(
          repo,
          openUrl: (u) async {
            opened = u;
            return true;
          },
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Surprise me'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anything'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anywhere'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Book'));
      await tester.pumpAndSettle();
      expect(opened.toString(), 'https://tacite.nl/book');
      expect(repo.actions, [ConciergeAction.bookingOpened]);
    });

    testWidgets('fits a small phone at a large text size', (tester) async {
      tester.view.physicalSize = const Size(320 * 3, 640 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
          child: _app(_FakeRepo()),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
