// "What guests can expect" (2026-12-04): a venue's manager answers yes, no
// or not sure; only what changed is sent.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/data/repositories/venue_features_repository.dart';
import 'package:michelin_passport/features/profile/venue_features_screen.dart';

class _FakeRepo extends VenueFeaturesRepository {
  _FakeRepo(this.stored) : super.forTesting();

  final Map<String, VenueFeatureValue> stored;
  Map<String, String?>? saved;

  @override
  Future<Map<String, VenueFeatureValue>> load({
    required String venueType,
    required String venueId,
  }) async => stored;

  @override
  Future<int> save({
    required String venueType,
    required String venueId,
    required Map<String, String?> answers,
  }) async {
    saved = answers;
    return answers.length;
  }
}

Widget _app(_FakeRepo repo) => MaterialApp(
  home: VenueFeaturesScreen(
    venueType: 'restaurant',
    venueId: 'r1',
    repository: repo,
  ),
);

void main() {
  test('summary says what the venue still has to check', () {
    expect(VenueFeaturesScreen.summary(const {}), 'Not answered yet');
    expect(
      VenueFeaturesScreen.summary({'terrace': (value: 'yes', source: 'site')}),
      '1 found on your website, not yet checked by you',
    );
    expect(
      VenueFeaturesScreen.summary({
        'terrace': (value: 'yes', source: 'site'),
        'candlelit': (value: 'yes', source: 'venue'),
      }),
      '1 answered by you',
    );
  });

  testWidgets('a website answer is marked for checking', (tester) async {
    await tester.pumpWidget(
      _app(_FakeRepo({'terrace': (value: 'yes', source: 'site')})),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('A terrace'), 200);
    expect(find.text('A terrace'), findsOneWidget);
    expect(find.text('From your website. Please check.'), findsOneWidget);
  });

  testWidgets(
    'saving sends the answers that changed, and confirms website ones',
    (tester) async {
      final repo = _FakeRepo({
        'terrace': (value: 'yes', source: 'site'),
        'sommelier': (value: 'yes', source: 'venue'),
      });
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();

      // Candlelit: Yes (the first "Yes" under that question).
      final candleRow = find
          .ancestor(
            of: find.text('Candles on the tables in the evening'),
            matching: find.byType(Column),
          )
          .first;
      await tester.tap(
        find.descendant(of: candleRow, matching: find.text('Yes')),
      );
      await tester.pump();

      await tester.scrollUntilVisible(find.text('Save'), 300);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(repo.saved, {'candlelit': 'yes', 'terrace': 'yes'});
    },
  );
}
