import 'package:collection/collection.dart';
import 'package:intl/intl.dart';
import 'package:monekin/core/database/services/account/account_service.dart';
import 'package:monekin/core/database/services/category/category_service.dart';
import 'package:monekin/core/database/services/exchange-rate/exchange_rate_service.dart';
import 'package:monekin/core/database/services/tags/tags_service.dart';
import 'package:monekin/core/database/services/transaction/transaction_service.dart';
import 'package:monekin/core/database/services/user-setting/user_setting_service.dart';
import 'package:monekin/core/extensions/date.extensions.dart';
import 'package:monekin/core/models/date-utils/date_period_state.dart';
import 'package:monekin/core/models/date-utils/period_type.dart';
import 'package:monekin/core/models/date-utils/periodicity.dart';
import 'package:monekin/core/models/transaction/transaction.dart';
import 'package:monekin/core/models/transaction/transaction_type.enum.dart';
import 'package:monekin/core/presentation/widgets/transaction_filter/transaction_filter_set.dart';
import 'package:monekin/core/services/pdf_report/report_data.dart';
import 'package:monekin/i18n/generated/translations.g.dart';
import 'package:drift/drift.dart';

/// Reads from the database everything a PDF report shows
class ReportDataService {
  ReportDataService._();
  static final ReportDataService instance = ReportDataService._();

  /// The date filters of [filters] are ignored in favor of [period]
  Future<ReportData> getReportData({
    required DatePeriodState period,
    required TransactionFilterSet filters,
  }) async {
    final now = DateTime.now();
    final (start, end) = period.getDates();
    final currency = appStateSettings[SettingKey.preferredCurrency] ?? 'USD';

    // Balances and movements stop at the same date. Both bounds are exclusive.
    final until = end ?? now.justDay(dayOffset: 1);
    final inProgress = end == null || end.isAfter(now);

    final transactions = await _getTransactions(filters, start, until);
    final rates = await _getRates(transactions, currency, _rateDate(end, now));

    final allAccounts = await AccountService.instance.getAccounts().first;
    final accountIds = filters.accountsIDs?.toSet();

    final accounts = allAccounts
        .where((a) => accountIds?.contains(a.id) ?? true)
        // Only the accounts that existed at some point of the period
        .where(
          (a) =>
              a.date.isBefore(until) &&
              (start == null ||
                  a.closingDate == null ||
                  !a.closingDate!.isBefore(start)),
        )
        .toList();

    final hasRefinements = _hasRefinements(filters);

    ReportCashFlow? cashFlow;
    final accountCashFlows = <ReportAccountCashFlow>[];

    if (!hasRefinements) {
      final reportAccounts = <ReportAccount>[];

      for (final account in accounts) {
        Future<double> balanceAt(DateTime date) => AccountService.instance
            .getAccountsMoney(accountIds: [account.id], date: date)
            .first;

        reportAccounts.add(
          ReportAccount(
            id: account.id,
            name: account.name,
            startingBalance: start == null ? 0 : await balanceAt(start),
            endingBalance: await balanceAt(until),
          ),
        );
      }

      cashFlow = reportCashFlow(
        transactions: transactions,
        rateOf: rates.of,
        accounts: reportAccounts,
      );

      accountCashFlows.addAll([
        for (final account in reportAccounts)
          ReportAccountCashFlow(
            account,
            reportCashFlow(
              transactions: transactions,
              rateOf: rates.of,
              accounts: [account],
            ),
          ),
      ]);
    }

    // The first and last days with data, for the chart
    final dates = transactions.map((tr) => tr.date);
    final first = start ?? minBy(dates, (d) => d) ?? now;
    var last = end?.subtract(const Duration(seconds: 1)) ?? now;
    if (last.isAfter(now)) {
      last = maxBy([now, ...dates], (d) => d)!;
    }
    if (last.isBefore(first)) last = first;

    return ReportData(
      periodLabel: _periodLabel(period),
      generatedAt: now,
      currencyCode: currency,
      accountNames: accountIds == null
          ? const []
          : allAccounts
                .where((a) => accountIds.contains(a.id))
                .map((a) => a.name)
                .toList(),
      filterLabels: await _filterLabels(filters),
      periodInProgress: inProgress && start != null,
      rateDate: rates.converts ? _rateDate(end, now) : null,
      transactions: transactions,
      rateOf: rates.of,
      cashFlow: cashFlow,
      accountCashFlows: accountCashFlows,
      buckets: reportBuckets(
        transactions: transactions,
        rateOf: rates.of,
        first: first,
        last: last,
      ),
      bucketSize: reportBucketSize(first, last),
      previous: await _getPrevious(period, filters, currency, now),
    );
  }

  /// Exchange rates of a period are the ones of its last day, so a report of a
  /// past period doesn't change over time
  DateTime _rateDate(DateTime? end, DateTime now) =>
      end == null || end.isAfter(now)
      ? now
      : end.subtract(const Duration(seconds: 1));

  Future<List<ReportTransaction>> _getTransactions(
    TransactionFilterSet filters,
    DateTime? start,
    DateTime until,
  ) async {
    final transactions = await TransactionService.instance
        .getTransactions(
          filters: filters.copyWith(minDate: start, maxDate: until),
          // Leaves out pending, voided and recurrent rules, like the stats do
          onlyPosted: true,
          orderBy: (t, a, ac, ra, rac, c, pc) =>
              OrderBy([OrderingTerm(expression: t.date)]),
        )
        .first;

    return transactions.map(_toReportTransaction).toList();
  }

  ReportTransaction _toReportTransaction(MoneyTransaction tr) {
    final category = tr.category;
    final parent = category?.parentCategory;
    final title = tr.title?.trim() ?? '';

    final concept = title.isNotEmpty
        ? title
        : tr.isIncomeOrExpense && category != null
        ? category.name
        : tr.isInvestment
        ? t.transaction.types.investment(n: 1)
        : t.transfer.transfer_to(account: tr.receivingAccount?.name ?? '');

    return ReportTransaction(
      date: tr.date,
      type: tr.type,
      concept: concept,
      accountId: tr.account.id,
      accountName: tr.account.name,
      currencyCode: tr.account.currencyId,
      value: tr.value,
      category: !tr.isIncomeOrExpense || category == null
          ? null
          : ReportCategory(
              id: category.id,
              name: category.name,
              color: category.color,
              parent: parent == null
                  ? null
                  : ReportCategory(
                      id: parent.id,
                      name: parent.name,
                      color: parent.color,
                    ),
            ),
      receivingAccountId: tr.receivingAccount?.id,
      receivingAccountName: tr.receivingAccount?.name,
      receivingCurrencyCode: tr.receivingAccount?.currencyId,
      valueInDestiny: tr.valueInDestiny,
    );
  }

  Future<({ReportRates of, bool converts})> _getRates(
    List<ReportTransaction> transactions,
    String preferredCurrency,
    DateTime date,
  ) async {
    final codes = {
      for (final tr in transactions) ...[
        tr.currencyCode,
        ?tr.receivingCurrencyCode,
      ],
    }..remove(preferredCurrency);

    final rates = <String, double>{};

    for (final code in codes) {
      rates[code] = await ExchangeRateService.instance
          .calculateExchangeRateToPreferredCurrency(
            fromCurrency: code,
            date: date,
          )
          .first;
    }

    return (of: (String code) => rates[code] ?? 1, converts: codes.isNotEmpty);
  }

  Future<ReportPreviousPeriod?> _getPrevious(
    DatePeriodState period,
    TransactionFilterSet filters,
    String currency,
    DateTime now,
  ) async {
    final (start, end) = period.getDates();

    // Open ranges have nothing to compare with
    if (start == null || end == null) return null;

    final DateTime? prevStart;
    final DateTime? prevEnd;

    if (period.datePeriod.periodType == PeriodType.dateRange) {
      // The same number of days, right before. `getPrevDates` moves custom
      // ranges forward instead.
      prevStart = DateTime(
        start.year,
        start.month,
        start.day - end.dayDifference(start),
      );
      prevEnd = start;
    } else {
      (prevStart, prevEnd) = period.getPrevDates();
    }

    if (prevStart == null || prevEnd == null) return null;

    final transactions = await _getTransactions(filters, prevStart, prevEnd);
    if (transactions.isEmpty) return null;

    final rates = await _getRates(
      transactions,
      currency,
      _rateDate(prevEnd, now),
    );
    final totals = reportTotals(transactions, rates.of);

    return ReportPreviousPeriod(
      income: totals.income,
      expense: totals.expense,
      expenseByCategory: {
        for (final item in reportCategoryTotals(
          transactions,
          rates.of,
          TransactionType.expense,
        ))
          item.category.id: item.amount,
      },
    );
  }

  /// Always spells out the year, as the document is read out of context
  String _periodLabel(DatePeriodState period) {
    final (start, end) = period.getDates();

    if (start == null && end == null) {
      return t.general.time.ranges.types.all;
    }

    if (period.datePeriod.periodType == PeriodType.cycle) {
      if (period.datePeriod.periodicity == Periodicity.month) {
        return DateFormat.yMMMM().format(start!);
      }
      if (period.datePeriod.periodicity == Periodicity.year) {
        return DateFormat.y().format(start!);
      }
    }

    String format(DateTime? date) =>
        date == null ? '…' : DateFormat.yMMMd().format(date);

    // The end of a period is exclusive
    return '${format(start)} – '
        '${format(end?.subtract(const Duration(seconds: 1)))}';
  }

  /// Whether something other than the accounts narrows the transactions
  bool _hasRefinements(TransactionFilterSet filters) => filters
      .copyWith(accountsIDs: null, minDate: null, maxDate: null)
      .hasFilter;

  Future<List<String>> _filterLabels(TransactionFilterSet filters) async {
    final labels = <String>[];

    if (filters.categoriesIds != null) {
      final categories = await CategoryService.instance.getCategories().first;
      final names = categories
          .where((c) => filters.categoriesIds!.contains(c.id))
          .map((c) => c.name)
          .join(', ');
      labels.add('${t.general.categories}: $names');
    }

    if (filters.tagsIDs != null) {
      final tags = await TagService.instance.getTags().first;
      final names = tags
          .where((tag) => filters.tagsIDs!.contains(tag.id))
          .map((tag) => tag.name)
          .join(', ');
      labels.add('${t.tags.display(n: 10)}: $names');
    }

    if (filters.transactionTypes != null) {
      labels.add(
        filters.transactionTypes!
            .map(
              (type) => switch (type) {
                TransactionType.income => t.transaction.types.income(n: 10),
                TransactionType.expense => t.transaction.types.expense(n: 10),
                TransactionType.transfer => t.transaction.types.transfer(n: 10),
                TransactionType.investment => t.transaction.types.investment(
                  n: 10,
                ),
              },
            )
            .join(', '),
      );
    }

    if (filters.status != null) {
      labels.add(
        filters.status!
            .map(
              (status) => switch (status?.name) {
                'reconciled' => t.transaction.status.reconciled,
                'unreconciled' => t.transaction.status.unreconciled,
                'pending' => t.transaction.status.pending,
                'voided' => t.transaction.status.voided,
                _ => t.transaction.status.none,
              },
            )
            .join(', '),
      );
    }

    if (filters.minValue != null || filters.maxValue != null) {
      labels.add(
        '${t.pdf_report.filter_amount}: '
        '${filters.minValue ?? '…'} – ${filters.maxValue ?? '…'}',
      );
    }

    if (filters.searchValue?.trim().isNotEmpty ?? false) {
      labels.add(t.pdf_report.filter_search(x: filters.searchValue!));
    }

    if (filters.isRecurrent != null) labels.add(t.pdf_report.filter_recurrent);
    if (filters.debtId != null) labels.add(t.pdf_report.filter_debt);
    if (filters.assetIds != null) labels.add(t.pdf_report.filter_assets);

    return labels;
  }
}
