// Travel plans on member profiles (20261102270000; product owner,
// 2026-11-30: "travelplans, vakanties die geboekt zijn zodat je ziet waar
// iemand heen gaat en iemand bv tips kan geven qua restaurants").
// Friends only, opt in per trip, upcoming and ongoing trips, and a friend
// can suggest a place.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/data/repositories/member_social_repository.dart';
import 'package:michelin_passport/data/repositories/travel_plans_repository.dart';
import 'package:michelin_passport/features/explore/personal_ranking.dart';
import 'package:michelin_passport/features/friends/widgets/member_profile_hero.dart';
import 'package:michelin_passport/features/friends/widgets/member_travel_plans.dart';
import 'package:michelin_passport/features/trips/widgets/trip_profile_share.dart';
import 'package:michelin_passport/models/app_notification.dart';
import 'package:michelin_passport/models/member_travel_plan.dart';

const _lisbon = TravelPlanPlace(
  countryCode: 'PT',
  countryName: 'Portugal',
  cityId: 'c-lis',
  cityName: 'Lisbon',
);
const _porto = TravelPlanPlace(
  countryCode: 'PT',
  countryName: 'Portugal',
  cityId: 'c-opo',
  cityName: 'Porto',
);
const _portugal = TravelPlanPlace(countryCode: 'PT', countryName: 'Portugal');
const _paris = TravelPlanPlace(
  countryCode: 'FR',
  countryName: 'France',
  cityId: 'c-par',
  cityName: 'Paris',
);
const _italy = TravelPlanPlace(countryCode: 'IT', countryName: 'Italy');

MemberTravelPlan _plan(
  DateTime start,
  DateTime end, {
  List<TravelPlanPlace> places = const [_lisbon],
  int tips = 0,
}) => MemberTravelPlan(
  tripId: 't1',
  startDate: start,
  endDate: end,
  places: places,
  tipsFromMe: tips,
);

final _today = DateTime(2026, 11, 30);

Widget _dark(Widget child) => MaterialApp(
  home: Scaffold(
    backgroundColor: Colors.black,
    body: SingleChildScrollView(child: child),
  ),
);

void main() {
  group('MemberTravelPlan.fromRow', () {
    test('reads dates, destinations in order and tips from me', () {
      final p = MemberTravelPlan.fromRow({
        'trip_id': 't1',
        'start_date': '2027-03-12',
        'end_date': '2027-03-16',
        'tips_from_me': 2,
        'destinations': [
          {
            'country_code': 'PT',
            'country_name': 'Portugal',
            'city_id': 'c-lis',
            'city_name': 'Lisbon',
            'start_date': null,
            'end_date': null,
          },
          {
            'country_code': 'ES',
            'country_name': null,
            'city_id': null,
            'city_name': '  ',
          },
        ],
      });
      expect(p.tripId, 't1');
      expect(p.startDate, DateTime(2027, 3, 12));
      expect(p.endDate, DateTime(2027, 3, 16));
      expect(p.tipsFromMe, 2);
      expect(p.places.map((x) => x.cityName), ['Lisbon', null]);
      // No name from the server: the code, never a blank.
      expect(p.places.last.countryName, 'ES');
      expect(p.countryCodes, ['PT', 'ES']);
      expect(p.cityIds, ['c-lis']);
    });

    test('no destinations is an empty list, not an error', () {
      final p = MemberTravelPlan.fromRow({
        'trip_id': 't1',
        'start_date': '2027-03-12',
        'end_date': '2027-03-16',
        'destinations': null,
      });
      expect(p.places, isEmpty);
      expect(p.tipsFromMe, 0);
    });
  });

  group('which trips count', () {
    test('a trip ending today still counts; one that ended yesterday not', () {
      expect(
        _plan(
          DateTime(2026, 11, 20),
          DateTime(2026, 11, 30),
        ).isCurrentOn(_today),
        isTrue,
      );
      expect(
        _plan(
          DateTime(2026, 11, 20),
          DateTime(2026, 11, 29),
        ).isCurrentOn(_today),
        isFalse,
      );
    });

    test('under way from its first day to its last', () {
      expect(
        _plan(
          DateTime(2026, 11, 30),
          DateTime(2026, 12, 2),
        ).isUnderWayOn(_today),
        isTrue,
      );
      expect(
        _plan(
          DateTime(2026, 12, 1),
          DateTime(2026, 12, 2),
        ).isUnderWayOn(_today),
        isFalse,
      );
    });
  });

  group('travelPlanPlacesLabel', () {
    test('one city', () {
      expect(travelPlanPlacesLabel([_lisbon]), 'Lisbon, Portugal');
    });
    test('two cities in one country', () {
      expect(
        travelPlanPlacesLabel([_lisbon, _porto]),
        'Lisbon and Porto, Portugal',
      );
    });
    test('a place visited twice is named once', () {
      expect(
        travelPlanPlacesLabel([_lisbon, _porto, _lisbon]),
        'Lisbon and Porto, Portugal',
      );
    });
    test('a whole country, or a country beside one of its cities', () {
      expect(travelPlanPlacesLabel([_portugal]), 'Portugal');
      expect(travelPlanPlacesLabel([_lisbon, _portugal]), 'Portugal');
    });
    test('several countries', () {
      expect(
        travelPlanPlacesLabel([_paris, _italy, _lisbon]),
        'Paris, France, Italy and Lisbon, Portugal',
      );
    });
    test('nothing', () {
      expect(travelPlanPlacesLabel(const []), '');
    });
  });

  group('travelPlanDatesLabel', () {
    test('same month, this year', () {
      expect(
        travelPlanDatesLabel(
          _plan(DateTime(2026, 12, 12), DateTime(2026, 12, 16)),
          _today,
        ),
        '12–16 Dec',
      );
    });
    test('across months, next year', () {
      expect(
        travelPlanDatesLabel(
          _plan(DateTime(2027, 3, 28), DateTime(2027, 4, 2)),
          _today,
        ),
        '28 Mar – 2 Apr 2027',
      );
    });
    test('across the new year', () {
      expect(
        travelPlanDatesLabel(
          _plan(DateTime(2026, 12, 28), DateTime(2027, 1, 3)),
          _today,
        ),
        '28 Dec 2026 – 3 Jan 2027',
      );
    });
    test('one day', () {
      expect(
        travelPlanDatesLabel(
          _plan(DateTime(2026, 12, 5), DateTime(2026, 12, 5)),
          _today,
        ),
        '5 Dec',
      );
    });
    test('under way', () {
      expect(
        travelPlanDatesLabel(
          _plan(DateTime(2026, 11, 28), DateTime(2026, 12, 2)),
          _today,
        ),
        'Now, until 2 Dec',
      );
    });
  });

  test('TripTip reads the author, and a blank note is no note', () {
    final t = TripTip.fromRow({
      'id': 'tip1',
      'entity_type': 'hotel',
      'entity_id': 'h1',
      'note': '  ',
      'created_at': '2026-11-30T12:00:00Z',
      'author_id': 'u2',
      'author_username': 'sam',
      'author_display_name': null,
      'author_avatar_url': null,
    });
    expect(t.isHotel, isTrue);
    expect(t.note, isNull);
    expect(t.authorName, '@sam');
  });

  test('a trip tip notification names the friend, the venue and the trip', () {
    final n = AppNotification.fromRow({
      'id': 'n1',
      'type': 'trip_tip_received',
      'subject_type': 'trip_tip',
      'subject_id': 'tip1',
      'is_read': false,
      'created_at': '2026-11-30T12:00:00Z',
      'other_user_id': 'u2',
      'other_username': 'sam',
      'other_display_name': 'Sam',
      'tip_venue_name': 'Tacite',
      'tip_venue_city': 'Amsterdam',
      'tip_trip_id': 't1',
      'tip_trip_title': 'Amsterdam weekend',
    });
    expect(n.type, AppNotificationType.tripTipReceived);
    expect(n.tipVenueName, 'Tacite');
    expect(n.tipVenueCity, 'Amsterdam');
    expect(n.tipTripId, 't1');
    expect(n.tipTripTitle, 'Amsterdam weekend');
  });

  group('the Travel plans section', () {
    testWidgets('a friend\'s profile: where, when, and Suggest a place', (
      tester,
    ) async {
      MemberTravelPlan? asked;
      await tester.pumpWidget(
        _dark(
          MemberProfileSections(
            about: MemberAbout.empty,
            favourites: MemberFavourites.empty,
            travelPlans: [
              // Far enough ahead that the real clock never makes it past.
              _plan(
                DateTime(2040, 3, 12),
                DateTime(2040, 3, 16),
                places: [_lisbon, _porto],
              ),
            ],
            onSuggestTip: (p) => asked = p,
          ),
        ),
      );
      expect(find.text('TRAVEL PLANS'), findsOneWidget);
      expect(find.text('Lisbon and Porto, Portugal'), findsOneWidget);
      expect(find.text('12–16 Mar 2040'), findsOneWidget);
      await tester.tap(find.text('Suggest a place'));
      expect(asked?.tripId, 't1');
    });

    testWidgets('after a tip: how many, and Suggest more', (tester) async {
      await tester.pumpWidget(
        _dark(
          MemberTravelPlansList(
            plans: [
              _plan(DateTime(2027, 3, 12), DateTime(2027, 3, 16), tips: 2),
            ],
            onSuggest: (_) {},
            today: _today,
          ),
        ),
      );
      expect(find.text('You suggested 2 places'), findsOneWidget);
      expect(find.text('Suggest more'), findsOneWidget);
    });

    testWidgets('your own profile shows the trips with nothing to tap', (
      tester,
    ) async {
      await tester.pumpWidget(
        _dark(
          MemberProfileSections(
            about: MemberAbout.empty,
            favourites: MemberFavourites.empty,
            travelPlans: [_plan(DateTime(2027, 3, 12), DateTime(2027, 3, 16))],
          ),
        ),
      );
      expect(find.text('Lisbon, Portugal'), findsOneWidget);
      expect(find.text('Suggest a place'), findsNothing);
    });

    testWidgets('no trips, no section', (tester) async {
      await tester.pumpWidget(
        _dark(
          const MemberProfileSections(
            about: MemberAbout.empty,
            favourites: MemberFavourites.empty,
          ),
        ),
      );
      expect(find.text('TRAVEL PLANS'), findsNothing);
    });
  });

  group('Show on my profile', () {
    testWidgets('says what friends see, and when Edit profile has it off', (
      tester,
    ) async {
      bool? changed;
      await tester.pumpWidget(
        _dark(TripOnProfileRow(value: false, onChanged: (v) => changed = v)),
      );
      expect(
        find.text('Friends see where and when, and can suggest places.'),
        findsOneWidget,
      );
      await tester.tap(find.byType(Switch));
      expect(changed, isTrue);

      await tester.pumpWidget(
        _dark(
          TripOnProfileRow(
            value: true,
            profileShowsPlans: false,
            onChanged: (_) {},
          ),
        ),
      );
      expect(
        find.text(
          'Travel plans are off in Edit profile, so friends see nothing yet.',
        ),
        findsOneWidget,
      );
    });
  });

  test('For you: a friend\'s tip for your trip says who suggested it', () {
    final pick = PersonalPick.fromRow({
      'restaurant_id': 'r1',
      'reason': 'trip_tip',
      'reason_ref': 'Sam',
      'reason_date': '2027-03-12',
    }, 'restaurant_id');
    expect(
      personalReasonLabel(pick, countryName: 'Portugal'),
      'Suggested by Sam for your trip',
    );
  });
}
