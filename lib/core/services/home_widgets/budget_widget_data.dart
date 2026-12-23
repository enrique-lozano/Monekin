import 'package:intl/intl.dart';
import 'package:monekin/core/database/app_db.dart';
import 'package:monekin/core/models/budget/target_progress_status.enum.dart';
import 'package:monekin/core/presentation/widgets/number_ui_formatters/ui_number_formatter.dart';

/// What the "This month" Android widget shows for a budget. The values are
/// already formatted, since the native widget can't format currencies
class BudgetWidgetData {
  const BudgetWidgetData({
    required this.id,
    required this.name,
    required this.spent,
    required this.limit,
    required this.period,
    required this.progress,
    this.days = '',
    this.statusColor,
  });

  final String id;
  final String name;
  final String spent;
  final String limit;
  final String period;

  /// Percentage (0-100+) of the budget already spent, or `null` when it must
  /// not be shown (private mode)
  final int? progress;

  /// Time left (or since the end, or to the start) of the period, already localized
  final String days;

  /// Signed ARGB color of the progress status of the budget (the same one of
  /// the budget screens), or `null` if it has none
  final int? statusColor;

  static const privateText = '••••';

  factory BudgetWidgetData.from({
    required String id,
    required String name,
    required double spent,
    required double limitAmount,
    required DateTime periodStart,
    required DateTime periodEnd,
    required CurrencyInDB currency,
    required bool isPrivateMode,
    String days = '',
    TargetProgressStatus? status,
  }) {
    String format(double amount) => UINumberFormatter.currency(
      amountToConvert: amount,
      currency: currency,
      compactView: true,
    ).getFormattedAmount();

    final dateFormat = DateFormat.MMMd();

    return BudgetWidgetData(
      id: id,
      name: name,
      spent: isPrivateMode ? privateText : format(spent),
      limit: isPrivateMode ? privateText : format(limitAmount),
      period:
          '${dateFormat.format(periodStart)} - ${dateFormat.format(periodEnd)}',
      progress: isPrivateMode || limitAmount <= 0
          ? null
          : (spent / limitAmount * 100).round(),
      days: days,
      statusColor: isPrivateMode
          ? null
          : status?.color(true).toARGB32().toSigned(32),
    );
  }

  /// Entries to store in the widget shared preferences. The native side reads
  /// them with the same keys
  Map<String, Object?> toPrefs() => {
    'budget_${id}_name': name,
    'budget_${id}_spent': spent,
    'budget_${id}_limit': limit,
    'budget_${id}_period': period,
    'budget_${id}_progress': progress ?? -1,
    'budget_${id}_days': days,
    'budget_${id}_status_color': statusColor,
  };
}
