import 'package:material_ui/material_ui.dart';
import 'package:monekin/core/presentation/app_colors.dart';
import 'package:monekin/i18n/generated/translations.g.dart';

/// What Free and Plus include, row by row
class PlusComparison extends StatelessWidget {
  const PlusComparison({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final c = t.plus.comparison;

    final rows = [
      (c.today, null, null),
      (c.backups, c.weekly, c.daily),
      (c.widgets, c.widgets_free, c.widgets_plus),
      (c.rates, c.rates_free, c.rates_plus),
      (c.pdf_reports, '', null),
    ];

    Widget cell(String? text, {required bool isPlus}) {
      final color = isPlus ? colors.plusEnd : colors.textBody;

      // `null` means included, an empty text means not included
      final child = text == null
          ? Icon(Icons.check_rounded, size: 20, color: color)
          : text.isEmpty
          ? Icon(Icons.remove_rounded, size: 20, color: colors.textHint)
          : Text(
              text,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall!.copyWith(
                color: color,
                fontWeight: isPlus ? FontWeight.w700 : null,
              ),
            );

      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Center(child: child),
      );
    }

    return Table(
      columnWidths: const {
        0: FlexColumnWidth(2),
        1: FlexColumnWidth(),
        2: FlexColumnWidth(),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          children: [
            const SizedBox.shrink(),
            Text(
              c.free,
              textAlign: TextAlign.center,
              style: textTheme.labelLarge!.copyWith(color: colors.textHint),
            ),
            Text(
              t.plus.badge,
              textAlign: TextAlign.center,
              style: textTheme.labelLarge!.copyWith(
                color: colors.plusEnd,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        for (final (feature, free, plus) in rows)
          TableRow(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: Theme.of(context).dividerColor),
              ),
            ),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(feature, style: textTheme.bodyMedium),
              ),
              cell(free, isPlus: false),
              cell(plus, isPlus: true),
            ],
          ),
      ],
    );
  }
}
