import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monekin/core/database/app_db.dart';
import 'package:monekin/core/database/services/app-data/app_data_service.dart';
import 'package:monekin/core/database/services/shared/key_value_pair.dart';
import 'package:monekin/core/database/services/shared/key_value_service.dart';

class _TestAppDataService
    extends KeyValueService<AppDataKey, AppData, AppDataData> {
  _TestAppDataService(AppDB db, Map<AppDataKey, String?> state)
    : super(
        db: db,
        table: db.appData,
        globalStateMap: state,
        rowToKeyPairInstance: (row) => KeyValuePairInDB.fromAppData(row),
        toDbRow: (x) => x.toAppDataItem(),
      );
}

void main() {
  late AppDB db;
  late Map<AppDataKey, String?> state;
  late _TestAppDataService service;

  setUp(() {
    db = AppDB.forTesting(NativeDatabase.memory());
    state = {};
    service = _TestAppDataService(db, state);
  });

  tearDown(() async {
    await db.close();
  });

  test('initializeGlobalStateMap loads the values stored in the DB', () async {
    await service.setItem(AppDataKey.introSeen, '1');
    state.clear();

    await service.initializeGlobalStateMap();

    expect(state, {AppDataKey.introSeen: '1'});
  });

  test('initializeGlobalStateMap drops the keys missing from the DB', () async {
    // Cached values that belong to a database that was just replaced
    state[AppDataKey.introSeen] = '0';
    state[AppDataKey.lastExportDate] = '2026-01-01';

    await db
        .into(db.appData)
        .insert(
          AppDataData(appDataKey: AppDataKey.introSeen, appDataValue: '1'),
        );

    await service.initializeGlobalStateMap();

    expect(state, {AppDataKey.introSeen: '1'});
  });

  test(
    'setItem persists a value equal to a stale cached one after a reload',
    () async {
      state[AppDataKey.introSeen] = '1';
      expect(await service.setItem(AppDataKey.introSeen, '1'), isFalse);

      await service.initializeGlobalStateMap();

      expect(await service.setItem(AppDataKey.introSeen, '1'), isTrue);
      final rows = await db.select(db.appData).get();
      expect(rows.single.appDataValue, '1');
    },
  );
}
