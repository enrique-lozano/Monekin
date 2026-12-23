import 'package:flutter_test/flutter_test.dart';
import 'package:monekin/core/services/exchange-rate/auto_exchange_rate_update_service.dart';

void main() {
  bool isDue(DateTime? lastRun, DateTime now) =>
      AutoExchangeRateUpdateService.isDue(lastRun: lastRun, now: now);

  test('is due if it never ran', () {
    expect(isDue(null, DateTime(2026, 12, 15, 9)), isTrue);
  });

  test('is not due again on the same day', () {
    expect(isDue(DateTime(2026, 12, 15, 9), DateTime(2026, 12, 15, 23)), false);
  });

  test('is due the next calendar day, even in less than 24 hours', () {
    expect(isDue(DateTime(2026, 12, 15, 23), DateTime(2026, 12, 16, 8)), true);
  });

  test('is due if the clock was moved back', () {
    expect(isDue(DateTime(2026, 12, 20), DateTime(2026, 12, 15)), isTrue);
  });
}
