import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monekin/app/layout/page_framework.dart';
import 'package:monekin/app/reports/pdf_report.page.dart';
import 'package:monekin/app/settings/widgets/settings_list_utils.dart';
import 'package:monekin/core/database/backup/backup_database_service.dart';
import 'package:monekin/core/database/services/transaction/transaction_service.dart';
import 'package:monekin/core/presentation/animations/animated_expanded.dart';
import 'package:monekin/core/presentation/helpers/snackbar.dart';
import 'package:monekin/core/presentation/styles/button_styles.dart';
import 'package:monekin/core/presentation/widgets/persistent_footer_button.dart';
import 'package:monekin/core/presentation/widgets/plus_badge.dart';
import 'package:monekin/core/presentation/widgets/transaction_filter/transaction_filter_set.dart';
import 'package:monekin/core/presentation/widgets/transaction_filter/transaction_filter_sheet_modal.dart';
import 'package:monekin/core/utils/logger.dart';
import 'package:monekin/i18n/generated/translations.g.dart';
import 'package:path_provider/path_provider.dart';
import 'package:saf_stream/saf_stream.dart';
import 'package:saf_util/saf_util.dart';
import 'package:share_plus/share_plus.dart';

enum _ExportFormats { csv, db }

class ExportDataPage extends StatefulWidget {
  const ExportDataPage({super.key});

  @override
  State<ExportDataPage> createState() => _ExportDataPageState();
}

class _ExportDataPageState extends State<ExportDataPage> {
  _ExportFormats selectedExportFormat = _ExportFormats.db;

  TransactionFilterSet filters = const TransactionFilterSet();

  bool _isDownloading = false;
  bool _isSharing = false;

  void _showErrorSnackBar(String error) {
    MonekinSnackbar.error(SnackbarParams.fromError(error));
  }

  Future<File> _generateExportFile(String directoryPath) async {
    if (selectedExportFormat == _ExportFormats.db) {
      final dbFile = await BackupDatabaseService().exportDatabaseFile(
        directoryPath,
      );

      return dbFile;
    } else {
      final transactions = await TransactionService.instance
          .getTransactions(filters: filters)
          .first;

      final csvFile = await BackupDatabaseService().exportSpreadsheet(
        directoryPath,
        transactions,
      );

      return csvFile;
    }
  }

  Future<void> _shareFile() async {
    if (_isSharing) return; // Prevent multiple concurrent operations

    setState(() {
      _isSharing = true;
    });

    try {
      final directory = await getTemporaryDirectory();
      final exportedFile = await _generateExportFile(directory.path);

      final xFile = selectedExportFormat == _ExportFormats.csv
          ? XFile(exportedFile.path, mimeType: 'text/csv')
          : XFile(exportedFile.path);

      await SharePlus.instance.share(
        ShareParams(
          title: selectedExportFormat == _ExportFormats.csv
              ? t.backup.export.transactions
              : t.backup.export.all,
          files: [xFile],
        ),
      );

      if (selectedExportFormat == _ExportFormats.db) {
        await BackupDatabaseService().recordBackupDone();
      }

      await File(exportedFile.path)
          .delete()
          .then((v) {
            Logger.printDebug('Temporary file deleted: $exportedFile');
          })
          .catchError((err) {
            Logger.printDebug('Error deleting temporary file: $err');
          });
    } catch (err) {
      _showErrorSnackBar('$err');
    } finally {
      if (mounted) {
        setState(() {
          _isSharing = false;
        });
      }
    }
  }

  Future<void> downloadFile() async {
    if (_isDownloading) return; // Prevent multiple concurrent operations

    setState(() {
      _isDownloading = true;
    });

    if (Platform.isAndroid) {
      try {
        final safUtil = SafUtil();

        final directory = await safUtil.pickDirectory(
          writePermission: true,
          persistablePermission: true,
        );

        if (directory == null) {
          MonekinSnackbar.info(SnackbarParams(t.backup.no_directory_selected));
          return;
        }

        final directoryUri = directory.uri;

        final tempDir = await getTemporaryDirectory();
        final exportedFile = await _generateExportFile(tempDir.path);

        final safStream = SafStream();

        final timestamp = DateTime.now().millisecondsSinceEpoch;

        final fileName = selectedExportFormat == _ExportFormats.csv
            ? 'monekin_export_$timestamp.csv'
            : 'monekin_export_$timestamp.db';

        final mimeType = selectedExportFormat == _ExportFormats.csv
            ? 'text/csv'
            : 'application/octet-stream';

        await safStream.pasteLocalFile(
          exportedFile.path,
          directoryUri,
          fileName,
          mimeType,
        );

        try {
          await exportedFile.delete();
        } catch (_) {}

        if (selectedExportFormat == _ExportFormats.db) {
          await BackupDatabaseService().recordBackupDone();
        }

        MonekinSnackbar.success(
          SnackbarParams(t.backup.export.success(x: directory.name)),
        );
      } catch (err) {
        _showErrorSnackBar('$err');
      } finally {
        if (mounted) {
          setState(() {
            _isDownloading = false;
          });
        }
      }
    } else {
      try {
        String? path;

        try {
          path = await FilePicker.getDirectoryPath();
        } catch (e) {
          // Platform doesn't support directory picker, use documents directory as fallback
          path = (await getApplicationDocumentsDirectory()).path;
        }

        if (path == null) {
          MonekinSnackbar.info(SnackbarParams(t.backup.no_directory_selected));
          return;
        }

        final file = await _generateExportFile(path);

        if (selectedExportFormat == _ExportFormats.db) {
          await BackupDatabaseService().recordBackupDone();
        }

        MonekinSnackbar.success(
          SnackbarParams(t.backup.export.success(x: file.parent.path)),
        );
      } catch (err) {
        _showErrorSnackBar('$err');
      } finally {
        if (mounted) {
          setState(() {
            _isDownloading = false;
          });
        }
      }
    }
  }

  Widget buttonLoadingIndicator() {
    return const SizedBox(
      width: 16,
      height: 16,
      child: CircularProgressIndicator(strokeWidth: 2),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final isDownloadingOrSharing = _isDownloading || _isSharing;
    final footerButtons = [
      Row(
        children: [
          Flexible(
            child: PersistentFooterButton(
              child: FilledButton.icon(
                icon: _isDownloading
                    ? buttonLoadingIndicator()
                    : const Icon(Icons.download_rounded),
                label: Text(t.ui_actions.download),
                style: getBigButtonStyle(context),
                onPressed: isDownloadingOrSharing ? null : () => downloadFile(),
              ),
            ),
          ),
          Flexible(
            child: PersistentFooterButton(
              child: FilledButton.icon(
                icon: _isSharing
                    ? buttonLoadingIndicator()
                    : const Icon(Icons.share_rounded),
                label: Text(t.ui_actions.share),
                style: getBigButtonStyle(context),
                onPressed: isDownloadingOrSharing ? null : () => _shareFile(),
              ),
            ),
          ),
        ],
      ),
    ];

    return PageFramework(
      title: t.backup.export.title,
      persistentFooterButtons: footerButtons,
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 12, top: 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // A readable document, unlike the formats below
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_rounded),
              title: Row(
                spacing: 8,
                children: [
                  Flexible(child: Text(t.pdf_report.title)),
                  const PlusBadge(),
                ],
              ),
              subtitle: Text(t.pdf_report.descr),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => PdfReportPage.open(),
            ),
            createListSeparator(context, t.backup.export.type_of_export),
            RadioGroup(
              onChanged: (v) {
                if (v == null) return;

                selectedExportFormat = v;

                if (selectedExportFormat == _ExportFormats.db) {
                  filters = const TransactionFilterSet();
                }

                setState(() {});
              },
              groupValue: selectedExportFormat,
              child: Column(
                children: [
                  RadioListTile(
                    value: _ExportFormats.db,
                    secondary: const Icon(Icons.security),
                    title: Text(t.backup.export.all),
                    subtitle: Text(t.backup.export.all_descr),
                  ),
                  RadioListTile(
                    value: _ExportFormats.csv,
                    secondary: const Icon(Icons.format_quote_rounded),
                    title: Text(t.backup.export.transactions),
                    subtitle: Text(t.backup.export.transactions_descr),
                  ),
                ],
              ),
            ),

            AnimatedExpanded(
              expand: selectedExportFormat == _ExportFormats.csv,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  createListSeparator(context, t.backup.export.other_options),
                  ListTile(
                    leading: Builder(
                      builder: (context) {
                        final icon = const Icon(Icons.filter_alt_outlined);

                        if (!filters.hasFilter) {
                          return icon;
                        }

                        return Badge(child: icon);
                      },
                    ),
                    title: Text(t.home.filter_transactions),
                    subtitle: StreamBuilder(
                      stream: TransactionService.instance.countTransactions(
                        filters: filters,
                      ),
                      builder: (context, asyncSnapshot) {
                        return Text(
                          !filters.hasFilter
                              ? t.transaction.list.all
                              : t.backup.export.transactions_to_export(
                                  n: asyncSnapshot.data ?? 0,
                                ),
                        );
                      },
                    ),
                    onTap: () {
                      openFilterSheetModal(
                        context,
                        FilterSheetModal(preselectedFilter: filters),
                      ).then((newFilters) {
                        if (newFilters != null) {
                          setState(() {
                            filters = newFilters;
                          });
                        }
                      });
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
