import 'package:monekin/core/database/app_db.dart';
import 'package:monekin/core/extensions/color.extensions.dart';
import 'package:monekin/core/presentation/widgets/number_ui_formatters/ui_number_formatter.dart';
import 'package:monekin/core/services/home_widgets/budget_widget_data.dart';

/// What the "Account balance" Android widget shows for an account. The values
/// are already formatted, since the native widget can't format currencies
class AccountWidgetData {
  const AccountWidgetData({
    required this.id,
    required this.name,
    required this.balance,
    required this.currencyCode,
    required this.color,
  });

  final String id;
  final String name;
  final String balance;
  final String currencyCode;

  /// Signed ARGB color of the account, or `null` if it has none
  final int? color;

  factory AccountWidgetData.from({
    required String id,
    required String name,
    required double balance,
    required CurrencyInDB currency,
    required String? colorHex,
    required bool isPrivateMode,
  }) {
    return AccountWidgetData(
      id: id,
      name: name,
      balance: isPrivateMode
          ? BudgetWidgetData.privateText
          : UINumberFormatter.currency(
              amountToConvert: balance,
              currency: currency,
            ).getFormattedAmount(),
      currencyCode: currency.code,
      color: colorHex == null
          ? null
          : ColorHex.get(colorHex).toARGB32().toSigned(32),
    );
  }

  /// Entries to store in the widget shared preferences. The native side reads
  /// them with the same keys
  Map<String, Object?> toPrefs() => {
    'account_${id}_name': name,
    'account_${id}_balance': balance,
    'account_${id}_currency': currencyCode,
    'account_${id}_color': color,
  };
}
