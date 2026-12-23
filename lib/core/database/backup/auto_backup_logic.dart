/// How often the automatic backups are made
enum AutoBackupFrequency {
  daily(Duration(days: 1), requiresPlus: true),
  weekly(Duration(days: 7)),
  monthly(Duration(days: 30));

  const AutoBackupFrequency(this.interval, {this.requiresPlus = false});

  final Duration interval;

  /// Whether the frequency is only available with Monekin Plus
  final bool requiresPlus;

  /// The frequency saved in the settings, weekly if there is none
  static AutoBackupFrequency fromSetting(String? value) => values.firstWhere(
    (frequency) => frequency.name == value,
    orElse: () => weekly,
  );
}

/// Pure rules of the automatic backups and the backup reminder, kept apart
/// from the file system so they can be unit tested.
abstract final class AutoBackupLogic {
  /// Prefix of the files created by the automatic backups. Only the files that
  /// match [fileNamePattern] are ever deleted by the rotation.
  static const filePrefix = 'monekin_autobackup_';

  static final fileNamePattern = RegExp(
    r'^monekin_autobackup_\d{8}_\d{6}\.db$',
  );

  static const keepOptions = [3, 5, 10];
  static const defaultKeep = 5;

  /// Changes without a backup from which the reminder is shown
  static const reminderThreshold = 50;

  static String fileName(DateTime date) {
    String two(int n) => n.toString().padLeft(2, '0');

    return '$filePrefix${date.year.toString().padLeft(4, '0')}'
        '${two(date.month)}${two(date.day)}_'
        '${two(date.hour)}${two(date.minute)}${two(date.second)}.db';
  }

  /// Whether a new automatic backup is needed. A [lastBackup] in the future
  /// means the clock was moved back, so a new one is made anyway.
  static bool isDue({
    required DateTime? lastBackup,
    required DateTime now,
    AutoBackupFrequency frequency = AutoBackupFrequency.weekly,
  }) {
    if (lastBackup == null) return true;

    if (now.isBefore(lastBackup)) return true;

    // A backup per calendar day, so opening the app earlier than yesterday's
    // backup time doesn't skip a day
    if (frequency == AutoBackupFrequency.daily) {
      return DateTime(now.year, now.month, now.day).isAfter(lastBackup);
    }

    return now.difference(lastBackup) >= frequency.interval;
  }

  /// Names of the backups to delete to keep only the newest [keep] ones. Files
  /// that were not created by the automatic backups are never returned.
  static List<String> backupsToDelete(Iterable<String> names, int keep) {
    final backups = names.where(fileNamePattern.hasMatch).toList()
      // The name has the date in a sortable format
      ..sort((a, b) => b.compareTo(a));

    return backups.skip(keep < 1 ? 1 : keep).toList();
  }

  /// Whether the reminder should be shown, given the transactions that the
  /// app had in the last backup and now.
  static bool needsBackupReminder({
    required int currentCount,
    required int? countAtLastBackup,
    required bool hasAccounts,
    required DateTime? snoozedUntil,
    required DateTime now,
  }) {
    if (!hasAccounts || currentCount == 0) return false;

    if (snoozedUntil != null && now.isBefore(snoozedUntil)) return false;

    return changesSinceBackup(currentCount, countAtLastBackup) >=
        reminderThreshold;
  }

  static int changesSinceBackup(int currentCount, int? countAtLastBackup) =>
      (currentCount - (countAtLastBackup ?? 0)).abs();
}
