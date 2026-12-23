import 'package:flutter_test/flutter_test.dart';
import 'package:monekin/core/database/app_db.dart';
import 'package:monekin/core/services/home_widgets/account_widget_data.dart';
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

  AccountWidgetData build({required bool isPrivate, String? color}) =>
      AccountWidgetData.from(
        id: 'a1',
        name: 'Savings',
        balance: 1250,
        currency: euro,
        colorHex: color,
        isPrivateMode: isPrivate,
      );

  test('formats the balance and keeps the currency of the account', () {
    final data = build(isPrivate: false);

    expect(data.balance, contains('1,250'));
    expect(data.currencyCode, 'EUR');
    expect(data.toPrefs()['account_a1_name'], 'Savings');
  });

  test('hides the balance in private mode', () {
    expect(build(isPrivate: true).balance, BudgetWidgetData.privateText);
  });

  test('publishes the color as a signed ARGB int, or nothing without it', () {
    expect(build(isPrivate: false).toPrefs()['account_a1_color'], isNull);
    expect(
      build(isPrivate: false, color: 'FFFFFF').toPrefs()['account_a1_color'],
      -1,
    );
  });
}
