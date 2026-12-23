import 'package:flutter_test/flutter_test.dart';
import 'package:monekin/core/database/app_db.dart';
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

  BudgetWidgetData build({required bool isPrivate, double spent = 250}) =>
      BudgetWidgetData.from(
        id: 'b1',
        name: 'Food',
        spent: spent,
        limitAmount: 500,
        periodStart: DateTime(2026, 12, 1),
        periodEnd: DateTime(2026, 12, 31),
        currency: euro,
        isPrivateMode: isPrivate,
        days: '12 days left',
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

  test('publishes the days label', () {
    expect(build(isPrivate: false).toPrefs()['budget_b1_days'], '12 days left');
  });
}
