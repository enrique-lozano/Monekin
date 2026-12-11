import 'package:material_ui/material_ui.dart';
import 'package:monekin/app/settings/pages/backup/export_page.dart';
import 'package:monekin/core/database/backup/auto_backup_logic.dart';
import 'package:monekin/core/database/services/app-data/app_data_service.dart';
import 'package:monekin/core/database/services/transaction/transaction_service.dart';
import 'package:monekin/core/database/services/user-setting/user_setting_service.dart';
import 'package:monekin/core/presentation/widgets/dashboard_message_card.dart';
import 'package:monekin/core/presentation/widgets/inline_info_card.dart';
import 'package:monekin/core/routes/route_utils.dart';
import 'package:monekin/i18n/generated/translations.g.dart';
import 'package:rxdart/rxdart.dart';

/// Dashboard card that warns the user about the changes made since the last
/// backup. It is not shown while the automatic backups are enabled, nor until
/// the user has an account and transactions. Any backup makes it disappear.
class BackupReminderCard extends StatefulWidget {
  const BackupReminderCard({super.key});

  @override
  State<BackupReminderCard> createState() => _BackupReminderCardState();
}

class _BackupReminderCardState extends State<BackupReminderCard> {
  static const _snoozeDuration = Duration(days: 7);

  /// Number of changes since the last backup, or `null` if the card should not
  /// be shown
  late final Stream<({int changes, bool neverBackedUp})?> _stream =
      Rx.combineLatest5(
        TransactionService.instance.countTransactions(
          convertToPreferredCurrency: false,
        ),
        TransactionService.instance.checkIfCreateTransactionIsPossible(),
        AppDataService.instance.getAppDataItem(
          AppDataKey.lastBackupTransactionCount,
        ),
        AppDataService.instance.getAppDataItem(
          AppDataKey.backupReminderSnoozedUntil,
        ),
        UserSettingService.instance.getSettingFromDB(
          SettingKey.autoBackupEnabled,
        ),
        (
          int count,
          bool hasAccounts,
          String? countAtLastBackup,
          String? snoozedUntil,
          String? autoBackupEnabled,
        ) {
          if (autoBackupEnabled == '1') return null;

          final savedCount = int.tryParse(countAtLastBackup ?? '');

          final needsReminder = AutoBackupLogic.needsBackupReminder(
            currentCount: count,
            countAtLastBackup: savedCount,
            hasAccounts: hasAccounts,
            snoozedUntil: DateTime.tryParse(snoozedUntil ?? ''),
            now: DateTime.now(),
          );

          if (!needsReminder) return null;

          return (
            changes: AutoBackupLogic.changesSinceBackup(count, savedCount),
            neverBackedUp: savedCount == null,
          );
        },
      );

  Future<void> _snooze() => AppDataService.instance.setItem(
    AppDataKey.backupReminderSnoozedUntil,
    DateTime.now().add(_snoozeDuration).toIso8601String(),
  );

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: _stream,
      builder: (context, snapshot) {
        final state = snapshot.data;

        if (state == null) return const SizedBox.shrink();

        const mode = InlineInfoCardMode.warn;

        return DashboardMessageCard(
          mode: mode,
          icon: Icons.shield_moon_rounded,
          title: state.neverBackedUp
              ? t.home.backup_reminder.title_never
              : t.home.backup_reminder.title(n: state.changes),
          message: t.home.backup_reminder.descr,
          actions: [
            FilledButton.icon(
              style: DashboardMessageCard.primaryActionStyle(context, mode),
              onPressed: () =>
                  RouteUtils.showResponsiveForm(const ExportDataPage()),
              icon: const Icon(Icons.backup_rounded),
              label: Text(t.home.backup_reminder.action),
            ),
            TextButton(
              style: DashboardMessageCard.secondaryActionStyle(context, mode),
              onPressed: _snooze,
              child: Text(t.home.backup_reminder.dismiss),
            ),
          ],
        );
      },
    );
  }
}
