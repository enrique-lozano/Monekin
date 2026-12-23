import 'package:material_ui/material_ui.dart';
import 'package:monekin/app/plus/plus.page.dart';
import 'package:monekin/app/plus/widgets/plus_wordmark.dart';
import 'package:monekin/core/extensions/color.extensions.dart';
import 'package:monekin/core/presentation/app_colors.dart';
import 'package:monekin/core/presentation/theme.dart';
import 'package:monekin/core/presentation/widgets/tappable.dart';
import 'package:monekin/core/services/plus/plus_service.dart';
import 'package:monekin/i18n/generated/translations.g.dart';

/// Entry point to the Plus screen, at the top of the "More" tab
class PlusCard extends StatelessWidget {
  const PlusCard({super.key});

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

        return Tappable(
          bgColor: isAppInLightBrightness(context)
              ? colors.plus.lighten(0.85)
              : colors.plus.darken(0.8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(width: 2, color: colors.plus),
          ),
          onTap: () => PlusPage.open(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
            child: Row(
              spacing: 12,
              children: [
                Icon(Icons.auto_awesome_rounded, size: 28, color: colors.plus),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      const PlusWordmark(),
                      Text(description, style: textTheme.bodyMedium),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: colors.plus),
              ],
            ),
          ),
        );
      },
    );
  }
}
