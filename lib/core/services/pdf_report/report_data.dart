import 'package:collection/collection.dart';
import 'package:monekin/core/models/transaction/transaction_type.enum.dart';

/// A category as the report shows it. Subcategories point to their [parent].
class ReportCategory {
  const ReportCategory({
    required this.id,
    required this.name,
    required this.color,
    this.parent,
  });

  final String id;
  final String name;

  /// Hex color, without the leading `#`
  final String color;
  final ReportCategory? parent;

  ReportCategory get root => parent ?? this;
}

/// A transaction, reduced to what the report needs
class ReportTransaction {
  const ReportTransaction({
    required this.date,
    required this.type,
    required this.concept,
    required this.accountId,
    required this.accountName,
    required this.currencyCode,
    required this.value,
    this.category,
    this.receivingAccountId,
    this.receivingAccountName,
    this.receivingCurrencyCode,
    this.valueInDestiny,
  });

  final DateTime date;
  final TransactionType type;
  final String concept;
  final String accountId;
  final String accountName;
  final String currencyCode;

  /// Signed, in the currency of the account. Positive for transfers.
  final double value;
  final ReportCategory? category;

  final String? receivingAccountId;
  final String? receivingAccountName;
  final String? receivingCurrencyCode;
  final double? valueInDestiny;
}

class ReportAccount {
  const ReportAccount({
    required this.id,
    required this.name,
    this.startingBalance = 0,
    this.endingBalance = 0,
  });

  final String id;
  final String name;

  /// In the preferred currency
  final double startingBalance;
  final double endingBalance;
}

/// Money moved during a period, in the preferred currency
class ReportCashFlow {
  const ReportCashFlow({
    this.startingBalance = 0,
    this.income = 0,
    this.expense = 0,
    this.transfers = 0,
    this.endingBalance = 0,
  });

  final double startingBalance;
  final double income;

  /// Positive when money was spent
  final double expense;

  /// Money received from transfers minus money sent
  final double transfers;
  final double endingBalance;

  double get result => income - expense;

  /// What the movements don't explain: investments, market value, exchange
  /// rates and the opening balance of new accounts
  double get otherChanges =>
      endingBalance - startingBalance - income + expense - transfers;
}

class ReportAccountCashFlow {
  const ReportAccountCashFlow(this.account, this.cashFlow);

  final ReportAccount account;
  final ReportCashFlow cashFlow;
}

/// One row of a category table, with its subcategories in [children]
class ReportCategoryTotal {
  const ReportCategoryTotal({
    required this.category,
    required this.amount,
    required this.count,
    this.children = const [],
  });

  final ReportCategory category;
  final double amount;
  final int count;
  final List<ReportCategoryTotal> children;
}

enum ReportBucketSize { day, week, month, year }

class ReportBucket {
  ReportBucket(this.start);

  final DateTime start;
  double income = 0;
  double expense = 0;
}

/// Returns the value of 1 unit of a currency in the preferred currency
typedef ReportRates = double Function(String currencyCode);

/// Sum of income and expenses, as positive numbers when money was earned/spent
({double income, double expense}) reportTotals(
  Iterable<ReportTransaction> transactions,
  ReportRates rateOf,
) {
  var income = 0.0;
  var expense = 0.0;

  for (final tr in transactions) {
    final value = tr.value * rateOf(tr.currencyCode);

    if (tr.type == TransactionType.income) income += value;
    if (tr.type == TransactionType.expense) expense -= value;
  }

  return (income: income, expense: expense);
}

/// Money entering minus money leaving [accountIds] through transfers
double reportNetTransfers(
  Iterable<ReportTransaction> transactions,
  ReportRates rateOf,
  Set<String> accountIds,
) {
  var total = 0.0;

  for (final tr in transactions) {
    if (tr.type != TransactionType.transfer) continue;

    final leaves = accountIds.contains(tr.accountId);
    final enters = accountIds.contains(tr.receivingAccountId);

    // Transfers inside the scope don't move money in or out of it
    if (leaves == enters) continue;

    if (leaves) {
      total -= tr.value * rateOf(tr.currencyCode);
    } else {
      total +=
          (tr.valueInDestiny ?? tr.value) *
          rateOf(tr.receivingCurrencyCode ?? tr.currencyCode);
    }
  }

  return total;
}

ReportCashFlow reportCashFlow({
  required Iterable<ReportTransaction> transactions,
  required ReportRates rateOf,
  required Iterable<ReportAccount> accounts,
}) {
  final ids = accounts.map((a) => a.id).toSet();
  final totals = reportTotals(
    transactions.where((tr) => ids.contains(tr.accountId)),
    rateOf,
  );

  return ReportCashFlow(
    startingBalance: accounts.map((a) => a.startingBalance).sum,
    endingBalance: accounts.map((a) => a.endingBalance).sum,
    income: totals.income,
    expense: totals.expense,
    transfers: reportNetTransfers(transactions, rateOf, ids),
  );
}

/// Totals of the income or expense transactions by main category, biggest
/// first. Amounts are positive for money earned (income) or spent (expense).
List<ReportCategoryTotal> reportCategoryTotals(
  Iterable<ReportTransaction> transactions,
  ReportRates rateOf,
  TransactionType type,
) {
  final sign = type == TransactionType.expense ? -1 : 1;

  double amountOf(Iterable<ReportTransaction> list) =>
      list.map((tr) => tr.value * rateOf(tr.currencyCode) * sign).sum;

  return transactions
      .where((tr) => tr.type == type && tr.category != null)
      .groupListsBy((tr) => tr.category!.root.id)
      .values
      .map((group) {
        final children = group
            .where((tr) => tr.category!.parent != null)
            .groupListsBy((tr) => tr.category!.id)
            .values
            .map(
              (sub) => ReportCategoryTotal(
                category: sub.first.category!,
                amount: amountOf(sub),
                count: sub.length,
              ),
            )
            .sortedBy<num>((e) => -e.amount);

        return ReportCategoryTotal(
          category: group.first.category!.root,
          amount: amountOf(group),
          count: group.length,
          children: children,
        );
      })
      .sortedBy<num>((e) => -e.amount);
}

ReportBucketSize reportBucketSize(DateTime first, DateTime last) {
  final days = last.difference(first).inDays;

  if (days <= 10) return ReportBucketSize.day;
  if (days <= 93) return ReportBucketSize.week;
  if (days <= 366 * 3) return ReportBucketSize.month;

  return ReportBucketSize.year;
}

/// Income and expenses over time, between [first] and [last] (both included).
/// Weeks start on Monday, and the first bucket starts at [first].
List<ReportBucket> reportBuckets({
  required Iterable<ReportTransaction> transactions,
  required ReportRates rateOf,
  required DateTime first,
  required DateTime last,
}) {
  final size = reportBucketSize(first, last);

  DateTime next(DateTime date) => switch (size) {
    ReportBucketSize.day => DateTime(date.year, date.month, date.day + 1),
    ReportBucketSize.week => DateTime(
      date.year,
      date.month,
      date.day + 8 - date.weekday,
    ),
    ReportBucketSize.month => DateTime(date.year, date.month + 1),
    ReportBucketSize.year => DateTime(date.year + 1),
  };

  final buckets = <ReportBucket>[];

  for (
    var date = DateTime(first.year, first.month, first.day);
    !date.isAfter(last);
    date = next(date)
  ) {
    buckets.add(ReportBucket(date));
  }

  for (final tr in transactions) {
    final bucket = buckets.lastWhereOrNull((b) => !b.start.isAfter(tr.date));
    if (bucket == null) continue;

    final value = tr.value * rateOf(tr.currencyCode);

    if (tr.type == TransactionType.income) bucket.income += value;
    if (tr.type == TransactionType.expense) bucket.expense -= value;
  }

  return buckets;
}

class ReportPreviousPeriod {
  const ReportPreviousPeriod({
    required this.income,
    required this.expense,
    this.expenseByCategory = const {},
  });

  final double income;
  final double expense;

  /// Spent in each main category, by id
  final Map<String, double> expenseByCategory;

  double get result => income - expense;
}

/// Everything the PDF shows
class ReportData {
  const ReportData({
    required this.periodLabel,
    required this.generatedAt,
    required this.currencyCode,
    required this.accountNames,
    required this.filterLabels,
    required this.periodInProgress,
    required this.rateDate,
    required this.transactions,
    required this.rateOf,
    required this.buckets,
    required this.bucketSize,
    this.cashFlow,
    this.accountCashFlows = const [],
    this.previous,
  });

  final String periodLabel;
  final DateTime generatedAt;

  /// Preferred currency, in which all totals are expressed
  final String currencyCode;

  /// Empty when the report covers all accounts
  final List<String> accountNames;

  /// Filters other than accounts that narrow the report
  final List<String> filterLabels;

  final bool periodInProgress;

  /// Date of the exchange rates used, null if everything is in one currency
  final DateTime? rateDate;

  final List<ReportTransaction> transactions;
  final ReportRates rateOf;

  final List<ReportBucket> buckets;
  final ReportBucketSize bucketSize;

  /// Null when filters other than accounts are applied, as balances would not
  /// match the movements
  final ReportCashFlow? cashFlow;
  final List<ReportAccountCashFlow> accountCashFlows;

  /// Totals of the previous period, null when there is none to compare with
  final ReportPreviousPeriod? previous;

  ({double income, double expense}) get totals =>
      reportTotals(transactions, rateOf);
}
