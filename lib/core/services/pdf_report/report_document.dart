import 'dart:math';
import 'dart:typed_data';

import 'package:collection/collection.dart';
import 'package:intl/intl.dart';
import 'package:monekin/core/models/transaction/transaction_type.enum.dart';
import 'package:monekin/core/services/pdf_report/report_data.dart';
import 'package:monekin/core/services/pdf_report/report_fonts.dart';
import 'package:monekin/i18n/generated/translations.g.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

enum ReportSection { summary, cashFlow, categories, ledger }

/// Formats an amount of money with its currency
typedef ReportAmountFormatter = String Function(
  double amount,
  String currencyCode,
);

const _brand = PdfColor.fromInt(0xFF0F3375);
const _muted = PdfColor.fromInt(0xFF6B7280);
const _line = PdfColor.fromInt(0xFFE5E7EB);
const _shade = PdfColor.fromInt(0xFFF3F4F8);
const _positive = PdfColor.fromInt(0xFF1B7F4B);
const _negative = PdfColor.fromInt(0xFFB3261E);

/// How many categories the donut shows before grouping the rest
const _maxSlices = 6;

Future<Uint8List> buildReportPdf({
  required ReportData data,
  required Set<ReportSection> sections,
  required ReportFonts fonts,
  required ReportAmountFormatter formatAmount,
  PdfPageFormat pageFormat = PdfPageFormat.a4,
}) {
  final document = pw.Document(
    title: '${t.pdf_report.document_title} - ${data.periodLabel}',
    creator: 'Monekin',
  );

  final builder = _ReportBuilder(data, fonts, formatAmount);

  document.addPage(
    pw.MultiPage(
      pageTheme: pw.PageTheme(
        pageFormat: pageFormat,
        margin: const pw.EdgeInsets.fromLTRB(36, 36, 36, 30),
        theme: pw.ThemeData.withFont(
          base: fonts.regular,
          bold: fonts.bold,
          fontFallback: fonts.fallback,
        ).copyWith(defaultTextStyle: const pw.TextStyle(fontSize: 9)),
      ),
      // The ledger of a whole year easily goes past the default of 20
      maxPages: 2000,
      footer: builder.footer,
      build: (context) => [
        ...builder.header(),
        if (data.transactions.isEmpty)
          builder.paragraph(t.pdf_report.no_transactions),
        if (sections.contains(ReportSection.summary)) ...builder.summary(),
        if (sections.contains(ReportSection.cashFlow)) ...builder.cashFlow(),
        if (sections.contains(ReportSection.categories))
          ...builder.categories(),
        if (sections.contains(ReportSection.ledger)) ...builder.ledger(),
      ],
    ),
  );

  return document.save();
}

class _ReportBuilder {
  _ReportBuilder(this.data, this.fonts, this.formatAmount);

  final ReportData data;
  final ReportFonts fonts;
  final ReportAmountFormatter formatAmount;

  String money(double amount, [String? currencyCode]) => fonts.clean(
    formatAmount(
      // Avoid showing "-0.00"
      amount.abs() < 0.000001 ? 0 : amount,
      currencyCode ?? data.currencyCode,
    ),
  );

  String date(DateTime value) => fonts.clean(DateFormat.yMMMd().format(value));

  String percent(double fraction) => fonts.clean(
    NumberFormat.decimalPercentPattern(
      decimalDigits: fraction.abs() < 0.1 ? 1 : 0,
    ).format(fraction),
  );

  pw.Widget text(
    String value, {
    double size = 9,
    bool bold = false,
    PdfColor? color,
    pw.TextAlign? align,
  }) => pw.Text(
    fonts.clean(value),
    textAlign: align,
    style: pw.TextStyle(
      fontSize: size,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      color: color,
    ),
  );

  pw.Widget paragraph(String value, {PdfColor color = _muted}) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 6),
    child: text(value, color: color),
  );

  List<pw.Widget> heading(String title, {double freeSpace = 140}) => [
    // Keeps the heading together with the start of its content
    pw.NewPage(freeSpace: freeSpace),
    pw.Container(
      margin: const pw.EdgeInsets.only(top: 14, bottom: 8),
      padding: const pw.EdgeInsets.only(bottom: 4),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _brand, width: 1.2)),
      ),
      width: double.infinity,
      child: text(title, size: 13, bold: true, color: _brand),
    ),
  ];

  pw.Widget subheading(String title) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 6, bottom: 5),
    child: text(title, size: 10, bold: true),
  );

  /// A table whose first row is a header, repeated on every page
  pw.Widget table({
    required List<String> headers,
    required List<_Row> rows,
    required Map<int, pw.TableColumnWidth> widths,
    Set<int> numeric = const {},
  }) {
    pw.Widget cell(String value, int column, _Row? row) => pw.Padding(
      padding: pw.EdgeInsets.fromLTRB(
        column == 0 && (row?.indented ?? false) ? 14 : 4,
        3,
        4,
        3,
      ),
      child: text(
        value,
        size: 8.5,
        bold: row == null || row.bold,
        color: row == null || (row.indented) ? _muted : null,
        align: numeric.contains(column) ? pw.TextAlign.right : null,
      ),
    );

    return pw.Table(
      columnWidths: widths,
      children: [
        pw.TableRow(
          repeat: true,
          decoration: const pw.BoxDecoration(color: _shade),
          children: [
            for (final (i, header) in headers.indexed) cell(header, i, null),
          ],
        ),
        for (final row in rows)
          pw.TableRow(
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: _line, width: 0.5),
              ),
            ),
            children: [
              for (final (i, value) in row.cells.indexed) cell(value, i, row),
            ],
          ),
      ],
    );
  }

  List<pw.Widget> header() {
    final accounts = data.accountNames.isEmpty
        ? t.pdf_report.all_accounts
        : data.accountNames.join(', ');

    return [
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          text('Monekin', size: 11, bold: true, color: _brand),
          text(t.pdf_report.document_title, color: _muted),
        ],
      ),
      pw.SizedBox(height: 10),
      text(data.periodLabel, size: 22, bold: true),
      pw.SizedBox(height: 2),
      text('${t.pdf_report.accounts}: $accounts', color: _muted),
      if (data.filterLabels.isNotEmpty)
        text(
          '${t.pdf_report.filters_applied}: ${data.filterLabels.join(' · ')}',
          color: _muted,
        ),
      pw.SizedBox(height: 2),
      text(
        [
          if (data.rateDate == null)
            t.pdf_report.amounts_in(currency: data.currencyCode)
          else
            t.pdf_report.rate_note(
              currency: data.currencyCode,
              date: date(data.rateDate!),
            ),
          if (data.periodInProgress) t.pdf_report.in_progress,
        ].join(' '),
        color: _muted,
      ),
    ];
  }

  pw.Widget footer(pw.Context context) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 8),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        text(
          t.pdf_report.generated_on(date: date(data.generatedAt)),
          size: 7.5,
          color: _muted,
        ),
        text(
          t.pdf_report.page(
            page: context.pageNumber,
            total: context.pagesCount,
          ),
          size: 7.5,
          color: _muted,
        ),
      ],
    ),
  );

  // --------------- SUMMARY ---------------

  List<pw.Widget> summary() {
    final totals = data.totals;
    final result = totals.income - totals.expense;
    final previous = data.previous;

    pw.Widget figure(
      String label,
      double value,
      double? previousValue,
      PdfColor color,
    ) {
      final change = previousValue == null || previousValue.abs() < 0.000001
          ? null
          : (value - previousValue) / previousValue.abs();

      return pw.Expanded(
        child: pw.Container(
          padding: const pw.EdgeInsets.all(10),
          decoration: const pw.BoxDecoration(
            color: _shade,
            borderRadius: pw.BorderRadius.all(pw.Radius.circular(6)),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              text(label, color: _muted),
              pw.SizedBox(height: 3),
              text(money(value), size: 15, bold: true, color: color),
              pw.SizedBox(height: 3),
              text(
                change == null
                    ? ' '
                    : t.pdf_report.summary.vs_previous(
                        percent: '${change > 0 ? '+' : ''}${percent(change)}',
                      ),
                size: 7.5,
                color: _muted,
              ),
            ],
          ),
        ),
      );
    }

    return [
      ...heading(t.pdf_report.sections.summary),
      pw.Row(
        children: [
          figure(
            t.pdf_report.cash_flow.income,
            totals.income,
            previous?.income,
            _positive,
          ),
          pw.SizedBox(width: 8),
          figure(
            t.pdf_report.cash_flow.expense,
            totals.expense,
            previous?.expense,
            _negative,
          ),
          pw.SizedBox(width: 8),
          figure(
            t.pdf_report.summary.result,
            result,
            previous?.result,
            result < 0 ? _negative : _positive,
          ),
        ],
      ),
      pw.SizedBox(height: 8),
      for (final highlight in highlights()) paragraph(highlight, color: _brand),
    ];
  }

  /// Sentences that sum up the period
  List<String> highlights() {
    final (:income, :expense) = data.totals;
    final result = income - expense;
    final previous = data.previous;
    final categories = reportCategoryTotals(
      data.transactions,
      data.rateOf,
      TransactionType.expense,
    );

    final sentences = <String>[];

    if (result > 0 && income > 0) {
      sentences.add(
        t.pdf_report.summary.saved(
          amount: money(result),
          percent: percent(result / income),
        ),
      );
    } else if (result < 0) {
      sentences.add(t.pdf_report.summary.overspent(amount: money(-result)));
    }

    if (previous != null && previous.expense > 0 && expense > 0) {
      final change = (expense - previous.expense) / previous.expense;

      if (change.abs() >= 0.005) {
        sentences.add(
          change > 0
              ? t.pdf_report.summary.spent_more(percent: percent(change))
              : t.pdf_report.summary.spent_less(percent: percent(-change)),
        );
      }

      double increaseOf(ReportCategoryTotal e) =>
          e.amount - (previous.expenseByCategory[e.category.id] ?? 0);

      final biggest = maxBy(categories, increaseOf);

      if (biggest != null && increaseOf(biggest) > 0) {
        sentences.add(
          t.pdf_report.summary.biggest_increase(
            category: biggest.category.name,
            amount: money(increaseOf(biggest)),
          ),
        );
      }
    }

    if (categories.isNotEmpty && expense > 0 && categories.first.amount > 0) {
      sentences.add(
        t.pdf_report.summary.top_category(
          category: categories.first.category.name,
          percent: percent(categories.first.amount / expense),
        ),
      );
    }

    return sentences;
  }

  // --------------- CASH FLOW ---------------

  List<pw.Widget> cashFlow() {
    final flow = data.cashFlow;
    final labels = t.pdf_report.cash_flow;

    return [
      ...heading(t.pdf_report.sections.cash_flow, freeSpace: 200),
      if (flow == null)
        paragraph(t.pdf_report.filters_no_balances)
      else ...[
        table(
          headers: [t.pdf_report.table.concept, t.pdf_report.table.amount],
          widths: const {0: pw.FlexColumnWidth(3), 1: pw.FlexColumnWidth(1)},
          numeric: {1},
          rows: [
            _Row([
              labels.starting_balance,
              money(flow.startingBalance),
            ], bold: true),
            _Row([labels.income, money(flow.income)]),
            _Row([labels.expense, money(-flow.expense)]),
            if (flow.transfers.abs() >= 0.005)
              _Row([labels.transfers, money(flow.transfers)]),
            if (flow.otherChanges.abs() >= 0.005)
              _Row([labels.other, money(flow.otherChanges)]),
            _Row([
              labels.ending_balance,
              money(flow.endingBalance),
            ], bold: true),
          ],
        ),
        pw.SizedBox(height: 4),
        if (flow.otherChanges.abs() >= 0.005) paragraph(labels.other_note),
      ],
      if (data.accountCashFlows.length > 1) ...[
        pw.NewPage(freeSpace: 80),
        subheading(labels.by_account),
        table(
          headers: [
            labels.account,
            labels.starting_short,
            labels.income,
            labels.expense,
            labels.transfers,
            labels.other,
            labels.ending_short,
          ],
          widths: const {
            0: pw.FlexColumnWidth(1.6),
            1: pw.FlexColumnWidth(1.2),
            2: pw.FlexColumnWidth(1.1),
            3: pw.FlexColumnWidth(1.1),
            4: pw.FlexColumnWidth(1.1),
            5: pw.FlexColumnWidth(1.1),
            6: pw.FlexColumnWidth(1.2),
          },
          numeric: {1, 2, 3, 4, 5, 6},
          rows: [
            for (final item in data.accountCashFlows)
              _Row([
                item.account.name,
                money(item.cashFlow.startingBalance),
                money(item.cashFlow.income),
                money(-item.cashFlow.expense),
                money(item.cashFlow.transfers),
                money(item.cashFlow.otherChanges),
                money(item.cashFlow.endingBalance),
              ]),
          ],
        ),
      ],
      if (data.buckets.any((b) => b.income != 0 || b.expense != 0)) ...[
        pw.NewPage(freeSpace: 200),
        subheading(labels.over_time),
        barChart(),
      ],
    ];
  }

  String bucketLabel(ReportBucket bucket) =>
      fonts.clean(switch (data.bucketSize) {
        ReportBucketSize.day ||
        ReportBucketSize.week => DateFormat.Md().format(bucket.start),
        ReportBucketSize.month => DateFormat.MMM().format(bucket.start),
        ReportBucketSize.year => DateFormat.y().format(bucket.start),
      });

  pw.Widget legendItem(PdfColor color, String label) => pw.Row(
    mainAxisSize: pw.MainAxisSize.min,
    children: [
      pw.Container(width: 7, height: 7, color: color),
      pw.SizedBox(width: 4),
      text(label, size: 8),
    ],
  );

  pw.Widget barChart() {
    final buckets = data.buckets;
    // Only the last buckets fit when the period spans many of them
    final shown = buckets.skip(max(0, buckets.length - 36)).toList();

    final top = shown.fold<double>(
      1,
      (value, b) => [value, b.income, b.expense].reduce(max),
    );
    final compact = NumberFormat.compact();
    final width = min(9.0, 180 / shown.length);
    // Show one label out of `step`, so they don't overlap
    final step = (shown.length / 12).ceil();

    pw.BarDataSet<pw.PointChartValue> bars(
      double Function(ReportBucket) valueOf,
      PdfColor color,
      double offset,
    ) => pw.BarDataSet(
      color: color,
      width: width,
      offset: offset,
      drawBorder: false,
      data: [
        for (final (i, bucket) in shown.indexed)
          pw.PointChartValue(i.toDouble(), max(0, valueOf(bucket))),
      ],
    );

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
          height: 150,
          child: pw.Chart(
            grid: pw.CartesianGrid(
              xAxis: pw.FixedAxis<int>(
                List.generate(shown.length, (i) => i),
                marginStart: width * 1.5,
                marginEnd: width * 1.5,
                textStyle: const pw.TextStyle(fontSize: 7, color: _muted),
                format: (value) =>
                    value % step == 0 ? bucketLabel(shown[value.toInt()]) : '',
              ),
              yAxis: pw.FixedAxis<double>(
                [for (var i = 0; i <= 4; i++) top * i / 4],
                divisions: true,
                divisionsColor: _line,
                textStyle: const pw.TextStyle(fontSize: 7, color: _muted),
                format: (value) => fonts.clean(compact.format(value)),
              ),
            ),
            datasets: [
              bars((b) => b.income, _positive, -width / 2),
              bars((b) => b.expense, _negative, width / 2),
            ],
          ),
        ),
        pw.SizedBox(height: 4),
        pw.Row(
          children: [
            legendItem(_positive, t.pdf_report.cash_flow.income),
            pw.SizedBox(width: 12),
            legendItem(_negative, t.pdf_report.cash_flow.expense),
          ],
        ),
      ],
    );
  }

  // --------------- CATEGORIES ---------------

  List<pw.Widget> categories() {
    final expenses = reportCategoryTotals(
      data.transactions,
      data.rateOf,
      TransactionType.expense,
    );
    final incomes = reportCategoryTotals(
      data.transactions,
      data.rateOf,
      TransactionType.income,
    );

    if (expenses.isEmpty && incomes.isEmpty) return [];

    return [
      ...heading(t.pdf_report.sections.categories, freeSpace: 220),
      if (expenses.isNotEmpty) ...[
        subheading(t.pdf_report.cash_flow.expense),
        if (expenses.any((e) => e.amount > 0)) ...[
          donutChart(expenses),
          pw.SizedBox(height: 8),
        ],
        categoryTable(expenses),
      ],
      if (incomes.isNotEmpty) ...[
        pw.NewPage(freeSpace: 80),
        pw.SizedBox(height: 8),
        subheading(t.pdf_report.cash_flow.income),
        categoryTable(incomes),
      ],
    ];
  }

  pw.Widget donutChart(List<ReportCategoryTotal> totals) {
    final positive = totals.where((e) => e.amount > 0).toList();
    final total = positive.map((e) => e.amount).sum;
    final others = positive.skip(_maxSlices).map((e) => e.amount).sum;

    final slices = [
      for (final item in positive.take(_maxSlices))
        (
          name: item.category.name,
          color: PdfColor.fromHex(item.category.color),
          amount: item.amount,
        ),
      if (others > 0)
        (name: t.pdf_report.table.others, color: _muted, amount: others),
    ];

    return pw.Row(
      children: [
        pw.SizedBox(
          width: 130,
          height: 130,
          child: pw.Chart(
            grid: pw.PieGrid(),
            datasets: [
              for (final slice in slices)
                pw.PieDataSet(
                  value: slice.amount,
                  color: slice.color,
                  innerRadius: 36,
                  legendPosition: pw.PieLegendPosition.none,
                ),
            ],
          ),
        ),
        pw.SizedBox(width: 24),
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              for (final slice in slices)
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 2),
                  child: legendItem(
                    slice.color,
                    '${slice.name}  ${percent(slice.amount / total)}',
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  pw.Widget categoryTable(List<ReportCategoryTotal> totals) {
    final total = totals.map((e) => e.amount).sum;
    String share(double amount) => total > 0 ? percent(amount / total) : '-';

    _Row row(ReportCategoryTotal item, {bool indented = false}) => _Row([
      item.category.name,
      '${item.count}',
      money(item.amount),
      share(item.amount),
    ], indented: indented);

    return table(
      headers: [
        t.pdf_report.table.category,
        t.pdf_report.table.count,
        t.pdf_report.table.amount,
        t.pdf_report.table.share,
      ],
      widths: const {
        0: pw.FlexColumnWidth(4),
        1: pw.FlexColumnWidth(0.8),
        2: pw.FlexColumnWidth(1.6),
        3: pw.FlexColumnWidth(1),
      },
      numeric: {1, 2, 3},
      rows: [
        for (final item in totals) ...[
          row(item),
          for (final child in item.children) row(child, indented: true),
        ],
        _Row([
          t.pdf_report.table.total,
          '${totals.map((e) => e.count).sum}',
          money(total),
          share(total),
        ], bold: true),
      ],
    );
  }

  // --------------- LEDGER ---------------

  List<pw.Widget> ledger() {
    if (data.transactions.isEmpty) return [];

    return [
      ...heading(t.pdf_report.sections.ledger, freeSpace: 100),
      table(
        headers: [
          t.pdf_report.table.date,
          t.pdf_report.table.concept,
          t.pdf_report.table.category,
          t.pdf_report.table.account,
          t.pdf_report.table.amount,
        ],
        widths: const {
          0: pw.FlexColumnWidth(1.3),
          1: pw.FlexColumnWidth(2.8),
          2: pw.FlexColumnWidth(1.6),
          3: pw.FlexColumnWidth(1.8),
          4: pw.FlexColumnWidth(1.5),
        },
        numeric: {4},
        rows: [
          for (final tr in data.transactions.sortedBy((tr) => tr.date))
            ledgerRow(tr),
        ],
      ),
    ];
  }

  _Row ledgerRow(ReportTransaction tr) {
    final isTransfer = tr.type == TransactionType.transfer;

    var amount = money(tr.value, tr.currencyCode);

    if (isTransfer &&
        tr.receivingCurrencyCode != null &&
        tr.receivingCurrencyCode != tr.currencyCode) {
      amount =
          '$amount » '
          '${money(tr.valueInDestiny ?? tr.value, tr.receivingCurrencyCode)}';
    }

    return _Row([
      date(tr.date),
      tr.concept,
      // Transfers and investments have no category, so their type is shown
      tr.category?.name ??
          switch (tr.type) {
            TransactionType.transfer => t.transaction.types.transfer(n: 1),
            TransactionType.investment => t.transaction.types.investment(n: 1),
            _ => '',
          },
      isTransfer
          ? '${tr.accountName} » ${tr.receivingAccountName}'
          : tr.accountName,
      amount,
    ]);
  }
}

class _Row {
  const _Row(this.cells, {this.bold = false, this.indented = false});

  final List<String> cells;
  final bool bold;
  final bool indented;
}
