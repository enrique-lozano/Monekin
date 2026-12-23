import 'package:flutter_test/flutter_test.dart';
import 'package:monekin/core/models/date-utils/date_period.dart';
import 'package:monekin/core/models/date-utils/date_period_state.dart';

void main() {
  group('DatePeriodState custom range', () {
    // Spans the March DST change in Europe
    final start = DateTime(2026, 3, 10);
    final end = DateTime(2026, 4, 9);
    final period = DatePeriodState(
      datePeriod: DatePeriod.customRange(start, end),
    );

    test('previous period ends exactly where the current one starts', () {
      expect(period.getPrevDates(), (DateTime(2026, 2, 8), start));
    });

    test('next period starts exactly where the current one ends', () {
      expect(period.getNextDates(), (end, DateTime(2026, 5, 9)));
    });

    test('open ranges have no previous or next period', () {
      final open = DatePeriodState(
        datePeriod: DatePeriod.customRange(start, null),
      );

      expect(open.getPrevDates(), (null, null));
      expect(open.getNextDates(), (null, null));
    });
  });
}
