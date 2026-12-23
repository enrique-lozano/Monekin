import 'package:monekin/core/database/app_db.dart';
import 'package:monekin/core/database/services/shared/key_value_pair.dart';
import 'package:monekin/core/database/services/shared/key_value_service.dart';
import 'package:monekin/core/database/sql/initial/seed.dart';
import 'package:monekin/main.dart';
import 'package:rxdart/rxdart.dart';

/// The keys of the avalaible settings of the app
enum SettingKey {
  preferredCurrency,
  userName,
  avatar,

  /// Text font to be used across the entire app. It's a string representing
  /// the font index in the font list, or `null` to use the platform font.
  font,

  /// User preferred language (locale) for the app. It's a string representing the locale languageTag, like "en", "zh-TW"...
  /// If `null`, the app will use the device locale, or the fallback locale if the device locale is not supported.
  appLanguage,

  /// Key to storage if the user will enter in the "private mode" when the app launches.
  privateModeAtLaunch,

  /// Key to storage if the app is locked behind the device authentication. Could be '1' (true) or '0' (false)
  appLock,

  /// Key to storage the app theme. Could be 'system', 'light' or 'dark'
  themeMode,

  /// Key to storage the app accentColor. It's a string representing the color in HEX format (without the `#`) or the string 'auto' to apply dynamic colors if possible (if not possible will default to the Monekin blue brand color)
  accentColor,

  /// Key to storage if the user have the AMOLED mode activated. Could be '1' (true) or '0' (false)
  amoledMode,

  transactionSwipeLeftAction,
  transactionSwipeRightAction,

  /// Default transaction type, "E", "I" or "T" as defined in the [TransactionType] enum.
  /// The default is "E" (Expense)
  defaultTransactionType,

  /// Json string representing the default values to be used when creating a new transaction
  /// Each value could be `null` to use no default value for that field
  defaultTransactionValues,

  /// List of fields that should use the last used value when creating a new transaction.
  /// Stored as a JSON list of strings (names of [TransactionFormField] enum).
  fieldsToUseLastUsedValue,

  /// Whether to show all decimals places even if there are trailing zeros
  showAllDecimals,

  /// Whether to show the tags of the transaction in the transaction list tiles
  transactionTileShowTags,

  /// Whether to show the time of the transaction in the transaction list tiles
  transactionTileShowTime,

  /// Whether to remind the user of the pending transactions (recurring, future
  /// or marked as pending) on the day they are due.
  /// Could be '1' (true) or '0' (false)
  pendingReminders,

  /// Whether to remind the user to log their transactions after some days
  /// without adding any. Could be '1' (true) or '0' (false)
  inactivityReminder,

  /// Time of the day (`HH:mm`) at which the reminders are shown. Defaults to 09:00
  remindersTime,

  /// Whether the automatic local backups are enabled. Could be '1' (true) or '0' (false)
  autoBackupEnabled,

  /// Folder in which the automatic backups are saved: a SAF tree URI on
  /// Android, a path on the rest of the platforms. `null` if not selected yet
  autoBackupFolder,

  /// How often the automatic backups are made: 'weekly' or 'monthly' (see
  /// `AutoBackupFrequency`). Defaults to weekly
  autoBackupFrequency,

  /// Number of automatic backups to keep in the folder (the oldest ones are
  /// deleted). Defaults to 5
  autoBackupKeep,

  /// Whether the exchange rates are updated automatically once a day (needs
  /// Monekin Plus). Could be '1' (true) or '0' (false)
  autoUpdateExchangeRates,
}

final Map<SettingKey, String?> appStateSettings = {};

/// Settings related to the language and appearance of the app
const _appearanceSettings = {
  SettingKey.font,
  SettingKey.appLanguage,
  SettingKey.themeMode,
  SettingKey.accentColor,
  SettingKey.amoledMode,
};

class UserSettingService
    extends KeyValueService<SettingKey, UserSettings, UserSetting> {
  UserSettingService._(AppDB db)
    : super(
        db: db,
        table: db.userSettings,
        globalStateMap: appStateSettings,
        rowToKeyPairInstance: (row) => KeyValuePairInDB.fromUserSetting(row),
        toDbRow: (x) => x.toUserSetting(),
      );

  static final UserSettingService _instance = UserSettingService._(
    AppDB.instance,
  );
  static UserSettingService get instance => _instance;

  /// Restores the settings to their initial values. The language and
  /// appearance settings are only restored if [includeAppearance] is `true`.
  Future<void> resetSettings({required bool includeAppearance}) async {
    for (final key in SettingKey.values) {
      if (!includeAppearance && _appearanceSettings.contains(key)) continue;

      await setItem(key, initialUserSettings[key]);
    }

    appStateKey.currentState?.refreshAppState();
  }

  Stream<String?> getSettingFromDB(SettingKey settingKey) {
    return (db.select(db.userSettings)
          ..where((tbl) => tbl.settingKey.equalsValue(settingKey)))
        .map((e) => e.settingValue)
        .watchSingleOrNull();
  }

  /// Reactive stream of the user profile (name + avatar). Emits a new value
  /// whenever either setting changes in the DB, so widgets displaying the
  /// profile can rebuild on their own without refreshing the whole app state.
  Stream<({String? userName, String? avatar})> getUserProfile() {
    return Rx.combineLatest2(
      getSettingFromDB(SettingKey.userName),
      getSettingFromDB(SettingKey.avatar),
      (userName, avatar) => (userName: userName, avatar: avatar),
    );
  }
}
