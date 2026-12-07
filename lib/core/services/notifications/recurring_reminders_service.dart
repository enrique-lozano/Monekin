import 'package:material_ui/material_ui.dart';
import 'package:monekin/core/database/services/transaction/transaction_service.dart';
import 'package:monekin/core/database/services/user-setting/user_setting_service.dart';
import 'package:monekin/core/models/transaction/transaction.dart';
import 'package:monekin/core/presentation/widgets/transaction_filter/transaction_filter_set.dart';
import 'package:monekin/core/services/notifications/notification_service.dart';
import 'package:monekin/i18n/generated/translations.g.dart';
import 'package:rxdart/rxdart.dart';

/// Reminds the user of the recurring transactions that are due, with one
/// notification per day (grouping all the transactions of that day) at the time
/// chosen in the settings.
///
/// A recurring transaction always stores its next payment as its date, so the
/// notifications are scheduled ahead and replaced every time the pending
/// recurring transactions change.
class RecurringRemindersService {
  RecurringRemindersService._();
  static final RecurringRemindersService instance =
      RecurringRemindersService._();

  /// The notification of the day `n` from today has the id `_firstId + n`
  static const _firstId = 1000;
  static const _daysAhead = 60;

  bool _started = false;

  bool get isEnabled => appStateSettings[SettingKey.recurringReminders] == '1';

  TimeOfDay get time {
    final parts = (appStateSettings[SettingKey.remindersTime] ?? '09:00').split(
      ':',
    );

    return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
  }

  Stream<List<MoneyTransaction>> get _pendingRecurring =>
      TransactionService.instance.getTransactionsBySettlement(
        settled: false,
        filters: const TransactionFilterSet(isRecurrent: true),
      );

  /// Keeps the reminders up to date for the rest of the app lifetime
  void start() {
    if (_started || !NotificationService.instance.isSupported) return;

    _started = true;

    _pendingRecurring.debounceTime(const Duration(seconds: 1)).listen(sync);
  }

  /// Replaces the scheduled reminders with the ones that correspond to the
  /// pending recurring transactions and the current settings
  Future<void> sync([List<MoneyTransaction>? pending]) async {
    final notifications = NotificationService.instance;

    if (!notifications.isSupported) return;

    for (var i = 0; i < _daysAhead; i++) {
      await notifications.cancel(_firstId + i);
    }

    if (!isEnabled || !await notifications.areNotificationsEnabled()) return;

    pending ??= await _pendingRecurring.first;

    final now = DateTime.now();
    final todayUtc = DateTime.utc(now.year, now.month, now.day);

    final transactionsPerDay = <int, int>{};

    for (final transaction in pending) {
      final date = transaction.date;
      final daysFromToday = DateTime.utc(
        date.year,
        date.month,
        date.day,
      ).difference(todayUtc).inDays;

      transactionsPerDay[daysFromToday] =
          (transactionsPerDay[daysFromToday] ?? 0) + 1;
    }

    for (final MapEntry(key: daysFromToday, value: count)
        in transactionsPerDay.entries) {
      if (daysFromToday < 0 || daysFromToday >= _daysAhead) continue;

      final reminderDate = DateTime(
        now.year,
        now.month,
        now.day + daysFromToday,
        time.hour,
        time.minute,
      );

      if (!reminderDate.isAfter(now)) continue;

      await notifications.schedule(
        id: _firstId + daysFromToday,
        title: t.notifications.recurring_title,
        body: t.notifications.recurring_body(n: count),
        date: reminderDate,
      );
    }
  }
}
