import 'package:material_ui/material_ui.dart';
import 'package:monekin/app/plus/plus.page.dart';
import 'package:monekin/core/presentation/app_colors.dart';
import 'package:monekin/core/services/plus/plus_service.dart';
import 'package:monekin/i18n/generated/translations.g.dart';

/// Marks a Plus feature. Opens the Plus screen when tapped, and hides once
/// Plus is active.
class PlusBadge extends StatelessWidget {
  const PlusBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return StreamBuilder(
      stream: PlusService.instance.isPlusActiveStream,
      initialData: PlusService.instance.isPlusActive,
      builder: (context, snapshot) {
        if (snapshot.data!) return const SizedBox.shrink();

        return Semantics(
          button: true,
          label: t.plus.badge_hint,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: () => PlusPage.open(),
              borderRadius: BorderRadius.circular(99),
              child: Ink(
                decoration: BoxDecoration(
                  gradient: colors.plusGradient,
                  borderRadius: BorderRadius.circular(99),
                ),
                padding: const EdgeInsets.fromLTRB(6, 2, 8, 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 3,
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      size: 12,
                      color: colors.plusAccent,
                    ),
                    Text(
                      t.plus.badge,
                      style: Theme.of(context).textTheme.labelSmall!.copyWith(
                        color: colors.onPlus,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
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
