import 'package:flutter_test/flutter_test.dart';
import 'package:monekin/core/database/app_db.dart';
import 'package:monekin/core/models/budget/target_progress_status.enum.dart';
import 'package:monekin/core/services/home_widgets/budget_widget_data.dart';

void main() {
  const euro = CurrencyInDB(
    code: 'EUR',
    name: 'Euro',
    symbol: '€',
    decimalPlaces: 2,
    isDefault: false,
    type: 0,
  );

  BudgetWidgetData build({
    required bool isPrivate,
    double spent = 250,
    TargetProgressStatus? status,
  }) => BudgetWidgetData.from(
    id: 'b1',
    name: 'Food',
    spent: spent,
    limitAmount: 500,
    periodStart: DateTime(2026, 12, 1),
    periodEnd: DateTime(2026, 12, 31),
    currency: euro,
    isPrivateMode: isPrivate,
    days: '12 days left',
    status: status,
  );

  test('computes the progress of the budget', () {
    expect(build(isPrivate: false).progress, 50);
    expect(build(isPrivate: false, spent: 600).progress, 120);
  });

  test('hides amounts and progress in private mode', () {
    final data = build(isPrivate: true);

    expect(data.spent, BudgetWidgetData.privateText);
    expect(data.limit, BudgetWidgetData.privateText);
    expect(data.progress, isNull);
    expect(data.toPrefs()['budget_b1_progress'], -1);
  });

  test(
    'uses the color of the status of the budget, except in private mode',
    () {
      const status = TargetProgressStatus.warning;
      final expected = status.color(true).toARGB32().toSigned(32);

      expect(build(isPrivate: false, status: status).statusColor, expected);
      expect(build(isPrivate: false).statusColor, isNull);
      expect(build(isPrivate: true, status: status).statusColor, isNull);
    },
  );

  test('publishes the days label and the status color', () {
    final prefs = build(
      isPrivate: false,
      status: TargetProgressStatus.onTrack,
    ).toPrefs();

    expect(prefs['budget_b1_days'], '12 days left');
    expect(prefs['budget_b1_status_color'], isNotNull);
  });
}
