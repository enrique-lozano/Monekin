import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:monekin/core/database/app_db.dart';
import 'package:monekin/core/database/services/user-setting/user_setting_service.dart';
import 'package:monekin/core/models/account/account.dart';
import 'package:monekin/core/models/category/category.dart';
import 'package:monekin/core/models/date-utils/date_period.dart';
import 'package:monekin/core/models/date-utils/date_period_state.dart';
import 'package:monekin/core/models/transaction/transaction_status.enum.dart';
import 'package:monekin/core/models/transaction/transaction_type.enum.dart';
import 'package:monekin/core/presentation/widgets/transaction_filter/transaction_filter_set.dart';
import 'package:monekin/core/services/pdf_report/report_data_service.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _TempPaths extends PathProviderPlatform {
  _TempPaths(this.path);

  final String path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

/// Runs the report queries against a real database, in a temporary folder
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory directory;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('monekin_report');
    PathProviderPlatform.instance = _TempPaths(directory.path);
    appStateSettings[SettingKey.preferredCurrency] = 'EUR';

    final db = AppDB.instance;

    for (final id in ['bank', 'savings']) {
      await db
          .into(db.accounts)
          .insert(
            AccountInDB(
              id: id,
              name: id,
              iniValue: 100,
              date: DateTime(2026),
              type: AccountType.money,
              isSaving: false,
              trackingMode: AccountTrackingMode.transactions,
              iconId: 'wallet',
              displayOrder: 0,
              currencyId: 'EUR',
            ),
          );
    }

    await db
        .into(db.categories)
        .insert(
          const CategoryInDB(
            id: 'food',
            name: 'Food',
            iconId: 'food',
            color: 'FF0000',
            displayOrder: 0,
            type: CategoryType.E,
          ),
        );

    Future<void> insert(
      String id,
      DateTime date,
      double value, {
      TransactionType type = TransactionType.expense,
      TransactionStatus? status,
      String? to,
    }) => db
        .into(db.transactions)
        .insert(
          TransactionInDB(
            id: id,
            date: date,
            accountID: 'bank',
            receivingAccountID: to,
            categoryID: to == null ? 'food' : null,
            value: value,
            type: type,
            status: status,
            isHidden: false,
          ),
        );

    await insert('before', DateTime(2025, 10, 5), -1);
    await insert('previous', DateTime(2026, 4, 5), -20);
    await insert('expense', DateTime(2026, 5, 5), -30);
    await insert(
      'pending',
      DateTime(2026, 5, 6),
      -999,
      status: TransactionStatus.pending,
    );
    await insert(
      'transfer',
      DateTime(2026, 5, 7),
      10,
      type: TransactionType.transfer,
      to: 'savings',
    );
    await insert('after', DateTime(2026, 6, 1), -5);
  });

  tearDownAll(() async {
    await AppDB.instance.close();
    await directory.delete(recursive: true);
  });

  final may = DatePeriodState(
    datePeriod: DatePeriod.customRange(DateTime(2026, 5), DateTime(2026, 6)),
  );

  test('reports the movements and balances of a period', () async {
    final data = await ReportDataService.instance.getReportData(
      period: may,
      filters: const TransactionFilterSet(accountsIDs: ['bank']),
    );

    expect(data.transactions.map((tr) => tr.value), [-30, 10]);
    expect(data.accountNames, ['bank']);
    expect(data.rateDate, isNull);
    expect(data.cashFlow!.startingBalance, 100 - 1 - 20);
    expect(data.cashFlow!.expense, 30);
    expect(data.cashFlow!.transfers, -10);
    expect(data.cashFlow!.endingBalance, 39);
    expect(data.cashFlow!.otherChanges, closeTo(0, 1e-9));
    // The 31 days before May
    expect(data.previous!.expense, 20);
  });

  test('leaves balances out when the movements are filtered', () async {
    final data = await ReportDataService.instance.getReportData(
      period: may,
      filters: const TransactionFilterSet(categoriesIds: ['food']),
    );

    expect(data.transactions.map((tr) => tr.value), [-30]);
    expect(data.cashFlow, isNull);
    expect(data.filterLabels.single, contains('Food'));
  });
}
