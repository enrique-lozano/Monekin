import 'package:flutter_test/flutter_test.dart';
import 'package:monekin/core/database/backup/auto_backup_logic.dart';

void main() {
  group('isDue', () {
    final now = DateTime(2026, 12, 10, 12);

    test('is due when there is no previous backup', () {
      expect(AutoBackupLogic.isDue(lastBackup: null, now: now), isTrue);
    });

    test('is not due before a week', () {
      final last = now.subtract(const Duration(days: 6, hours: 23));

      expect(AutoBackupLogic.isDue(lastBackup: last, now: now), isFalse);
    });

    test('is due after exactly a week', () {
      final last = now.subtract(const Duration(days: 7));

      expect(AutoBackupLogic.isDue(lastBackup: last, now: now), isTrue);
    });

    test('is due when the clock was moved back', () {
      final last = now.add(const Duration(hours: 1));

      expect(AutoBackupLogic.isDue(lastBackup: last, now: now), isTrue);
    });
  });

  group('monthly frequency', () {
    final now = DateTime(2026, 12, 10, 12);

    bool isDue(Duration elapsed) => AutoBackupLogic.isDue(
      lastBackup: now.subtract(elapsed),
      now: now,
      frequency: AutoBackupFrequency.monthly,
    );

    test('is not due before a month', () {
      expect(isDue(const Duration(days: 29, hours: 23)), isFalse);
      expect(isDue(const Duration(days: 8)), isFalse);
    });

    test('is due after a month', () {
      expect(isDue(const Duration(days: 30)), isTrue);
    });
  });

  group('daily frequency', () {
    final now = DateTime(2026, 12, 10, 9);

    bool isDue(DateTime last) => AutoBackupLogic.isDue(
      lastBackup: last,
      now: now,
      frequency: AutoBackupFrequency.daily,
    );

    test('is not due on the same day', () {
      expect(isDue(DateTime(2026, 12, 10, 0, 1)), isFalse);
    });

    test('is due on the next day even if less than 24 hours passed', () {
      expect(isDue(DateTime(2026, 12, 9, 20)), isTrue);
    });

    test('is due when the clock was moved back', () {
      expect(isDue(now.add(const Duration(hours: 1))), isTrue);
    });
  });

  test('only daily requires Plus', () {
    expect(AutoBackupFrequency.values.where((f) => f.requiresPlus), [
      AutoBackupFrequency.daily,
    ]);
    expect(AutoBackupFrequency.fromSetting('daily'), AutoBackupFrequency.daily);
  });

  test('the frequency of the settings defaults to weekly', () {
    expect(AutoBackupFrequency.fromSetting(null), AutoBackupFrequency.weekly);
    expect(AutoBackupFrequency.fromSetting('x'), AutoBackupFrequency.weekly);
    expect(
      AutoBackupFrequency.fromSetting('monthly'),
      AutoBackupFrequency.monthly,
    );
  });

  group('backupsToDelete', () {
    final backups = [
      'monekin_autobackup_20261101_090000.db',
      'monekin_autobackup_20261108_090000.db',
      'monekin_autobackup_20261115_090000.db',
      'monekin_autobackup_20261122_090000.db',
    ];

    test('deletes the oldest ones, keeping the newest', () {
      expect(AutoBackupLogic.backupsToDelete(backups, 3), [
        'monekin_autobackup_20261101_090000.db',
      ]);
    });

    test('deletes nothing if there are not more than the ones to keep', () {
      expect(AutoBackupLogic.backupsToDelete(backups, 4), isEmpty);
      expect(AutoBackupLogic.backupsToDelete(backups, 10), isEmpty);
    });

    test('never deletes files that were not created by the app', () {
      final names = [
        ...backups.reversed,
        'monekin_autobackup_20261101_090000.db.part',
        'monekin_autobackup_renamed.db',
        'monekin-20200101-100000.db',
        'photo.jpg',
      ];

      expect(AutoBackupLogic.backupsToDelete(names, 1), [
        'monekin_autobackup_20261115_090000.db',
        'monekin_autobackup_20261108_090000.db',
        'monekin_autobackup_20261101_090000.db',
      ]);
    });

    test('always keeps at least the newest backup', () {
      expect(AutoBackupLogic.backupsToDelete(backups, 0), hasLength(3));
    });
  });

  test('fileName matches the pattern used to find the backups', () {
    final name = AutoBackupLogic.fileName(DateTime(2026, 1, 2, 3, 4, 5));

    expect(name, 'monekin_autobackup_20260102_030405.db');
    expect(AutoBackupLogic.fileNamePattern.hasMatch(name), isTrue);
  });

  group('needsBackupReminder', () {
    final now = DateTime(2026, 12, 10);

    bool needs({
      int currentCount = 100,
      int? countAtLastBackup = 0,
      bool hasAccounts = true,
      DateTime? snoozedUntil,
    }) => AutoBackupLogic.needsBackupReminder(
      currentCount: currentCount,
      countAtLastBackup: countAtLastBackup,
      hasAccounts: hasAccounts,
      snoozedUntil: snoozedUntil,
      now: now,
    );

    test('is needed from 50 changes', () {
      expect(needs(currentCount: 49), isFalse);
      expect(needs(currentCount: 50), isTrue);
    });

    test('counts the changes since the last backup, in any direction', () {
      expect(needs(currentCount: 130, countAtLastBackup: 100), isFalse);
      expect(needs(currentCount: 150, countAtLastBackup: 100), isTrue);
      expect(needs(currentCount: 20, countAtLastBackup: 100), isTrue);
    });

    test('a user that never made a backup starts counting from zero', () {
      expect(needs(currentCount: 60, countAtLastBackup: null), isTrue);
    });

    test('is not needed without accounts or transactions', () {
      expect(needs(hasAccounts: false), isFalse);
      expect(needs(currentCount: 0, countAtLastBackup: 80), isFalse);
    });

    test('is not needed while it is snoozed', () {
      expect(needs(snoozedUntil: now.add(const Duration(days: 1))), isFalse);
      expect(
        needs(snoozedUntil: now.subtract(const Duration(days: 1))),
        isTrue,
      );
    });
  });
}
