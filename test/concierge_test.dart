// The concierge (2026-12-04): reason lines, and the flow of three
// questions to an answer, with a stand-in for the database.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:michelin_passport/data/repositories/concierge_repository.dart';
import 'package:michelin_passport/features/concierge/concierge_models.dart';
import 'package:michelin_passport/features/concierge/concierge_screen.dart';
import 'package:michelin_passport/features/events/current_location_provider.dart';
import 'package:michelin_passport/models/cuisine_family.dart';
import 'package:michelin_passport/models/geo_coordinate.dart';
import 'package:michelin_passport/models/event.dart';
import 'package:michelin_passport/models/restaurant.dart';
import 'dart:math' as math;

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
  final List<(int, String?)> requests = [];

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

  List<String> interests = const [];
  ConciergeHabits habitsValue = ConciergeHabits.none;

  @override
  Future<List<String>> cuisineInterests() async => interests;

  @override
  Future<ConciergeHabits> habits() async => habitsValue;

  @override
  Future<String?> logRequest(
    ConciergeAnswers answers,
    List<ConciergeSuggestion> results, {
    String? followsRequestId,
  }) async {
    requests.add((results.length, followsRequestId));
    return 'request-${requests.length}';
  }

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

Widget _app(
  _FakeRepo repo, {
  Future<bool> Function(Uri)? openUrl,
  Future<List<Event>> Function(ConciergeAnswers)? loadEvents,
}) => MaterialApp(
  home: ConciergeScreen(
    // 2026-12-09 is a Wednesday.
    now: () => DateTime(2026, 12, 9, 15),
    loadEvents: loadEvents ?? (_) async => const <Event>[],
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

/// Scrolls the screen's list until [text] is built and on screen: the
/// lists are lazy, so a widget below the fold does not exist yet.
Future<void> _reveal(WidgetTester tester, String text) async {
  if (find.text(text).evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      find.text(text),
      300,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(find.text(text));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('cuisines and habits', () {
    final all = [for (var i = 0; i < 25; i++) 'c$i'];

    test('interests come first and stand alone when there are five', () {
      final shown = conciergeCuisineChoices(
        allSlugs: all,
        interests: const ['c3', 'c1', 'c7', 'c9', 'c11'],
        habitual: const ['c2'],
      );
      expect(shown, ['c3', 'c1', 'c7', 'c9', 'c11', 'c2']);
    });

    test('without interests: six, and not the six from last time', () {
      final last = ['c0', 'c1', 'c2', 'c3', 'c4', 'c5'];
      final shown = conciergeCuisineChoices(
        allSlugs: all,
        interests: const [],
        habitual: const [],
        lastShown: last,
        random: math.Random(1),
      );
      expect(shown.length, 6);
      expect(shown.where(last.contains), isEmpty);
    });

    test('what a member chose before leads the six', () {
      final shown = conciergeCuisineChoices(
        allSlugs: all,
        interests: const [],
        habitual: const ['c8'],
        random: math.Random(2),
      );
      expect(shown.first, 'c8');
      expect(shown.length, 6);
    });

    test('typed text finds the family it means', () {
      const names = {
        'japanese': 'Japanese',
        'italian': 'Italian',
        'seafood': 'Seafood',
        'spanish': 'Spanish',
      };
      expect(conciergeMatchCuisines('Sushi please', names), {'japanese'});
      expect(conciergeMatchCuisines('iets Italiaans', names), {'italian'});
      expect(conciergeMatchCuisines('tapas en vis', names), {
        'spanish',
        'seafood',
      });
      expect(conciergeMatchCuisines('something cosy', names), isEmpty);
    });

    test('habits: a city asked twice, the usual moment and party', () {
      final h = ConciergeHabits.fromRequests(
        [
          {
            'cuisine_families': ['japanese'],
            'city_id': 'ams',
            'slot': 'dinner',
            'party_size': 4,
          },
          {
            'cuisine_families': ['japanese', 'french'],
            'city_id': 'ams',
            'slot': 'dinner',
            'party_size': 4,
          },
          {
            'cuisine_families': ['french'],
            'city_id': 'rtm',
            'slot': 'lunch',
            'party_size': 2,
          },
          {
            'cuisine_families': ['japanese'],
            'city_id': null,
            'slot': null,
            'party_size': null,
          },
        ],
        {'ams': 'Amsterdam', 'rtm': 'Rotterdam'},
      );
      expect(h.cuisineFamilies.first, 'japanese');
      expect(h.usualCity?.label, 'Amsterdam');
      expect(h.usualSlot, ConciergeSlot.dinner);
      expect(h.usualParty, 4);
      final once = ConciergeHabits.fromRequests(
        [
          {'cuisine_families': [], 'city_id': 'rtm'},
        ],
        {'rtm': 'Rotterdam'},
      );
      expect(once.usualCity, isNull);
    });
  });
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

    test('the two lists hold every mood once', () {
      expect({
        ...conciergeOccasions,
        ...conciergeParticulars,
      }, ConciergeMood.values.toSet());
      expect(conciergeOccasions.length + conciergeParticulars.length, 14);
    });

    test('every mood has a reason line and the slugs match the table', () {
      expect(ConciergeMood.values.length, 14);
      for (final m in ConciergeMood.values) {
        expect(conciergeReasonLine(kind: 'mood', ref: m.slug), isNotNull);
        expect(ConciergeMood.fromSlug(m.slug), m);
      }
    });

    test('no reason line uses a dash', () {
      for (final m in ConciergeMood.values) {
        final line = conciergeReasonLine(kind: 'mood', ref: m.slug)!;
        expect(line, isNot(contains('—')));
      }
    });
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
        expect(find.text("What's the occasion?"), findsOneWidget);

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
        await tester.tap(find.text('Any day'));
        await tester.pumpAndSettle();

        expect(repo.asked.single.mood, ConciergeMood.dateNight);
        expect(repo.asked.single.cuisineFamilies, {'japanese'});
        expect(repo.asked.single.place.kind, ConciergePlaceKind.near);
        expect(find.text('Tacite'), findsOneWidget);
        // The reason is for ranking only, not shown on the card.
        expect(find.text('Recommended by Sophie'), findsNothing);
        expect(find.text('Date night'), findsOneWidget); // the chip
        expect(find.text('1 cuisine'), findsOneWidget);
        expect(find.text('Near me'), findsOneWidget);
      },
    );

    testWidgets('every question can be skipped', (tester) async {
      final repo = _FakeRepo();
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();
      await _reveal(tester, 'Surprise me');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Surprise me'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anything'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anywhere'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Any day'));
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
      await _reveal(tester, 'Something in particular');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Something in particular'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cosy night'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anything'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anywhere in the Netherlands'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Any day'));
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
      await _reveal(tester, 'Something in particular');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Something in particular'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Wine first'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anything'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anywhere'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Any day'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Any cuisine'));
      await tester.pumpAndSettle();
      expect(find.text('What would you like to eat?'), findsOneWidget);
    });

    testWidgets('Not for me shows the next five and logs them as a follow up', (
      tester,
    ) async {
      final repo = _FakeRepo(
        results: [
          for (var i = 1; i <= 10; i++)
            ConciergeSuggestion(
              restaurant: _restaurant('r$i', 'Place $i'),
              rank: i,
              reason: null,
            ),
        ],
      );
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Celebrate'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anything'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anywhere'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Any day'));
      await tester.pumpAndSettle();
      expect(find.text('Place 1'), findsOneWidget);
      expect(find.text('Place 6'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Not for me'),
        400,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Not for me'));
      await tester.pumpAndSettle();
      expect(find.text('Place 1'), findsNothing);
      expect(find.text('Place 6'), findsOneWidget);
      expect(find.text('Five more'), findsOneWidget);
      // The first round, then the second following it.
      expect(repo.requests, [(5, null), (5, 'request-1')]);
      // Nothing after ten: a way back to the questions instead.
      await tester.scrollUntilVisible(
        find.text('Change the occasion'),
        400,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Not for me'), findsNothing);
    });

    testWidgets('typed text goes along as families and as text', (
      tester,
    ) async {
      final repo = _FakeRepo();
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Celebrate'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Sushi');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anywhere'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Any day'));
      await tester.pumpAndSettle();
      expect(repo.asked.single.cuisineFamilies, {'japanese'});
      expect(repo.asked.single.cuisineText, 'Sushi');
    });

    testWidgets('the usual city comes first and the usual party is set', (
      tester,
    ) async {
      final repo = _FakeRepo()
        ..habitsValue = const ConciergeHabits(
          usualCity: ConciergePlace.city(cityId: 'ams', label: 'Amsterdam'),
          usualParty: 4,
        );
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Celebrate'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anything'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Amsterdam'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Any day'));
      await tester.pumpAndSettle();
      expect(repo.asked.single.place.cityId, 'ams');
      expect(repo.asked.single.partySize, 4);
    });

    testWidgets('six occasions first, the rest behind one row', (tester) async {
      await tester.pumpWidget(_app(_FakeRepo()));
      await tester.pumpAndSettle();
      for (final m in conciergeOccasions) {
        expect(find.text(m.label), findsOneWidget);
      }
      expect(find.text('Cosy night'), findsNothing);
      await _reveal(tester, 'Something in particular');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Something in particular'));
      await tester.pumpAndSettle();
      for (final m in conciergeParticulars) {
        expect(find.text(m.label), findsOneWidget);
      }
    });

    testWidgets('a dietary preference is shown and can be set aside', (
      tester,
    ) async {
      final repo = _FakeRepo(diet: 'vegetarian');
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();
      await _reveal(tester, 'Surprise me');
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
      await tester.tap(find.text('Any day'));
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
      await _reveal(tester, 'Surprise me');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Surprise me'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anything'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anywhere'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Any day'));
      await tester.pumpAndSettle();
      await _reveal(tester, 'Book');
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

  group('day, facts and signals', () {
    ConciergeSuggestion s({
      ConciergeOpenState? open,
      String? kind,
      String? from,
      String? until,
      int friends = 0,
      double? fAvg,
      int? members,
      double? mAvg,
      String? price,
    }) => ConciergeSuggestion(
      restaurant: _restaurant('a', 'Tacite'),
      rank: 1,
      reason: null,
      openState: open,
      timesKind: kind,
      timesFrom: from,
      timesUntil: until,
      friendCount: friends,
      friendAvg: fAvg,
      memberCount: members,
      memberAvg: mAvg,
      priceHeadline: price,
    );
    final friday = DateTime(2026, 12, 11);

    test('the day\'s service, as the venue states it, then the price', () {
      expect(
        conciergeFactsLine(
          s(
            open: ConciergeOpenState.open,
            kind: 'hours',
            from: '18:00:00',
            until: '22:00:00',
            price: 'Menus from €85',
          ),
          friday,
        ),
        'Open Friday 18:00–22:00 · Menus from €85',
      );
      expect(
        conciergeFactsLine(
          s(
            open: ConciergeOpenState.open,
            kind: 'arrival',
            from: '18:30:00',
            until: '20:00:00',
          ),
          friday,
        ),
        'Friday, arrival 18:30–20:00',
      );
      expect(
        conciergeFactsLine(
          s(open: ConciergeOpenState.open, kind: 'start', from: '19:00:00'),
          friday,
        ),
        'Friday from 19:00',
      );
      expect(
        conciergeFactsLine(s(open: ConciergeOpenState.unknown), friday),
        'Hours for Friday not published',
      );
      // No day chosen: no claim about a day, only the price.
      expect(
        conciergeFactsLine(s(price: 'Menus from €85'), null),
        'Menus from €85',
      );
      expect(conciergeFactsLine(s(), null), isNull);
    });

    test('friends and members are shown apart', () {
      expect(
        conciergeSignalLine(s(friends: 2, fAvg: 8.66, members: 14, mAvg: 9.0)),
        '2 friends · 8.7    Members 9.0 (14)',
      );
      expect(conciergeSignalLine(s(friends: 1, fAvg: 9.5)), '1 friend · 9.5');
      expect(conciergeSignalLine(s()), isNull);
    });

    test('the line under a reason does not repeat it', () {
      final base = ConciergeSuggestion(
        restaurant: _restaurant('a', 'Tacite'),
        rank: 1,
        reason: 'A friend loved it',
        reasonKind: 'friends_loved',
        friendCount: 1,
        friendAvg: 9.4,
        memberCount: 12,
        memberAvg: 9.0,
      );
      expect(conciergeSignalLine(base), 'Friends 9.4    Members 9.0 (12)');
      final members = ConciergeSuggestion(
        restaurant: _restaurant('a', 'Tacite'),
        rank: 1,
        reason: 'Members rate it 9.0',
        reasonKind: 'members_rate',
        memberCount: 12,
        memberAvg: 9.0,
      );
      expect(conciergeSignalLine(members), isNull);
    });

    test('a friend who loved it says when', () {
      expect(
        conciergeReasonLine(
          kind: 'friends_loved',
          value: 1,
          friendName: 'Anna',
          when: DateTime(2026, 5, 3),
        ),
        'Anna loved it in May',
      );
    });

    test('day labels', () {
      final now = DateTime(2026, 12, 9, 15);
      const a = ConciergeAnswers();
      expect(conciergeDayLabel(a, now), 'Any day');
      expect(
        conciergeDayLabel(a.copyWith(date: () => DateTime(2026, 12, 9)), now),
        'Tonight',
      );
      expect(
        conciergeDayLabel(
          a.copyWith(
            date: () => DateTime(2026, 12, 10),
            slot: ConciergeSlot.lunch,
            partySize: 4,
          ),
          now,
        ),
        'Tomorrow, lunch · 4',
      );
      expect(
        conciergeDayLabel(a.copyWith(date: () => DateTime(2026, 12, 12)), now),
        'Sat 12 Dec',
      );
    });

    test('events fit the place: a city by its name, a point by distance', () {
      Event e(String id, String city, double lat, double lng, DateTime d) =>
          Event.fromJson({
            'id': id,
            'name': 'Dinner $id',
            'start_date': d.toIso8601String().substring(0, 10),
            'end_date': d.toIso8601String().substring(0, 10),
            'country_code': 'NL',
            'city': city,
            'latitude': lat,
            'longitude': lng,
            'event_type': 'dinner',
            'admission_type': 'ticketed',
            'created_at': '2026-11-01T00:00:00Z',
          });
      final ams = e('1', 'Amsterdam', 52.37, 4.89, DateTime(2026, 12, 12));
      final ams2 = e('2', 'Amsterdam', 52.36, 4.90, DateTime(2026, 12, 11));
      final gent = e('3', 'Gent', 51.05, 3.72, DateTime(2026, 12, 11));
      final events = [ams, ams2, gent];
      final city = const ConciergeAnswers().copyWith(
        place: const ConciergePlace.city(cityId: 'c1', label: 'Amsterdam'),
      );
      expect(conciergeEventsFor(events, city).map((x) => x.id), ['2', '1']);
      final near = const ConciergeAnswers().copyWith(
        place: const ConciergePlace.near(latitude: 51.05, longitude: 3.73),
      );
      expect(conciergeEventsFor(events, near).map((x) => x.id), ['3']);
    });

    testWidgets('When asks the moment, the party and the day', (tester) async {
      final repo = _FakeRepo();
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();
      await _reveal(tester, 'Surprise me');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Surprise me'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anything'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anywhere'));
      await tester.pumpAndSettle();
      expect(find.text('When?'), findsOneWidget);
      await tester.tap(find.text('Lunch'));
      await tester.tap(find.text('3–4'));
      await tester.pump();
      await tester.tap(find.text('Tomorrow'));
      await tester.pumpAndSettle();
      final asked = repo.asked.single;
      expect(asked.date, DateTime(2026, 12, 10));
      expect(asked.slot, ConciergeSlot.lunch);
      expect(asked.partySize, 4);
      expect(find.text('Tomorrow, lunch · 4'), findsOneWidget); // the chip
    });

    testWidgets('an event on that day comes first', (tester) async {
      final repo = _FakeRepo(
        results: [
          ConciergeSuggestion(
            restaurant: _restaurant('a', 'Tacite'),
            rank: 1,
            reason: null,
          ),
        ],
      );
      await tester.pumpWidget(
        _app(
          repo,
          loadEvents: (_) async => [
            Event.fromJson({
              'id': 'e1',
              'name': 'Four hands with Rijks',
              'start_date': '2026-12-09',
              'end_date': '2026-12-09',
              'country_code': 'NL',
              'city': 'Amsterdam',
              'event_type': 'dinner',
              'admission_type': 'ticketed',
              'created_at': '2026-11-01T00:00:00Z',
            }),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await _reveal(tester, 'Surprise me');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Surprise me'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anything'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anywhere'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tonight'));
      await tester.pumpAndSettle();
      expect(find.text('On that day'), findsOneWidget);
      expect(find.text('Four hands with Rijks'), findsOneWidget);
      expect(find.text('Tacite'), findsOneWidget);
    });
  });
}
