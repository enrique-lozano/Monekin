import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:monekin/i18n/generated/translations.g.dart';
import 'package:timezone/timezone.dart' as tz;

/// Shows and schedules local notifications. Everything is computed and
/// delivered on-device, no server involved.
///
/// Only Android and Windows are supported; on any other platform the methods
/// do nothing.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const _channelId = 'reminders';

  final _plugin = FlutterLocalNotificationsPlugin();

  Future<void>? _initFuture;

  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.windows);

  /// Initializes the plugin. Safe to call many times.
  Future<void> init() => _initFuture ??= _init();

  Future<void> _init() async {
    if (!isSupported) return;

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        windows: WindowsInitializationSettings(
          appName: 'Monekin',
          appUserModelId: 'com.monekin.app',
          guid: '74995651-f5b2-4012-99a3-ae5918ed8bda',
        ),
      ),
    );
  }

  /// Whether notifications are currently allowed, without asking the user
  Future<bool> areNotificationsEnabled() async {
    if (!isSupported) return false;

    await init();

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    return await android?.areNotificationsEnabled() ?? true;
  }

  /// Asks the user for the permission to show notifications (Android 13+).
  /// Returns whether notifications are allowed.
  Future<bool> requestPermission() async {
    if (!isSupported) return false;

    await init();

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    return await android?.requestNotificationsPermission() ?? true;
  }

  NotificationDetails get _details => NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      t.notifications.channel_name,
      channelDescription: t.notifications.channel_descr,
    ),
    windows: const WindowsNotificationDetails(),
  );

  Future<void> showNow({
    required int id,
    required String title,
    required String body,
  }) async {
    if (!await requestPermission()) return;

    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: _details,
    );
  }

  /// Schedules a notification for [date]. Using the same [id] again replaces
  /// the previous one.
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime date,
  }) async {
    if (!await requestPermission()) return;

    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      // Only the instant matters for one-off notifications, so UTC is enough
      // and no time zone lookup is needed
      scheduledDate: tz.TZDateTime.from(date, tz.UTC),
      notificationDetails: _details,
      // Reminders don't need to be exact, so we avoid the exact alarm permission
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  Future<void> cancel(int id) async {
    if (!isSupported) return;

    await init();
    await _plugin.cancel(id: id);
  }
}
