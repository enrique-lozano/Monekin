import 'package:monekin/core/database/services/transaction/transaction_service.dart';
import 'package:monekin/core/database/services/user-setting/user_setting_service.dart';
import 'package:monekin/core/services/notifications/notification_service.dart';
import 'package:monekin/core/services/notifications/reminders_time.dart';
import 'package:monekin/i18n/generated/translations.g.dart';
import 'package:rxdart/rxdart.dart';

/// Reminds the user to log their transactions after some days without adding
/// any. To avoid nagging, it only does it twice: the reminders are scheduled
/// from the date of the last transaction and replaced every time a new one is
/// added.
class InactivityReminderService {
  InactivityReminderService._();
  static final InactivityReminderService instance =
      InactivityReminderService._();

  /// Days after the last transaction in which the user is reminded. The
  /// reminder of the `n`-th position has the id `_firstId + n`
  static const _daysAfterLastTransaction = [3, 7];
  static const _firstId = 2000;

  bool _started = false;

  bool get isEnabled => appStateSettings[SettingKey.inactivityReminder] == '1';

  Stream<DateTime?> get _lastTransactionDate => TransactionService.instance
      .getTransactionsBySettlement(settled: true, limit: 1)
      .map((transactions) => transactions.firstOrNull?.date);

  /// Keeps the reminders up to date for the rest of the app lifetime
  void start() {
    if (_started || !NotificationService.instance.isSupported) return;

    _started = true;

    _lastTransactionDate
        .debounceTime(const Duration(seconds: 1))
        .listen((_) => sync());
  }

  /// Replaces the scheduled reminders with the ones that correspond to the date
  /// of the last transaction and the current settings
  Future<void> sync() async {
    final notifications = NotificationService.instance;

    if (!notifications.isSupported) return;

    for (var i = 0; i < _daysAfterLastTransaction.length; i++) {
      await notifications.cancel(_firstId + i);
    }

    if (!isEnabled || !await notifications.areNotificationsEnabled()) return;

    final lastTransactionDate = await _lastTransactionDate.first;

    // Nothing to remind if the user has not started using the app yet
    if (lastTransactionDate == null) return;

    final now = DateTime.now();
    final time = remindersTime;

    for (var i = 0; i < _daysAfterLastTransaction.length; i++) {
      final days = _daysAfterLastTransaction[i];

      final reminderDate = DateTime(
        lastTransactionDate.year,
        lastTransactionDate.month,
        lastTransactionDate.day + days,
        time.hour,
        time.minute,
      );

      if (!reminderDate.isAfter(now)) continue;

      await notifications.schedule(
        id: _firstId + i,
        title: t.notifications.inactivity_title,
        body: t.notifications.inactivity_body(days: days),
        date: reminderDate,
      );
    }
  }
}
