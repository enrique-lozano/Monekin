import 'package:monekin/core/services/notifications/inactivity_reminder_service.dart';
import 'package:monekin/core/services/notifications/recurring_reminders_service.dart';

/// Replaces all the scheduled reminders with the ones that correspond to the
/// current data and settings
Future<void> syncAllReminders() async {
  await RecurringRemindersService.instance.sync();
  await InactivityReminderService.instance.sync();
}
