import 'package:material_ui/material_ui.dart';
import 'package:monekin/core/presentation/app_colors.dart';
import 'package:monekin/i18n/generated/translations.g.dart';

/// What Plus adds on top of the free app
class PlusBenefits extends StatelessWidget {
  const PlusBenefits({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final b = t.plus.benefits;

    final benefits = [
      (Icons.backup_rounded, b.backups, b.backups_descr),
      (Icons.widgets_rounded, b.widgets, b.widgets_descr),
      (Icons.currency_exchange_rounded, b.rates, b.rates_descr),
      (Icons.picture_as_pdf_rounded, b.pdf_reports, b.pdf_reports_descr),
      (Icons.favorite_rounded, b.support, b.support_descr),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        for (final (icon, title, description) in benefits)
          Row(
            spacing: 14,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.plus.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Icon(icon, size: 22, color: colors.plus),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: textTheme.titleSmall!.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      description,
                      style: textTheme.bodySmall!.copyWith(
                        color: colors.textHint,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }
}
