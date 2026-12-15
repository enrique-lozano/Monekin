import 'package:material_ui/material_ui.dart';
import 'package:monekin/app/plus/plus.page.dart';
import 'package:monekin/core/presentation/app_colors.dart';
import 'package:monekin/core/services/plus/plus_service.dart';
import 'package:monekin/i18n/generated/translations.g.dart';

/// Entry point to the Plus screen, at the top of the settings
class PlusSettingsCard extends StatelessWidget {
  const PlusSettingsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final plus = PlusService.instance;
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return StreamBuilder(
      stream: plus.isPlusActiveStream,
      initialData: plus.isPlusActive,
      builder: (context, snapshot) {
        final plan = plus.activePlan;

        final description = plus.isFreeOnThisPlatform
            ? t.plus.free_on_windows_short
            : !snapshot.data!
            ? t.plus.card_descr
            : plan != null
            ? t.plus.active.plan(plan: planName(plan.productIdentifier))
            : t.plus.active.title;

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: () => PlusPage.open(),
              borderRadius: BorderRadius.circular(20),
              child: Ink(
                decoration: BoxDecoration(
                  gradient: colors.plusGradient,
                  borderRadius: BorderRadius.circular(20),
                ),
                padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
                child: Row(
                  spacing: 14,
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      color: colors.plusAccent,
                      size: 32,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(
                            t.plus.title,
                            style: textTheme.titleMedium!.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            description,
                            style: textTheme.bodySmall!.copyWith(
                              color: Colors.white.withValues(alpha: 0.9),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: Colors.white,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
