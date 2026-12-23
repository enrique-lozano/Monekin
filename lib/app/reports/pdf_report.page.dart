import 'package:material_ui/material_ui.dart';
import 'package:monekin/app/accounts/account_selector.dart';
import 'package:monekin/app/layout/page_framework.dart';
import 'package:monekin/app/plus/plus.page.dart';
import 'package:monekin/app/reports/pdf_report_preview.page.dart';
import 'package:monekin/app/settings/widgets/settings_list_utils.dart';
import 'package:monekin/core/database/services/account/account_service.dart';
import 'package:monekin/core/models/date-utils/date_period_state.dart';
import 'package:monekin/core/presentation/styles/button_styles.dart';
import 'package:monekin/core/presentation/widgets/dates/segmented_calendar_button.dart';
import 'package:monekin/core/presentation/widgets/filter_row_indicator.dart';
import 'package:monekin/core/presentation/widgets/persistent_footer_button.dart';
import 'package:monekin/core/presentation/widgets/transaction_filter/transaction_filter_set.dart';
import 'package:monekin/core/routes/route_utils.dart';
import 'package:monekin/core/services/pdf_report/report_document.dart';
import 'package:monekin/i18n/generated/translations.g.dart';

/// Lets the user choose what goes into a PDF report
class PdfReportPage extends StatefulWidget {
  const PdfReportPage({super.key, this.period, this.filters});

  /// Defaults to the last complete month
  final DatePeriodState? period;
  final TransactionFilterSet? filters;

  /// PDF reports are a Plus feature: the Plus screen is shown without it
  static Future<void> open({
    DatePeriodState? period,
    TransactionFilterSet? filters,
  }) async {
    if (!PlusPage.requirePlus()) return;

    await RouteUtils.pushRoute(PdfReportPage(period: period, filters: filters));
  }

  @override
  State<PdfReportPage> createState() => _PdfReportPageState();
}

class _PdfReportPageState extends State<PdfReportPage> {
  late DatePeriodState period =
      widget.period ?? const DatePeriodState(periodModifier: -1);
  late TransactionFilterSet filters =
      widget.filters ?? const TransactionFilterSet();

  final Set<ReportSection> sections = {...ReportSection.values};

  Future<void> _selectAccounts() async {
    final accounts = await AccountService.instance.getAccounts().first;
    if (!mounted) return;

    final selected = await showAccountSelectorBottomSheet(
      context,
      AccountSelectorModal(
        allowMultiSelection: true,
        filterSavingAccounts: false,
        selectedAccounts: accounts
            .where((a) => filters.accountsIDs?.contains(a.id) ?? true)
            .toList(),
      ),
    );

    if (selected == null || selected.isEmpty) return;

    setState(() {
      filters = filters.copyWith(
        accountsIDs: selected.length == accounts.length
            ? null
            : selected.map((a) => a.id).toList(),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);

    final hasOtherFilters = filters.copyWith(accountsIDs: null).hasFilter;

    return PageFramework(
      title: t.pdf_report.title,
      persistentFooterButtons: [
        PersistentFooterButton(
          child: FilledButton.icon(
            icon: const Icon(Icons.picture_as_pdf_rounded),
            label: Text(t.pdf_report.create),
            style: getBigButtonStyle(context),
            onPressed: sections.isEmpty
                ? null
                : () => RouteUtils.pushRoute(
                    PdfReportPreviewPage(
                      period: period,
                      filters: filters,
                      sections: {...sections},
                    ),
                  ),
          ),
        ),
      ],
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            createListSeparator(context, t.pdf_report.period),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedCalendarButton(
                initialDatePeriodService: period,
                borderRadius: 8,
                buttonHeight: 44,
                onChanged: (value) => setState(() => period = value),
              ),
            ),
            createListSeparator(context, t.pdf_report.accounts),
            ListTile(
              leading: const Icon(Icons.account_balance_wallet_outlined),
              title: StreamBuilder(
                stream: filters.accounts(),
                builder: (context, snapshot) => Text(
                  filters.accountsIDs == null
                      ? t.pdf_report.all_accounts
                      : (snapshot.data ?? []).map((a) => a.name).join(', '),
                ),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _selectAccounts,
            ),
            // Filters carried over from the stats page, which can be removed
            if (hasOtherFilters) ...[
              createListSeparator(context, t.pdf_report.filters_applied),
              FilterRowIndicator(
                filters: filters,
                onChange: (value) => setState(() => filters = value),
              ),
            ],
            createListSeparator(context, t.pdf_report.sections_title),
            for (final section in ReportSection.values)
              CheckboxListTile(
                value: sections.contains(section),
                title: Text(switch (section) {
                  ReportSection.summary => t.pdf_report.sections.summary,
                  ReportSection.cashFlow => t.pdf_report.sections.cash_flow,
                  ReportSection.categories => t.pdf_report.sections.categories,
                  ReportSection.ledger => t.pdf_report.sections.ledger,
                }),
                subtitle: Text(switch (section) {
                  ReportSection.summary => t.pdf_report.sections.summary_descr,
                  ReportSection.cashFlow =>
                    t.pdf_report.sections.cash_flow_descr,
                  ReportSection.categories =>
                    t.pdf_report.sections.categories_descr,
                  ReportSection.ledger => t.pdf_report.sections.ledger_descr,
                }),
                onChanged: (selected) => setState(() {
                  selected! ? sections.add(section) : sections.remove(section);
                }),
              ),
          ],
        ),
      ),
    );
  }
}
