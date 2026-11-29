// Usage tracking for the features added on 2026-11-29 (20261102120000).
//
// app_usage_events accepts only the event names and screens its checks
// list. A name the app sends that the database doesn't list is refused,
// and the app swallows the refusal, so nothing would ever fail: the data
// would just be missing. This test keeps the two lists in step.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/core/analytics/analytics_event.dart';
import 'package:michelin_passport/core/analytics/analytics_properties.dart';

/// The quoted names inside the latest migration's check for [constraint].
Set<String> latestCheckValues(String constraint) {
  final files =
      Directory('supabase/migrations')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.sql'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  for (final f in files.reversed) {
    final sql = f.readAsStringSync();
    final at = sql.indexOf('add constraint $constraint check');
    if (at < 0) continue;
    final end = sql.indexOf(');', at);
    return RegExp(
      r"'([a-z_]+)'",
    ).allMatches(sql.substring(at, end)).map((m) => m.group(1)!).toSet();
  }
  fail('no migration adds $constraint');
}

const newEvents = [
  AnalyticsEvent.exploreFriendsVisitOpened,
  AnalyticsEvent.exploreFriendsFavouriteOpened,
  AnalyticsEvent.exploreTasteFriendOpened,
  AnalyticsEvent.explorePopularOpened,
  AnalyticsEvent.exploreMostSavedOpened,
  AnalyticsEvent.friendPhotoOpened,
  AnalyticsEvent.friendSuggestionAdded,
  AnalyticsEvent.memberInstagramOpened,
  AnalyticsEvent.profileAboutSaved,
  AnalyticsEvent.profileInstagramSaved,
  AnalyticsEvent.visitSavedWithoutStamp,
  AnalyticsEvent.memberListCreated,
  AnalyticsEvent.memberListEntryAdded,
  AnalyticsEvent.memberListShared,
  AnalyticsEvent.venueRecommendationSaved,
  AnalyticsEvent.myWinesGlobeOpened,
];

void main() {
  test('every usage event the app sends is allowed by the database', () {
    final allowed = latestCheckValues('app_usage_events_event_name_check');
    final sent = {
      AnalyticsEvent.screenOpened,
      AnalyticsEvent.exploreSearchPerformed,
      AnalyticsEvent.exploreFilterApplied,
      AnalyticsEvent.eventOpened,
      AnalyticsEvent.ticketLinkOpened,
      AnalyticsEvent.eventWebsiteOpened,
      ...newEvents,
    }.map((e) => e.wireName);
    expect(allowed, containsAll(sent));
  });

  test('every screen the app reports is allowed by the database', () {
    final allowed = latestCheckValues('app_usage_events_screen_check');
    expect(allowed, containsAll(AnalyticsScreen.values.map((s) => s.wireName)));
  });

  test('new event names are unique and in the database style', () {
    final names = newEvents.map((e) => e.wireName).toList();
    expect(names.toSet(), hasLength(names.length));
    for (final n in names) {
      expect(n, matches(RegExp(r'^[a-z][a-z_]*[a-z]$')));
    }
  });
}
