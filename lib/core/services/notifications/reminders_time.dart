import 'package:material_ui/material_ui.dart';
import 'package:monekin/core/database/services/user-setting/user_setting_service.dart';

/// Time of the day at which the reminders are shown (09:00 by default)
TimeOfDay get remindersTime {
  final parts = (appStateSettings[SettingKey.remindersTime] ?? '09:00').split(
    ':',
  );

  return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
}
