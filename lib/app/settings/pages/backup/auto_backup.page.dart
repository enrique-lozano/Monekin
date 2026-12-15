import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monekin/app/layout/page_framework.dart';
import 'package:monekin/app/plus/plus.page.dart';
import 'package:monekin/app/settings/widgets/settings_list_utils.dart';
import 'package:monekin/core/database/backup/auto_backup_logic.dart';
import 'package:monekin/core/database/backup/auto_backup_service.dart';
import 'package:monekin/core/database/services/user-setting/user_setting_service.dart';
import 'package:monekin/core/presentation/helpers/snackbar.dart';
import 'package:monekin/core/presentation/styles/button_styles.dart';
import 'package:monekin/core/presentation/widgets/inline_info_card.dart';
import 'package:monekin/core/presentation/widgets/monekin_dropdown_select.dart';
import 'package:monekin/core/presentation/widgets/persistent_footer_button.dart';
import 'package:monekin/core/presentation/widgets/plus_badge.dart';
import 'package:monekin/i18n/generated/translations.g.dart';

class AutoBackupPage extends StatefulWidget {
  const AutoBackupPage({super.key});

  @override
  State<AutoBackupPage> createState() => _AutoBackupPageState();
}

class _AutoBackupPageState extends State<AutoBackupPage> {
  final _service = AutoBackupService.instance;
  final _settings = UserSettingService.instance;

  bool _isBackingUp = false;
  Key _frequencyDropdownKey = UniqueKey();

  Future<void> _backupNow() async {
    if (_isBackingUp) return;

    setState(() => _isBackingUp = true);

    try {
      await _service.backupNow();

      MonekinSnackbar.success(SnackbarParams(t.backup.auto.success));
    } catch (err) {
      MonekinSnackbar.error(SnackbarParams.fromError(err));
    } finally {
      if (mounted) setState(() => _isBackingUp = false);
    }
  }

  /// Asks for a folder and saves it. Returns whether a folder was selected
  Future<bool> _selectFolder() async {
    final folder = await _service.pickFolder();

    if (folder == null) {
      MonekinSnackbar.info(SnackbarParams(t.backup.no_directory_selected));
      return false;
    }

    await _settings.setItem(SettingKey.autoBackupFolder, folder);

    return true;
  }

  Future<void> _changeFolder() async {
    if (!await _selectFolder()) return;

    if (mounted) setState(() {});

    // Check that the new folder works without waiting for the next backup
    await _backupNow();
  }

  Future<void> _toggle(bool enable) async {
    if (!enable) {
      await _settings.setItem(SettingKey.autoBackupEnabled, '0');

      if (mounted) setState(() {});

      return;
    }

    if (_service.folder == null && !await _selectFolder()) return;

    await _settings.setItem(SettingKey.autoBackupEnabled, '1');

    if (mounted) setState(() {});

    // Done now so the user knows soon if something is wrong
    await _backupNow();
  }

  Future<void> _changeFrequency(AutoBackupFrequency frequency) async {
    if (frequency.requiresPlus && !PlusPage.requirePlus()) {
      // Show the saved frequency again in the dropdown
      setState(() => _frequencyDropdownKey = UniqueKey());

      return;
    }

    await _settings.setItem(SettingKey.autoBackupFrequency, frequency.name);

    if (mounted) setState(() {});
  }

  Future<void> _changeKeep(int keep) async {
    await _settings.setItem(SettingKey.autoBackupKeep, keep.toString());

    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final isEnabled = _service.isEnabled;
    final lastBackup = _service.lastBackupDate;
    final lastError = _service.lastError;
    final folder = _service.folder;

    return PageFramework(
      title: t.backup.auto.title,
      persistentFooterButtons: [
        PersistentFooterButton(
          child: FilledButton.icon(
            icon: _isBackingUp
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.backup_rounded),
            label: Text(t.backup.auto.backup_now),
            style: getBigButtonStyle(context),
            onPressed: !isEnabled || folder == null || _isBackingUp
                ? null
                : _backupNow,
          ),
        ),
      ],
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 12),
        child: ListTileTheme(
          data: getSettingListTileStyle(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  t.backup.auto.descr,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              SwitchListTile(
                title: Text(t.backup.auto.enable),
                subtitle: Text(t.backup.auto.enable_descr),
                value: isEnabled,
                onChanged: _isBackingUp ? null : _toggle,
              ),
              createListSeparator(context, t.backup.auto.settings),
              ListTile(
                enabled: isEnabled,
                leading: const Icon(Icons.folder_rounded),
                title: Text(t.backup.auto.folder),
                subtitle: folder == null
                    ? Text(t.backup.auto.no_folder)
                    : FutureBuilder(
                        future: _service.getFolderName(folder),
                        builder: (context, snapshot) =>
                            Text(snapshot.data ?? '...'),
                      ),
                onTap: _isBackingUp ? null : _changeFolder,
              ),
              ListTile(
                enabled: isEnabled,
                leading: const Icon(Icons.update_rounded),
                title: Text(t.backup.auto.frequency),
                trailing: MonekinDropdownSelect<AutoBackupFrequency>(
                  key: _frequencyDropdownKey,
                  initial: _service.frequency,
                  items: AutoBackupFrequency.values,
                  enabled: isEnabled,
                  getLabel: (frequency) => switch (frequency) {
                    AutoBackupFrequency.daily =>
                      t.general.time.periodicity.diary,
                    AutoBackupFrequency.weekly =>
                      t.general.time.periodicity.weekly,
                    AutoBackupFrequency.monthly =>
                      t.general.time.periodicity.monthly,
                  },
                  getTrailing: (frequency) =>
                      frequency.requiresPlus ? const PlusBadge() : null,
                  onChanged: _changeFrequency,
                ),
              ),
              ListTile(
                enabled: isEnabled,
                leading: const Icon(Icons.history_rounded),
                title: Text(t.backup.auto.keep),
                subtitle: Text(t.backup.auto.keep_descr),
                trailing: MonekinDropdownSelect<int>(
                  initial: AutoBackupLogic.keepOptions.contains(_service.keep)
                      ? _service.keep
                      : AutoBackupLogic.defaultKeep,
                  items: AutoBackupLogic.keepOptions,
                  enabled: isEnabled,
                  getLabel: (n) => '$n',
                  onChanged: _changeKeep,
                ),
              ),
              createListSeparator(context, t.backup.auto.status),
              ListTile(
                leading: const Icon(Icons.event_available_rounded),
                title: Text(t.backup.auto.last_backup),
                subtitle: Text(
                  lastBackup == null
                      ? t.backup.auto.never
                      : DateFormat.yMMMd().add_Hm().format(lastBackup),
                ),
              ),
              if (lastError != null)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  child: InlineInfoCard(
                    mode: InlineInfoCardMode.warn,
                    text: t.backup.auto.last_failed(error: lastError),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: InlineInfoCard(
                  mode: InlineInfoCardMode.info,
                  text: t.backup.auto.rename_warning,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
