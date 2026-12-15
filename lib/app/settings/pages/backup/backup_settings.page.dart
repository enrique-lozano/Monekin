import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:monekin/app/layout/page_framework.dart';
import 'package:monekin/app/onboarding/intro.page.dart';
import 'package:monekin/app/settings/pages/backup/auto_backup.page.dart';
import 'package:monekin/app/settings/pages/backup/export_page.dart';
import 'package:monekin/app/settings/pages/backup/import_csv/import_csv.page.dart';
import 'package:monekin/app/settings/pages/backup/restore_backup.dart';
import 'package:monekin/core/database/app_db.dart';
import 'package:monekin/core/database/backup/auto_backup_logic.dart';
import 'package:monekin/core/database/backup/auto_backup_service.dart';
import 'package:monekin/core/database/utils/app_reset.dart';
import 'package:monekin/core/extensions/numbers.extensions.dart';
import 'package:monekin/core/presentation/helpers/snackbar.dart';
import 'package:monekin/core/presentation/widgets/confirm_dialog.dart';
import 'package:monekin/core/presentation/widgets/loading_overlay.dart';
import 'package:monekin/core/routes/destinations.dart';
import 'package:monekin/core/routes/route_utils.dart';
import 'package:monekin/core/utils/unique_app_widgets_keys.dart';
import 'package:monekin/i18n/generated/translations.g.dart';

import '../../widgets/settings_list_utils.dart';

class BackupSettingsPage extends StatefulWidget {
  const BackupSettingsPage({super.key});

  @override
  State<BackupSettingsPage> createState() => _BackupSettingsPageState();
}

class _BackupSettingsPageState extends State<BackupSettingsPage> {
  Future<void> _deleteAllData(BuildContext context) async {
    final confirmed = await confirmDialog(
      context,
      icon: Icons.delete_forever_rounded,
      dialogTitle: t.more.data.delete_all.confirm_title,
      contentParagraphs: [Text(t.more.data.delete_all.confirm_descr)],
      showCancelButton: true,
      confirmationText: t.ui_actions.continue_text,
    );

    if (confirmed != true || !context.mounted) return;

    final resetAppearance = ValueNotifier(false);

    final reallySure = await confirmDialog(
      context,
      icon: Icons.warning_rounded,
      dialogTitle: t.more.data.delete_all.final_confirm_title,
      contentParagraphs: [
        Text(t.more.data.delete_all.final_confirm_descr),
        ValueListenableBuilder(
          valueListenable: resetAppearance,
          builder: (context, value, _) => CheckboxListTile(
            value: value,
            onChanged: (v) => resetAppearance.value = v ?? false,
            title: Text(t.more.data.delete_all.reset_appearance),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
          ),
        ),
      ],
      showCancelButton: true,
      confirmationText: t.more.data.delete_all.action,
    );

    final shouldResetAppearance = resetAppearance.value;
    resetAppearance.dispose();

    if (reallySure != true || !context.mounted) return;

    final loadingOverlay = LoadingOverlay.of(context);
    loadingOverlay.show();

    try {
      await resetApp(resetAppearance: shouldResetAppearance);
      loadingOverlay.hide();

      RouteUtils.popAllRoutesExceptFirst();
      unawaited(RouteUtils.pushRoute(const IntroPage(), withReplacement: true));

      MonekinSnackbar.success(SnackbarParams(t.more.data.delete_all.success));
    } catch (e) {
      loadingOverlay.hide();

      MonekinSnackbar.error(SnackbarParams.fromError(e));
    }
  }

  String get _autoBackupStatus {
    final service = AutoBackupService.instance;

    if (!service.isEnabled) return t.backup.auto.inactive;

    final frequency = switch (service.frequency) {
      AutoBackupFrequency.daily => t.general.time.periodicity.diary,
      AutoBackupFrequency.weekly => t.general.time.periodicity.weekly,
      AutoBackupFrequency.monthly => t.general.time.periodicity.monthly,
    };

    return '${t.backup.auto.active} · $frequency';
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);

    return PageFramework(
      title: t.more.data.display,
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(top: 0),
        child: ListTileTheme(
          data: getSettingListTileStyle(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              createListSeparator(context, t.backup.import.title),
              ListTile(
                leading: Icon(
                  Icons.settings_backup_restore_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: Text(t.backup.import.restore_backup),
                subtitle: Text(t.backup.import.restore_backup_descr),
                minVerticalPadding: 16,
                onTap: () {
                  confirmDialog(
                    context,
                    icon: Icons.warning_rounded,
                    dialogTitle: t.backup.import.restore_backup_warn_title,
                    contentParagraphs: [
                      Text(t.backup.import.restore_backup_warn_description),
                    ],
                  ).then((value) {
                    if (value == null || !value) {
                      return;
                    }

                    pickAndRestoreBackup().then((restored) {
                      if (!restored) return;

                      RouteUtils.popAllRoutesExceptFirst();

                      tabsPageKey.currentState!.changePage(
                        AppMenuDestinationsID.dashboard,
                      );

                      MonekinSnackbar.success(
                        SnackbarParams(t.backup.import.success),
                      );
                    });
                  });
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.upload_file_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: Text(t.backup.import.manual_import.title),
                subtitle: Text(t.backup.import.manual_import.descr),
                minVerticalPadding: 16,
                onTap: () {
                  RouteUtils.showResponsiveForm(const ImportCSVPage());
                },
              ),
              createListSeparator(context, t.backup.export.title_short),
              ListTile(
                leading: Icon(
                  Icons.file_download_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: Text(t.backup.export.title),
                subtitle: Text(t.backup.export.description),
                minVerticalPadding: 16,
                onTap: () {
                  RouteUtils.showResponsiveForm(const ExportDataPage());
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.autorenew_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: Text(t.backup.auto.title),
                subtitle: Text(_autoBackupStatus),
                minVerticalPadding: 16,
                onTap: () {
                  RouteUtils.showResponsiveForm(const AutoBackupPage())
                      .then((_) {
                        if (mounted) setState(() {});
                      });
                },
              ),
              createListSeparator(context, t.more.data.delete_all.title),
              ListTile(
                leading: Icon(
                  Icons.delete_forever_rounded,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: Text(t.more.data.delete_all.action),
                subtitle: Text(t.more.data.delete_all.descr),
                minVerticalPadding: 16,
                onTap: () => _deleteAllData(context),
              ),
              createListSeparator(context, t.backup.about.title),
              ListTile(
                title: Text(t.backup.about.modify_date),
                trailing: FutureBuilder(
                  future: AppDB.instance.databasePath,
                  builder: (context, snapshot) {
                    final path = snapshot.data;

                    if (path == null || path.isEmpty) {
                      return const Text('----');
                    }

                    return Text(
                      DateFormat.yMMMd().add_Hm().format(
                        File(path).lastModifiedSync(),
                      ),
                    );
                  },
                ),
              ),
              ListTile(
                title: Text(t.backup.about.size),
                trailing: FutureBuilder(
                  future: AppDB.instance.getDatabaseFile().then(
                    (value) => value.stat(),
                  ),
                  builder: (context, snapshot) {
                    final fileStats = snapshot.data;

                    if (fileStats == null) {
                      return const Text('----');
                    }

                    return Text(fileStats.size.readableFileSize());
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
