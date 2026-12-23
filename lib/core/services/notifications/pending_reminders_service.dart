import 'package:monekin/core/database/services/transaction/transaction_service.dart';
import 'package:monekin/core/database/services/user-setting/user_setting_service.dart';
import 'package:monekin/core/models/transaction/transaction.dart';
import 'package:monekin/core/services/notifications/notification_service.dart';
import 'package:monekin/core/services/notifications/reminders_time.dart';
import 'package:monekin/i18n/generated/translations.g.dart';
import 'package:rxdart/rxdart.dart';

/// Reminds the user of the transactions that are due and still to be settled
/// (recurring, future or marked as pending), with one notification per day
/// (grouping all the transactions of that day) at the time chosen in the
/// settings.
///
/// The date of these transactions is the day they are due (the next payment, in
/// the recurring ones), so the notifications are scheduled ahead and replaced
/// every time they change. The ones that are already overdue are not reminded.
class PendingRemindersService {
  PendingRemindersService._();
  static final PendingRemindersService instance = PendingRemindersService._();

  /// The notification of the day `n` from today has the id `_firstId + n`
  static const _firstId = 1000;
  static const _daysAhead = 60;

  bool _started = false;

  bool get isEnabled => appStateSettings[SettingKey.pendingReminders] == '1';

  Stream<List<MoneyTransaction>> get _pendingTransactions =>
      TransactionService.instance.getTransactionsBySettlement(settled: false);

  /// Keeps the reminders up to date for the rest of the app lifetime
  void start() {
    if (_started || !NotificationService.instance.isSupported) return;

    _started = true;

    _pendingTransactions.debounceTime(const Duration(seconds: 1)).listen(sync);
  }

  /// Replaces the scheduled reminders with the ones that correspond to the
  /// pending transactions and the current settings
  Future<void> sync([List<MoneyTransaction>? pending]) async {
    final notifications = NotificationService.instance;

    if (!notifications.isSupported) return;

    for (var i = 0; i < _daysAhead; i++) {
      await notifications.cancel(_firstId + i);
    }

    if (!isEnabled || !await notifications.areNotificationsEnabled()) return;

    pending ??= await _pendingTransactions.first;

    final now = DateTime.now();
    final time = remindersTime;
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
        title: t.notifications.pending_title,
        body: t.notifications.pending_body(n: count),
        date: reminderDate,
      );
    }
  }
}
