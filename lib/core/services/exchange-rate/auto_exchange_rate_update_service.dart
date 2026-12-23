import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:monekin/core/database/services/app-data/app_data_service.dart';
import 'package:monekin/core/database/services/currency/currency_service.dart';
import 'package:monekin/core/database/services/user-setting/user_setting_service.dart';
import 'package:monekin/core/services/exchange-rate/exchange_rate_sync.dart';
import 'package:monekin/core/services/plus/plus_service.dart';
import 'package:monekin/core/utils/logger.dart';

/// Updates the exchange rates once a day for Monekin Plus users, using the
/// same sync as the manual update (so manual rates are never overwritten).
///
/// There is no background execution: it is checked when the app starts and
/// when it comes back to the foreground. It is silent, and if it fails (for
/// example offline) it is not tried again until the next day.
class AutoExchangeRateUpdateService {
  AutoExchangeRateUpdateService._();
  static final AutoExchangeRateUpdateService instance =
      AutoExchangeRateUpdateService._();

  bool _started = false;
  Future<void>? _current;

  bool get isEnabled =>
      appStateSettings[SettingKey.autoUpdateExchangeRates] == '1';

  DateTime? get lastRunDate => DateTime.tryParse(
    appStateData[AppDataKey.exchangeRatesAutoUpdateLastDate] ?? '',
  );

  /// Whether the rates were not updated today yet. A [lastRun] in the future
  /// means the clock was moved back, so it is due anyway.
  static bool isDue({required DateTime? lastRun, required DateTime now}) {
    if (lastRun == null || now.isBefore(lastRun)) return true;

    return DateTime(now.year, now.month, now.day).isAfter(lastRun);
  }

  /// Starts checking if an update is needed for the rest of the app lifetime.
  /// Call it once the Plus status is known.
  void start() {
    if (_started) return;

    _started = true;

    AppLifecycleListener(onResume: () => unawaited(runIfDue()));

    unawaited(runIfDue());
  }

  /// Updates the rates only if the option is enabled, Plus is active and they
  /// were not updated today.
  Future<void> runIfDue() =>
      _current ??= _run().whenComplete(() => _current = null);

  Future<void> _run() async {
    if (!isEnabled || !PlusService.instance.isPlusActive) return;

    final now = DateTime.now();

    if (!isDue(lastRun: lastRunDate, now: now)) return;

    // Saved before trying, so a failure waits until tomorrow
    await AppDataService.instance.setItem(
      AppDataKey.exchangeRatesAutoUpdateLastDate,
      now.toIso8601String(),
    );

    try {
      final preferred = await CurrencyService.instance
          .ensureAndGetPreferredCurrency()
          .first;

      await syncExchangeRates(preferredCurrency: preferred.code);
    } catch (e) {
      Logger.printDebug('Could not update the exchange rates: $e');
    }
  }
}
