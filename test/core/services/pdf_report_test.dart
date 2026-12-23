import 'package:flutter_test/flutter_test.dart';
import 'package:monekin/core/models/transaction/transaction_type.enum.dart';
import 'package:monekin/core/services/pdf_report/report_data.dart';
import 'package:monekin/core/services/pdf_report/report_document.dart';
import 'package:monekin/core/services/pdf_report/report_fonts.dart';

const _food = ReportCategory(id: 'food', name: 'Food', color: 'E57373');
const _restaurants = ReportCategory(
  id: 'restaurants',
  name: 'Restaurants',
  color: 'E57373',
  parent: _food,
);
const _salary = ReportCategory(id: 'salary', name: 'Salary', color: '66BB6A');
const _leisure = ReportCategory(id: 'leisure', name: 'Ocio', color: '64B5F6');

double _rateOf(String code) => code == 'USD' ? 0.9 : 1;

ReportTransaction _tr(
  int day,
  double value, {
  ReportCategory? category,
  TransactionType? type,
  String account = 'bank',
  String currency = 'EUR',
  String? to,
  String concept = 'Concept',
}) => ReportTransaction(
  date: DateTime(2026, 11, day),
  type: type ?? (value < 0 ? TransactionType.expense : TransactionType.income),
  concept: concept,
  accountId: account,
  accountName: account,
  currencyCode: currency,
  value: value,
  category: category,
  receivingAccountId: to,
  receivingAccountName: to,
);

final _transactions = [
  _tr(1, 2000, category: _salary, concept: 'Nómina 💶'),
  _tr(3, -50, category: _food, concept: 'Supermercado'),
  _tr(9, -30, category: _restaurants, concept: 'Cena, Łódź / Ґанок'),
  _tr(12, -100, category: _leisure, account: 'card', currency: 'USD'),
  _tr(20, 200, type: TransactionType.transfer, to: 'savings'),
  _tr(21, 40, type: TransactionType.transfer, to: 'card'),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PDF report figures', () {
    test('totals convert currencies and leave transfers out', () {
      final totals = reportTotals(_transactions, _rateOf);

      expect(totals.income, 2000);
      expect(totals.expense, 50 + 30 + 90);
    });

    test('only transfers crossing the accounts move money', () {
      expect(reportNetTransfers(_transactions, _rateOf, {'bank'}), -240);
      expect(reportNetTransfers(_transactions, _rateOf, {'savings'}), 200);
      expect(
        reportNetTransfers(_transactions, _rateOf, {'bank', 'card'}),
        -200,
      );
    });

    test('cash flow reconciles with the balances', () {
      final flow = reportCashFlow(
        transactions: _transactions,
        rateOf: _rateOf,
        accounts: const [
          ReportAccount(
            id: 'bank',
            name: 'bank',
            startingBalance: 1000,
            endingBalance: 2690,
          ),
        ],
      );

      expect(flow.result, 2000 - 80);
      expect(flow.transfers, -240);
      expect(
        flow.startingBalance + flow.result + flow.transfers + flow.otherChanges,
        flow.endingBalance,
      );
      expect(flow.otherChanges, closeTo(10, 1e-9));
    });

    test('subcategories add up into their category', () {
      final totals = reportCategoryTotals(
        _transactions,
        _rateOf,
        TransactionType.expense,
      );

      expect(totals.map((e) => e.category.id), ['leisure', 'food']);
      expect(totals.last.amount, 80);
      expect(totals.last.count, 2);
      expect(totals.last.children.single.category.id, 'restaurants');
    });

    test('a month is charted by weeks starting on Monday', () {
      final buckets = reportBuckets(
        transactions: _transactions,
        rateOf: _rateOf,
        first: DateTime(2026, 11),
        last: DateTime(2026, 11, 30, 23, 59),
      );

      expect(buckets.map((b) => b.start.day), [1, 2, 9, 16, 23, 30]);
      expect(buckets.first.income, 2000);
      expect(buckets[2].expense, 30 + 90);
    });
  });

  test('builds a document, dropping characters no font can draw', () async {
    final fonts = await ReportFonts.load(text: 'Nómina Łódź Ґанок');

    expect(fonts.clean('Nómina 💶'), 'Nómina');
    expect(fonts.clean('Łódź Ґанок ₹ ₺'), 'Łódź Ґанок ₹ ₺');

    // Long enough to need several pages
    final transactions = [for (var i = 0; i < 8; i++) ..._transactions];
    final accounts = [
      const ReportAccount(
        id: 'bank',
        name: 'bank',
        startingBalance: 1000,
        endingBalance: 16000,
      ),
      const ReportAccount(id: 'card', name: 'card', endingBalance: -400),
    ];

    final bytes = await buildReportPdf(
      data: ReportData(
        periodLabel: 'November 2026',
        generatedAt: DateTime(2026, 12, 23),
        currencyCode: 'EUR',
        accountNames: const [],
        filterLabels: const [],
        periodInProgress: false,
        rateDate: DateTime(2026, 11, 30),
        transactions: transactions,
        rateOf: _rateOf,
        buckets: reportBuckets(
          transactions: transactions,
          rateOf: _rateOf,
          first: DateTime(2026, 11),
          last: DateTime(2026, 11, 30),
        ),
        bucketSize: ReportBucketSize.week,
        cashFlow: reportCashFlow(
          transactions: transactions,
          rateOf: _rateOf,
          accounts: accounts,
        ),
        accountCashFlows: [
          for (final account in accounts)
            ReportAccountCashFlow(
              account,
              reportCashFlow(
                transactions: transactions,
                rateOf: _rateOf,
                accounts: [account],
              ),
            ),
        ],
        previous: const ReportPreviousPeriod(
          income: 15000,
          expense: 1100,
          expenseByCategory: {'food': 500, 'leisure': 600},
        ),
      ),
      sections: {...ReportSection.values},
      fonts: fonts,
      formatAmount: (amount, code) => '${amount.toStringAsFixed(2)} $code',
    );

    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });
}
