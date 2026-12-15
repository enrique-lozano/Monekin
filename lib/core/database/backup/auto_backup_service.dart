import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:monekin/core/database/backup/auto_backup_logic.dart';
import 'package:monekin/core/database/backup/backup_database_service.dart';
import 'package:monekin/core/database/services/app-data/app_data_service.dart';
import 'package:monekin/core/database/services/user-setting/user_setting_service.dart';
import 'package:monekin/core/services/notifications/notification_service.dart';
import 'package:monekin/core/services/plus/plus_service.dart';
import 'package:monekin/i18n/generated/translations.g.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:saf_stream/saf_stream.dart';
import 'package:saf_util/saf_util.dart';

/// Creates the automatic local backups of the database in a folder selected by
/// the user, keeping only the latest ones.
///
/// There is no background execution: the backup is checked when the app starts
/// and when it goes to the background.
class AutoBackupService {
  AutoBackupService._();
  static final AutoBackupService instance = AutoBackupService._();

  static const _failureNotificationId = 3000;

  bool _started = false;
  bool _failedThisSession = false;
  Future<void>? _current;

  bool get isSupported => !kIsWeb;

  bool get isEnabled => appStateSettings[SettingKey.autoBackupEnabled] == '1';

  String? get folder => appStateSettings[SettingKey.autoBackupFolder];

  /// The saved frequency, or weekly if it needs Plus and it is not active
  AutoBackupFrequency get frequency {
    final saved = AutoBackupFrequency.fromSetting(
      appStateSettings[SettingKey.autoBackupFrequency],
    );

    return saved.requiresPlus && !PlusService.instance.isPlusActive
        ? AutoBackupFrequency.weekly
        : saved;
  }

  int get keep =>
      int.tryParse(appStateSettings[SettingKey.autoBackupKeep] ?? '') ??
      AutoBackupLogic.defaultKeep;

  DateTime? get lastBackupDate =>
      DateTime.tryParse(appStateData[AppDataKey.autoBackupLastDate] ?? '');

  String? get lastError => appStateData[AppDataKey.autoBackupLastError];

  /// Starts checking if a backup is needed for the rest of the app lifetime
  void start() {
    if (_started || !isSupported) return;

    _started = true;

    // `hidden` is reached both when the app goes to the background on mobile
    // and when the window is minimized on desktop (but not when it just loses
    // the focus, as `inactive` does)
    AppLifecycleListener(onHide: () => unawaited(runIfDue()));

    unawaited(runIfDue());
  }

  /// Makes a backup only if they are enabled and the last one is old enough.
  /// After a failure it is not tried again until the next app launch.
  Future<void> runIfDue() async {
    if (!isEnabled || folder == null || _current != null) return;
    if (_failedThisSession) return;

    if (!AutoBackupLogic.isDue(
      lastBackup: lastBackupDate,
      now: DateTime.now(),
      frequency: frequency,
    )) {
      return;
    }

    try {
      await backupNow();
    } catch (_) {
      _failedThisSession = true;

      await _notifyFailure();
    }
  }

  /// Makes a backup right now in the selected folder, throwing if it fails.
  /// The result is also saved, to be shown in the settings.
  Future<void> backupNow() =>
      _current ??= _backupNow().whenComplete(() => _current = null);

  Future<void> _backupNow() async {
    final appData = AppDataService.instance;

    try {
      final destination = folder;

      if (destination == null) {
        throw Exception('No backup folder selected');
      }

      final now = DateTime.now();
      final fileName = AutoBackupLogic.fileName(now);
      final bytes = await BackupDatabaseService().getDbFileInBytes();

      if (Platform.isAndroid) {
        await _saveInSaf(destination, fileName, bytes);
      } else {
        await _saveInDirectory(destination, fileName, bytes);
      }

      await BackupDatabaseService().recordBackupDone(date: now);

      await appData.setItem(
        AppDataKey.autoBackupLastDate,
        now.toIso8601String(),
      );
      await appData.setItem(AppDataKey.autoBackupLastError, null);

      _failedThisSession = false;
    } catch (e) {
      await appData.setItem(AppDataKey.autoBackupLastError, e.toString());

      rethrow;
    }
  }

  Future<void> _saveInDirectory(
    String directoryPath,
    String fileName,
    Uint8List bytes,
  ) async {
    final directory = Directory(directoryPath);

    if (!await directory.exists()) {
      throw FileSystemException(
        'The backup folder does not exist',
        directoryPath,
      );
    }

    // Written with a temporary name so an interrupted backup is never mistaken
    // for a valid one
    final partialFile = File(path.join(directoryPath, '$fileName.part'));

    await partialFile.writeAsBytes(bytes, flush: true);
    await partialFile.rename(path.join(directoryPath, fileName));

    final names = await directory
        .list()
        .where((entity) => entity is File)
        .map((entity) => path.basename(entity.path))
        .toList();

    for (final name in AutoBackupLogic.backupsToDelete(names, keep)) {
      try {
        await File(path.join(directoryPath, name)).delete();
      } catch (_) {
        // Not being able to delete an old backup must not fail the new one
      }
    }
  }

  Future<void> _saveInSaf(
    String treeUri,
    String fileName,
    Uint8List bytes,
  ) async {
    final safUtil = SafUtil();

    if (!await safUtil.hasPersistedPermission(
      treeUri,
      checkRead: true,
      checkWrite: true,
    )) {
      throw Exception('The permission to write in the backup folder was lost');
    }

    final tempFile = File(
      path.join((await getTemporaryDirectory()).path, fileName),
    );

    try {
      await tempFile.writeAsBytes(bytes, flush: true);

      final created = await SafStream().pasteLocalFile(
        tempFile.path,
        treeUri,
        fileName,
        'application/octet-stream',
      );

      final createdUri = created.uri.toString();
      final stat = await safUtil.stat(createdUri, false);

      if (stat == null || stat.length != bytes.length) {
        // Don't leave a corrupt file that could be taken as a valid backup
        await safUtil.delete(createdUri, false).catchError((_) {});

        throw Exception('The backup file could not be written completely');
      }

      final files = await safUtil.list(treeUri);
      final filesByName = {
        for (final file in files)
          if (!file.isDir) file.name: file,
      };

      for (final name in AutoBackupLogic.backupsToDelete(
        filesByName.keys,
        keep,
      )) {
        try {
          await safUtil.delete(filesByName[name]!.uri, false);
        } catch (_) {
          // Not being able to delete an old backup must not fail the new one
        }
      }
    } finally {
      try {
        await tempFile.delete();
      } catch (_) {}
    }
  }

  /// Lets the user pick the folder of the backups. Returns `null` if canceled.
  Future<String?> pickFolder() async {
    if (Platform.isAndroid) {
      final directory = await SafUtil().pickDirectory(
        writePermission: true,
        persistablePermission: true,
      );

      return directory?.uri;
    }

    return FilePicker.getDirectoryPath();
  }

  /// Readable name of a folder returned by [pickFolder]
  Future<String> getFolderName(String folder) async {
    if (!Platform.isAndroid) return path.basename(folder);

    try {
      return (await SafUtil().documentFileFromUri(folder, true))?.name ??
          folder;
    } catch (_) {
      return folder;
    }
  }

  /// The folder and the permission of the backups belong to the device, so
  /// after restoring a database they are not valid and must be selected again.
  /// The state maps must already be reloaded from the restored database.
  Future<void> resetAfterRestore() async {
    final settings = UserSettingService.instance;
    final appData = AppDataService.instance;

    await settings.setItem(SettingKey.autoBackupEnabled, '0');
    await settings.setItem(SettingKey.autoBackupFolder, null);
    await appData.setItem(AppDataKey.autoBackupLastDate, null);
    await appData.setItem(AppDataKey.autoBackupLastError, null);
  }

  Future<void> _notifyFailure() async {
    final notifications = NotificationService.instance;

    if (!notifications.isSupported ||
        !await notifications.areNotificationsEnabled()) {
      return;
    }

    await notifications.showNow(
      id: _failureNotificationId,
      title: t.notifications.auto_backup_failed_title,
      body: t.notifications.auto_backup_failed_body,
    );
  }
}
