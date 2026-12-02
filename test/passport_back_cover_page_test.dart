// The booklet's back page as an index (2026-12-02): every visit, then each
// kind, as serif lines instead of an underlined link over a row of pills.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/features/passport/passport_filter_type.dart';
import 'package:michelin_passport/features/passport/widgets/passport_back_cover_page.dart';

void main() {
  for (final size in [const Size(320, 480), const Size(240, 360)]) {
    testWidgets('lists every kind and lays out at ${size.width.toInt()} wide', (
      tester,
    ) async {
      PassportFilterType? picked;
      var all = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: PassportBackCoverPage(
                size: size,
                onViewAll: () => all++,
                onFilterTap: (t) => picked = t,
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('All your visits'), findsOneWidget);
      for (final type in PassportFilterType.values) {
        expect(find.text(type.label), findsOneWidget);
      }
      await tester.tap(find.text('All your visits'));
      expect(all, 1);
      await tester.tap(find.text(PassportFilterType.values.last.label));
      expect(picked, PassportFilterType.values.last);
    });
  }
}
