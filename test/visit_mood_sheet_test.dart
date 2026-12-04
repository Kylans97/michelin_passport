// The question after a new restaurant visit (2026-12-04): optional, any
// number of moods, never "Something new", and skipping writes nothing.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/data/repositories/visit_mood_repository.dart';
import 'package:michelin_passport/features/concierge/concierge_models.dart';
import 'package:michelin_passport/features/visits/widgets/visit_mood_sheet.dart';
import 'package:michelin_passport/models/visit.dart';

class _FakeRepo extends VisitMoodRepository {
  _FakeRepo() : super.forTesting();
  final List<(String, Set<String>)> saved = [];

  @override
  Future<void> save({
    required String visitId,
    required Set<String> moods,
  }) async => saved.add((visitId, moods));
}

Visit _visit(String type) => Visit.fromJson({
  'id': 'v1',
  'user_id': 'u1',
  'entity_type': type,
  'entity_id': 'r1',
  'visited_on': '2026-12-01',
});

Widget _host(Visit visit, _FakeRepo repo) => MaterialApp(
  home: Builder(
    builder: (context) => TextButton(
      onPressed: () => askVisitMood(context, visit, repository: repo),
      child: const Text('open'),
    ),
  ),
);

void main() {
  test('only the moods a night can have are offered', () {
    expect(visitMoodChoices, isNot(contains(ConciergeMood.somethingNew)));
    expect(visitMoodChoices, isNot(contains(ConciergeMood.historicSetting)));
    expect(visitMoodChoices, contains(ConciergeMood.withFriends));
    expect(visitMoodChoices.length, ConciergeMood.values.length - 3);
  });

  testWidgets('picked moods are saved for the visit', (tester) async {
    final repo = _FakeRepo();
    await tester.pumpWidget(_host(_visit('restaurant'), repo));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('What was the evening like?'), findsOneWidget);
    await tester.tap(find.text('Date night'));
    await tester.tap(find.text('Cosy night'));
    await tester.pump();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(repo.saved.single.$1, 'v1');
    expect(repo.saved.single.$2, {'date_night', 'cosy_night'});
  });

  testWidgets('Skip writes nothing', (tester) async {
    final repo = _FakeRepo();
    await tester.pumpWidget(_host(_visit('restaurant'), repo));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(repo.saved, isEmpty);
  });

  testWidgets('a hotel stay is not asked', (tester) async {
    final repo = _FakeRepo();
    await tester.pumpWidget(_host(_visit('hotel'), repo));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('What was the evening like?'), findsNothing);
  });
}
