import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:monekin/app/layout/page_framework.dart';
import 'package:monekin/app/settings/widgets/monekin_tile_switch.dart';
import 'package:monekin/app/settings/widgets/settings_list_utils.dart';
import 'package:monekin/core/database/services/user-setting/user_setting_service.dart';
import 'package:monekin/core/extensions/padding.extension.dart';
import 'package:monekin/core/services/notifications/notification_service.dart';
import 'package:monekin/core/services/notifications/recurring_reminders_service.dart';
import 'package:monekin/i18n/generated/translations.g.dart';
import 'package:permission_handler/permission_handler.dart';

class NotificationsSettingsPage extends StatefulWidget {
  const NotificationsSettingsPage({super.key});

  @override
  State<NotificationsSettingsPage> createState() =>
      _NotificationsSettingsPageState();
}

class _NotificationsSettingsPageState extends State<NotificationsSettingsPage> {
  late final AppLifecycleListener _lifecycleListener;

  bool _permissionGranted = true;

  @override
  void initState() {
    super.initState();

    unawaited(_refreshPermission());

    // The user may enable the notifications from the system settings
    _lifecycleListener = AppLifecycleListener(onResume: _refreshPermission);
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    super.dispose();
  }

  Future<void> _refreshPermission() async {
    final granted = await NotificationService.instance
        .areNotificationsEnabled();

    if (mounted) setState(() => _permissionGranted = granted);
  }

  Future<void> _pickTime() async {
    final reminders = RecurringRemindersService.instance;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: reminders.time,
    );

    if (pickedTime == null) return;

    await UserSettingService.instance.setItem(
      SettingKey.remindersTime,
      '${pickedTime.hour.toString().padLeft(2, '0')}:'
      '${pickedTime.minute.toString().padLeft(2, '0')}',
    );

    await reminders.sync();

    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final reminders = RecurringRemindersService.instance;

    return PageFramework(
      title: t.settings.notifications.menu_title,
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16).withSafeBottom(context),
        child: ListTileTheme(
          data: getSettingListTileStyle(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!_permissionGranted)
                ListTile(
                  leading: Icon(
                    Icons.notifications_off_rounded,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: Text(t.settings.notifications.permission_denied),
                  subtitle: Text(
                    t.settings.notifications.permission_denied_descr,
                  ),
                  onTap: openAppSettings,
                ),
              createListSeparator(context, t.settings.notifications.reminders),
              MonekinTileSwitch(
                title: t.settings.notifications.recurring.title,
                subtitle: t.settings.notifications.recurring.descr,
                icon: const Icon(Icons.event_repeat_rounded),
                initialValue: reminders.isEnabled,
                onSwitch: (value) async {
                  if (value &&
                      !await NotificationService.instance.requestPermission()) {
                    await _refreshPermission();

                    // Restores the switch to its previous value
                    throw Exception('Notifications permission denied');
                  }

                  await UserSettingService.instance.setItem(
                    SettingKey.recurringReminders,
                    value ? '1' : '0',
                  );

                  await reminders.sync();
                },
              ),
              ListTile(
                leading: const Icon(Icons.access_time),
                title: Text(t.settings.notifications.time),
                trailing: Text(reminders.time.format(context)),
                onTap: _pickTime,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
