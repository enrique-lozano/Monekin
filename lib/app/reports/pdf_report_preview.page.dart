import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monekin/app/layout/page_framework.dart';
import 'package:monekin/core/database/services/currency/currency_service.dart';
import 'package:monekin/core/models/date-utils/date_period_state.dart';
import 'package:monekin/core/presentation/helpers/snackbar.dart';
import 'package:monekin/core/presentation/widgets/number_ui_formatters/decimal_separator.dart';
import 'package:monekin/core/presentation/widgets/number_ui_formatters/ui_number_formatter.dart';
import 'package:monekin/core/presentation/widgets/transaction_filter/transaction_filter_set.dart';
import 'package:monekin/core/services/pdf_report/report_data.dart';
import 'package:monekin/core/services/pdf_report/report_data_service.dart';
import 'package:monekin/core/services/pdf_report/report_document.dart';
import 'package:monekin/core/services/pdf_report/report_fonts.dart';
import 'package:monekin/core/utils/logger.dart';
import 'package:monekin/i18n/generated/translations.g.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:saf_stream/saf_stream.dart';
import 'package:saf_util/saf_util.dart';

typedef _ReportSource = ({
  ReportData data,
  ReportFonts fonts,
  ReportAmountFormatter formatAmount,
});

/// Shows the report, and lets the user share, print or save it
class PdfReportPreviewPage extends StatefulWidget {
  const PdfReportPreviewPage({
    super.key,
    required this.period,
    required this.filters,
    required this.sections,
  });

  final DatePeriodState period;
  final TransactionFilterSet filters;
  final Set<ReportSection> sections;

  @override
  State<PdfReportPreviewPage> createState() => _PdfReportPreviewPageState();
}

class _PdfReportPreviewPageState extends State<PdfReportPreviewPage> {
  late final Future<_ReportSource> _source = _loadSource();

  Future<_ReportSource> _loadSource() async {
    final data = await ReportDataService.instance.getReportData(
      period: widget.period,
      filters: widget.filters,
    );

    final currencies = {
      for (final currency
          in await CurrencyService.instance.getAllCurrencies().first ?? [])
        currency.code: currency,
    };

    String formatAmount(double amount, String currencyCode) {
      final currency = currencies[currencyCode];
      final formatted = UINumberFormatter.currency(
        amountToConvert: amount,
        currency: currency,
      ).getFormattedAmount();

      // The formatter drops the decimal separator from the symbol
      final symbol = currency!.symbol.replaceAll(currentDecimalSep, '');

      return symbol.isEmpty
          ? formatted
          : formatted.replaceFirst(symbol, currency.symbol);
    }

    final fonts = await ReportFonts.load(
      // Any text that may need more than the bundled fonts
      text: [
        t.pdf_report.document_title,
        data.periodLabel,
        ...data.accountNames,
        ...data.filterLabels,
        ...currencies.values.map((c) => c.symbol),
        for (final tr in data.transactions) ...[
          tr.concept,
          tr.accountName,
          tr.receivingAccountName ?? '',
          tr.category?.name ?? '',
          tr.category?.root.name ?? '',
        ],
        for (final item in data.accountCashFlows) item.account.name,
      ].join(),
      traditionalChinese:
          LocaleSettings.currentLocale.flutterLocale.countryCode == 'TW',
    );

    return (data: data, fonts: fonts, formatAmount: formatAmount);
  }

  Future<Uint8List> _build(PdfPageFormat format) async {
    final source = await _source;

    return buildReportPdf(
      data: source.data,
      sections: widget.sections,
      fonts: source.fonts,
      formatAmount: source.formatAmount,
      pageFormat: format,
    );
  }

  String get _fileName {
    final date = widget.period.startDate ?? DateTime.now();

    return 'monekin_report_${DateFormat('yyyy-MM-dd', 'en').format(date)}.pdf';
  }

  Future<void> _save(Uint8List bytes) async {
    try {
      final String location;

      if (Platform.isAndroid) {
        final directory = await SafUtil().pickDirectory(writePermission: true);
        if (directory == null) return;

        await SafStream().writeFileBytes(
          directory.uri,
          _fileName,
          'application/pdf',
          bytes,
        );
        location = directory.name;
      } else {
        String? path;

        try {
          path = await FilePicker.getDirectoryPath();
        } catch (_) {
          // Platform doesn't support directory picker
          path = (await getApplicationDocumentsDirectory()).path;
        }

        if (path == null) return;

        await File('$path${Platform.pathSeparator}$_fileName')
            .writeAsBytes(bytes);
        location = path;
      }

      MonekinSnackbar.success(SnackbarParams(t.pdf_report.saved(x: location)));
    } catch (err) {
      MonekinSnackbar.error(SnackbarParams.fromError(err));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);

    return PageFramework(
      title: t.pdf_report.preview,
      body: PdfPreview(
        build: _build,
        pdfFileName: _fileName,
        initialPageFormat: PdfPageFormat.a4,
        pageFormats: const {
          'A4': PdfPageFormat.a4,
          'Letter': PdfPageFormat.letter,
        },
        canChangeOrientation: false,
        canDebug: false,
        actions: [
          PdfPreviewAction(
            icon: const Icon(Icons.save_alt_rounded),
            onPressed: (context, build, format) async =>
                _save(await build(format)),
          ),
        ],
        onError: (context, error) {
          Logger.printDebug('Error building the PDF report: $error');

          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                error is ReportFontUnavailableException
                    ? t.pdf_report.font_error
                    : error.toString(),
                textAlign: TextAlign.center,
              ),
            ),
          );
        },
      ),
    );
  }
}
