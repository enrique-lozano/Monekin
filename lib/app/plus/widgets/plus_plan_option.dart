import 'package:material_ui/material_ui.dart';
import 'package:monekin/app/plus/plus.page.dart';
import 'package:monekin/core/presentation/app_colors.dart';
import 'package:monekin/i18n/generated/translations.g.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

/// A selectable Plus plan, with its price from the store
class PlusPlanOption extends StatelessWidget {
  const PlusPlanOption({
    super.key,
    required this.plan,
    required this.isSelected,
    required this.onTap,
    this.monthlyPlan,
  });

  final Package plan;
  final bool isSelected;
  final VoidCallback? onTap;

  /// To show how much the yearly plan saves
  final Package? monthlyPlan;

  static String priceText(Package plan) {
    final price = plan.storeProduct.priceString;

    return switch (plan.packageType) {
      PackageType.monthly => t.plus.plans.per_month(price: price),
      PackageType.annual => t.plus.plans.per_year(price: price),
      _ => t.plus.plans.once(price: price),
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    final name = switch (plan.packageType) {
      PackageType.monthly => t.plus.plans.monthly,
      PackageType.annual => t.plus.plans.yearly,
      _ => t.plus.plans.lifetime,
    };

    final monthlyPrice = monthlyPlan?.storeProduct.price;
    final savings =
        plan.packageType == PackageType.annual && monthlyPrice != null
        ? (100 - plan.storeProduct.price / (monthlyPrice * 12) * 100).round()
        : 0;

    final tags = [
      if (savings > 0) t.plus.plans.save(percent: savings),
      if (hasFreeTrial(plan)) t.plus.plans.free_month,
    ];

    final borderColor = isSelected
        ? colors.plus
        : Theme.of(context).colorScheme.outlineVariant;

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: isSelected ? 2 : 1),
            color: isSelected ? colors.plus.withValues(alpha: 0.1) : null,
          ),
          child: Row(
            spacing: 12,
            children: [
              Icon(
                isSelected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: isSelected ? colors.plus : colors.textHint,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      name,
                      style: textTheme.titleSmall!.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      priceText(plan),
                      style: textTheme.bodyMedium!.copyWith(
                        color: colors.textBody,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 4,
                children: [
                  for (final tag in tags)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: colors.plusGradient,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        child: Text(
                          tag,
                          style: textTheme.labelSmall!.copyWith(
                            color: colors.onPlus,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
