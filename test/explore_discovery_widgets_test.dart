// Widget tests for Explore's Discovery-mode sections and cards
// (lib/features/explore/widgets/explore_discovery_sections.dart,
// explore_discovery_cards.dart). Pumped directly with real model fixtures —
// no Supabase involved, same reasoning as passport_cards_test.dart: Explore
// Screen itself can't be widget-tested (constructs RestaurantRepository/
// HotelRepository/EventsRepository against Supabase.instance.client
// unconditionally).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/core/constants/app_colors.dart';
import 'package:michelin_passport/features/explore/discovery_selectors.dart';
import 'package:michelin_passport/features/explore/widgets/explore_discovery_cards.dart';
import 'package:michelin_passport/features/explore/widgets/explore_discovery_sections.dart';
import 'package:michelin_passport/models/event.dart';
import 'package:michelin_passport/models/hotel.dart';
import 'package:michelin_passport/models/restaurant.dart';

Restaurant _restaurant({
  String id = 'r1',
  String name = 'Test Restaurant',
  int? michelinStars,
  String cityName = 'Paris',
  String countryName = 'France',
  String flagEmoji = '🇫🇷',
}) => Restaurant(
  id: id,
  restaurantCode: id,
  name: name,
  michelinStars: michelinStars,
  inclusionReason: 'michelin_star',
  cityName: cityName,
  countryCode: 'FR',
  countryName: countryName,
  flagEmoji: flagEmoji,
  address: '1 Rue de Test',
);

Hotel _hotel({
  String id = 'h1',
  String name = 'Test Hotel',
  int? michelinKeys,
  String cityName = 'Paris',
  String countryName = 'France',
  String flagEmoji = '🇫🇷',
}) => Hotel(
  id: id,
  hotelCode: id,
  name: name,
  michelinKeys: michelinKeys,
  cityName: cityName,
  countryCode: 'FR',
  countryName: countryName,
  flagEmoji: flagEmoji,
  address: '1 Rue de Test',
  hasMichelinRestaurant: false,
  restaurantCount: 0,
);

Event _event({
  String id = 'e1',
  String name = "'t Preuvenemint",
  DateTime? startAt,
  String? city,
  bool freeEntry = true,
  bool cancelled = false,
}) => Event(
  id: id,
  name: name,
  // Re-tagged as UTC + paired with an explicit 'UTC' timezone so date
  // rendering is deterministic regardless of the test machine's own
  // zone — see events_test.dart's _event() for the full rationale.
  startAt: _utc(startAt ?? DateTime(2026, 8, 27)),
  endAt: _utc(startAt ?? DateTime(2026, 8, 30)),
  timezone: 'UTC',
  countryCode: 'NL',
  city: city ?? 'Maastricht',
  eventType: EventType.festival,
  admissionType: freeEntry ? EventAdmissionType.free : EventAdmissionType.paid,
  cancelledAt: cancelled ? DateTime(2026, 1, 1) : null,
  createdAt: DateTime(2026, 1, 1),
);

DateTime _utc(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day, d.hour, d.minute, d.second);

Widget _wrap(Widget child, {double width = 390}) => MaterialApp(
  home: Scaffold(
    backgroundColor: AppColors.deepGreen,
    body: SizedBox(
      width: width,
      child: SingleChildScrollView(child: child),
    ),
  ),
);

void main() {
  group('WhatsOnSection', () {
    testWidgets('renders the featured event with name, date and city', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        _wrap(
          WhatsOnSection(
            featuredEvent: _event(),
            onTapEvent: (_) => tapped = true,
            onViewAll: () {},
          ),
        ),
      );
      expect(find.text("'t Preuvenemint"), findsOneWidget);
      expect(find.textContaining('Maastricht'), findsOneWidget);
      expect(find.text('View all events'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byType(ExploreFeaturedEventCard));
      expect(tapped, isTrue);
    });

    testWidgets('renders nothing when there is no featured event', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          WhatsOnSection(
            featuredEvent: null,
            onTapEvent: (_) {},
            onViewAll: () {},
          ),
        ),
      );
      expect(find.byType(WhatsOnSection), findsOneWidget);
      expect(find.text('View all events'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows FREE ENTRY when applicable', (tester) async {
      await tester.pumpWidget(
        _wrap(
          WhatsOnSection(
            featuredEvent: _event(freeEntry: true),
            onTapEvent: (_) {},
            onViewAll: () {},
          ),
        ),
      );
      expect(find.text('FREE ENTRY'), findsOneWidget);
    });

    // First real exercise of this badge for a cancelled event — the
    // cancelled path has never fired in production, and selectFeaturedEvent
    // itself excludes cancelled events, so this is only reachable if a
    // caller passes one directly (as here) rather than via that selector.
    testWidgets('shows a CANCELLED badge when the featured event is '
        'cancelled', (tester) async {
      await tester.pumpWidget(
        _wrap(
          WhatsOnSection(
            featuredEvent: _event(cancelled: true),
            onTapEvent: (_) {},
            onViewAll: () {},
          ),
        ),
      );
      expect(find.text('CANCELLED'), findsOneWidget);
    });

    testWidgets('shows no CANCELLED badge for a non-cancelled event', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          WhatsOnSection(
            featuredEvent: _event(),
            onTapEvent: (_) {},
            onViewAll: () {},
          ),
        ),
      );
      expect(find.text('CANCELLED'), findsNothing);
    });

    testWidgets('long event name and city at 320px — no overflow', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          WhatsOnSection(
            featuredEvent: _event(
              name: 'The Extraordinarily Long Culinary Festival Name',
              city: 'Llanfairpwllgwyngyllgogerychwyrndrobwll',
            ),
            onTapEvent: (_) {},
            onViewAll: () {},
          ),
          width: 320,
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('increased text scale — no overflow', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
            child: Scaffold(
              backgroundColor: AppColors.deepGreen,
              body: SizedBox(
                width: 360,
                child: SingleChildScrollView(
                  child: WhatsOnSection(
                    featuredEvent: _event(),
                    onTapEvent: (_) {},
                    onViewAll: () {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('View all events sits on the title\'s row, not the '
        'subtitle\'s — the subtitle gets the section\'s full width and '
        'never competes with the CTA for space', (tester) async {
      await tester.pumpWidget(
        _wrap(
          WhatsOnSection(
            featuredEvent: _event(),
            onTapEvent: (_) {},
            onViewAll: () {},
          ),
          width: 320,
        ),
      );
      final titleY = tester.getTopLeft(find.text("What's on")).dy;
      final subtitleY = tester
          .getTopLeft(find.text('Things worth making plans for.'))
          .dy;
      final viewAllY = tester.getTopLeft(find.text('View all events')).dy;

      expect(viewAllY, closeTo(titleY, 6));
      expect(subtitleY, greaterThan(viewAllY));
    });
  });

  group('WorthTheJourneySection', () {
    testWidgets('renders a horizontal row of restaurant cards', (tester) async {
      var tappedName = '';
      await tester.pumpWidget(
        _wrap(
          WorthTheJourneySection(
            restaurants: [
              _restaurant(id: 'r1', name: 'DiverXO', michelinStars: 3),
              _restaurant(id: 'r2', name: 'Disfrutar', michelinStars: 2),
            ],
            onTapRestaurant: (r) => tappedName = r.name,
          ),
        ),
      );
      expect(find.text('DiverXO'), findsOneWidget);
      expect(find.text('Disfrutar'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('DiverXO'));
      expect(tappedName, 'DiverXO');
    });

    testWidgets('renders nothing when the list is empty', (tester) async {
      await tester.pumpWidget(
        _wrap(
          WorthTheJourneySection(
            restaurants: const [],
            onTapRestaurant: (_) {},
          ),
        ),
      );
      expect(find.text('Worth the journey'), findsNothing);
    });

    testWidgets('long restaurant name/city/country at 320px — no overflow', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          WorthTheJourneySection(
            restaurants: [
              _restaurant(
                name: 'The Extraordinarily Long Restaurant Name Establishment',
                michelinStars: 3,
                cityName: 'Llanfairpwllgwyngyllgogerychwyrndrobwll',
                countryName:
                    'United Kingdom of Great Britain and Northern Ireland',
                flagEmoji: '🇬🇧',
              ),
            ],
            onTapRestaurant: (_) {},
          ),
          width: 320,
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('increased text scale — no overflow', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
            child: Scaffold(
              backgroundColor: AppColors.deepGreen,
              body: SizedBox(
                width: 360,
                child: SingleChildScrollView(
                  child: WorthTheJourneySection(
                    restaurants: [_restaurant(michelinStars: 2)],
                    onTapRestaurant: (_) {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('StayALittleLongerSection', () {
    testWidgets('renders a horizontal row of hotel cards', (tester) async {
      var tappedName = '';
      await tester.pumpWidget(
        _wrap(
          StayALittleLongerSection(
            hotels: [
              _hotel(id: 'h1', name: 'Aman Venice', michelinKeys: 3),
              _hotel(id: 'h2', name: 'The Ritz Paris', michelinKeys: 2),
            ],
            onTapHotel: (h) => tappedName = h.name,
          ),
        ),
      );
      expect(find.text('Aman Venice'), findsOneWidget);
      expect(find.text('The Ritz Paris'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Aman Venice'));
      expect(tappedName, 'Aman Venice');
    });

    testWidgets('renders nothing when the list is empty', (tester) async {
      await tester.pumpWidget(
        _wrap(StayALittleLongerSection(hotels: const [], onTapHotel: (_) {})),
      );
      expect(find.text('Stay a little longer'), findsNothing);
    });

    testWidgets('long hotel name/city/country at 320px — no overflow', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          StayALittleLongerSection(
            hotels: [
              _hotel(
                name: 'The Extraordinarily Long Grand Hotel Establishment',
                michelinKeys: 3,
                cityName: 'Llanfairpwllgwyngyllgogerychwyrndrobwll',
                countryName:
                    'United Kingdom of Great Britain and Northern Ireland',
                flagEmoji: '🇬🇧',
              ),
            ],
            onTapHotel: (_) {},
          ),
          width: 320,
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('increased text scale — no overflow', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
            child: Scaffold(
              backgroundColor: AppColors.deepGreen,
              body: SizedBox(
                width: 360,
                child: SingleChildScrollView(
                  child: StayALittleLongerSection(
                    hotels: [_hotel(michelinKeys: 2)],
                    onTapHotel: (_) {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('FreshFindsSection', () {
    testWidgets('renders a mixed-type row and routes taps to the right '
        'callback per type', (tester) async {
      String? tappedRestaurant;
      String? tappedHotel;
      String? tappedEvent;
      await tester.pumpWidget(
        _wrap(
          FreshFindsSection(
            items: [
              FreshFindRestaurant(_restaurant(id: 'r1', name: 'Flore')),
              FreshFindHotel(_hotel(id: 'h1', name: 'Hotel Ivy')),
              FreshFindEvent(_event(id: 'e1', name: 'Winemaker Dinner')),
            ],
            onTapRestaurant: (r) => tappedRestaurant = r.name,
            onTapHotel: (h) => tappedHotel = h.name,
            onTapEvent: (e) => tappedEvent = e.name,
          ),
          // Wide enough that all three 220px cards + separators are laid
          // out (and tappable) without needing to scroll the horizontal
          // row first; 390 (this file's default _wrap width) isn't.
          width: 760,
        ),
      );
      expect(find.text('Fresh finds'), findsOneWidget);
      expect(find.text('Found by you, added by us.'), findsOneWidget);
      expect(find.text('Flore'), findsOneWidget);
      expect(find.text('Hotel Ivy'), findsOneWidget);
      expect(find.text('Winemaker Dinner'), findsOneWidget);
      // The kind leads the metadata line (2026-12-02), no eyebrow.
      expect(find.textContaining('Restaurant  ·'), findsOneWidget);
      expect(find.textContaining('Hotel  ·'), findsOneWidget);
      expect(find.textContaining('Event  ·'), findsOneWidget);

      await tester.tap(find.text('Flore'));
      expect(tappedRestaurant, 'Flore');
      expect(tappedHotel, isNull);
      expect(tappedEvent, isNull);

      await tester.tap(find.text('Hotel Ivy'));
      expect(tappedHotel, 'Hotel Ivy');

      await tester.tap(find.text('Winemaker Dinner'));
      expect(tappedEvent, 'Winemaker Dinner');

      expect(tester.takeException(), isNull);
    });

    testWidgets('renders nothing at all when there are no items yet — no '
        'header, no empty row', (tester) async {
      await tester.pumpWidget(
        _wrap(
          FreshFindsSection(
            items: const [],
            onTapRestaurant: (_) {},
            onTapHotel: (_) {},
            onTapEvent: (_) {},
          ),
        ),
      );
      expect(find.text('Fresh finds'), findsNothing);
      expect(find.text('Found by you, added by us.'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('long name/city at 320px — no overflow', (tester) async {
      await tester.pumpWidget(
        _wrap(
          FreshFindsSection(
            items: [
              FreshFindRestaurant(
                _restaurant(
                  id: 'r1',
                  name:
                      'A Genuinely Very Long Restaurant Name That Could Wrap',
                  cityName: 'Saint-Jean-Cap-Ferrat-sur-Mer',
                  countryName: 'France',
                ),
              ),
            ],
            onTapRestaurant: (_) {},
            onTapHotel: (_) {},
            onTapEvent: (_) {},
          ),
          width: 320,
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
