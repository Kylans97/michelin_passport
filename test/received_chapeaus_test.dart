// Received Chapeaus on your own visit or stay (product owner, 2026-11-29:
// "can you see it somewhere on your visit that you received a chapeau?").

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/data/repositories/chapeau_repository.dart';
import 'package:michelin_passport/features/community/widgets/chapeau_button.dart';

class _FakeChapeaus implements ChapeauRepository {
  _FakeChapeaus(this.answer);
  final ChapeauSummary answer;

  @override
  Future<ChapeauSummary> summary(ChapeauSubject subject, String id) async =>
      answer;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _host(ChapeauSummary s) => MaterialApp(
  home: Scaffold(
    body: ReceivedChapeaus(
      subject: ChapeauSubject.visit,
      subjectId: 'v1',
      repository: _FakeChapeaus(s),
    ),
  ),
);

void main() {
  test('the label reads naturally', () {
    expect(chapeauLabel(ChapeauSummary.none), 'Chapeau');
    expect(
      chapeauLabel(const ChapeauSummary(count: 1, recentNames: ['Anna'])),
      'Chapeau from Anna',
    );
    expect(
      chapeauLabel(
        const ChapeauSummary(count: 3, recentNames: ['Anna', 'Pieter']),
      ),
      'Chapeau from Anna and 2 others',
    );
  });

  testWidgets('a visit without Chapeaus shows nothing', (tester) async {
    await tester.pumpWidget(_host(ChapeauSummary.none));
    await tester.pumpAndSettle();
    expect(find.textContaining('Chapeau'), findsNothing);
  });

  testWidgets('your own visit shows who gave Chapeau', (tester) async {
    await tester.pumpWidget(
      _host(
        const ChapeauSummary(count: 3, recentNames: ['Anna', 'Pieter', 'Sara']),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Chapeau from Anna and 2 others'), findsOneWidget);
  });
}
