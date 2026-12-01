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
import 'package:michelin_passport/features/explore/widgets/explore_discovery_cards.dart';
import 'package:michelin_passport/features/explore/widgets/explore_discovery_sections.dart';
import 'package:michelin_passport/models/event.dart';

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

  });

  group('StayALittleLongerSection', () {

  });

  group('FreshFindsSection', () {

  });
}
