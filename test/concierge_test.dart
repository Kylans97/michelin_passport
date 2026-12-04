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
import 'package:michelin_passport/models/event.dart';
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
        await tester.tap(find.text('Any day'));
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
      await tester.tap(find.text('Surprise me'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anything'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anywhere'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Any day'));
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
