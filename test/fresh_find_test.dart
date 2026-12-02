import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/data/repositories/fresh_find_repository.dart';

void main() {
  test('reads the view row and names the month it opened', () {
    final day = FreshFind.fromJson({
      'opened_on': '2026-11-18',
      'opened_on_precision': 'day',
    });
    expect(day.openedLabel, 'Opened November 2026');
    final month = FreshFind.fromJson({
      'opened_on': '2026-04-01',
      'opened_on_precision': 'month',
    });
    expect(month.openedLabel, 'Opened April 2026');
    expect(month.precision, 'month');
  });
}
