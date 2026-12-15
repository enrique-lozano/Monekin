import 'package:monekin/core/database/app_db.dart';
import 'package:monekin/core/database/services/shared/key_value_pair.dart';
import 'package:monekin/core/database/services/shared/key_value_service.dart';

/// The keys of the avalaible settings of the app
enum AppDataKey {
  dbVersion,
  introSeen,
  lastExportDate,
  lastDashboardDatePeriod,
  dashboardBalanceScope,
  firstTransactionGuideDismissed,

  /// Last app version whose "What's new" has been handled (shown or skipped)
  lastVersionSeen,

  /// ISO 8601 date of the last successful automatic backup
  autoBackupLastDate,

  /// Error of the last automatic backup attempt, `null` if it succeeded
  autoBackupLastError,

  /// Number of transactions when the last `.db` backup was made. Used to know
  /// how many changes the user has done without a backup
  lastBackupTransactionCount,

  /// ISO 8601 date until which the backup reminder of the dashboard is hidden
  backupReminderSnoozedUntil,

  /// Anonymous ID that RevenueCat uses to know who owns Monekin Plus
  plusId,

  /// ISO 8601 date of the last automatic exchange rates update attempt
  exchangeRatesAutoUpdateLastDate,
}

final Map<AppDataKey, String?> appStateData = {};

class AppDataService extends KeyValueService<AppDataKey, AppData, AppDataData> {
  AppDataService._(AppDB db)
    : super(
        db: db,
        table: db.appData,
        globalStateMap: appStateData,
        rowToKeyPairInstance: (row) => KeyValuePairInDB.fromAppData(row),
        toDbRow: (x) => x.toAppDataItem(),
      );

  static final AppDataService _instance = AppDataService._(AppDB.instance);
  static AppDataService get instance => _instance;

  /// Resets the app state to a fresh install (the onboarding will be shown
  /// again), keeping only the database version and the Plus ID.
  Future<void> resetAppData() async {
    for (final key in AppDataKey.values) {
      if (key == AppDataKey.dbVersion ||
          key == AppDataKey.introSeen ||
          key == AppDataKey.plusId) {
        continue;
      }

      await setItem(key, null);
    }

    await setItem(AppDataKey.introSeen, '0', updateGlobalState: true);
  }

  Stream<String?> getAppDataItem(AppDataKey appDataKey) {
    return (db.select(db.appData)
          ..where((tbl) => tbl.appDataKey.equalsValue(appDataKey)))
        .map((e) => e.appDataValue)
        .watchSingleOrNull();
  }
}
