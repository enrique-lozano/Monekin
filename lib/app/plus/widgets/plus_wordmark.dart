import 'package:material_ui/material_ui.dart';
import 'package:monekin/core/presentation/app_colors.dart';
import 'package:monekin/i18n/generated/translations.g.dart';

/// "Monekin" followed by a "Plus" pill
class PlusWordmark extends StatelessWidget {
  const PlusWordmark({super.key, this.large = false, this.onGradient = false});

  final bool large;

  /// Whether it's drawn over the Plus gradient
  final bool onGradient;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    final style = (large ? textTheme.headlineMedium : textTheme.titleLarge)!
        .copyWith(
          fontWeight: FontWeight.w800,
          color: onGradient ? colors.onPlus : null,
        );

    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Text('Monekin', style: style),
        DecoratedBox(
          decoration: BoxDecoration(
            color: onGradient ? colors.onPlus : null,
            gradient: onGradient ? null : colors.plusGradient,
            borderRadius: BorderRadius.circular(99),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: large ? 12 : 10,
              vertical: 2,
            ),
            child: Text(
              t.plus.badge,
              style: style.copyWith(
                fontSize: style.fontSize! * 0.7,
                color: onGradient ? colors.plusStart : colors.onPlus,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
