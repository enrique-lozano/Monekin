import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monekin/app/layout/page_framework.dart';
import 'package:monekin/app/plus/widgets/plus_benefits.dart';
import 'package:monekin/app/plus/widgets/plus_id_field.dart';
import 'package:monekin/app/plus/widgets/plus_plan_option.dart';
import 'package:monekin/app/plus/widgets/plus_wordmark.dart';
import 'package:monekin/app/settings/help_us_page.dart';
import 'package:monekin/core/extensions/padding.extension.dart';
import 'package:monekin/core/presentation/app_colors.dart';
import 'package:monekin/core/presentation/helpers/snackbar.dart';
import 'package:monekin/core/presentation/styles/button_styles.dart';
import 'package:monekin/core/presentation/widgets/confirm_dialog.dart';
import 'package:monekin/core/presentation/widgets/inline_info_card.dart';
import 'package:monekin/core/presentation/widgets/persistent_footer_button.dart';
import 'package:monekin/core/routes/route_utils.dart';
import 'package:monekin/core/services/plus/plus_service.dart';
import 'package:monekin/core/utils/open_external_url.dart';
import 'package:monekin/i18n/generated/translations.g.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// Shows what Plus includes and lets the user buy it, or the current plan if
/// Plus is already active
class PlusPage extends StatefulWidget {
  const PlusPage({super.key});

  static Future<void> open() => RouteUtils.pushRoute(const PlusPage());

  /// To call before using a Plus feature. Opens the Plus screen and returns
  /// `false` if Plus is not active.
  static bool requirePlus() {
    if (PlusService.instance.isPlusActive) return true;

    unawaited(open());
    return false;
  }

  @override
  State<PlusPage> createState() => _PlusPageState();
}

class _PlusPageState extends State<PlusPage> {
  final plus = PlusService.instance;

  late Future<List<Package>> _plans;
  Package? _selectedPlan;
  bool _canPurchase = true;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _plans = _loadPlans();
  }

  Future<List<Package>> _loadPlans() async {
    _canPurchase = await plus.canPurchase;
    if (!_canPurchase || plus.isPlusActive) return [];

    final offering = await plus.getPlans();
    final plans = [
      offering?.monthly,
      offering?.annual,
      offering?.lifetime,
    ].nonNulls.toList();

    if (plans.isEmpty) throw Exception('No plans found');

    _selectedPlan = offering?.annual ?? plans.first;
    return plans;
  }

  Future<void> _runBusy(Future<void> Function() action) async {
    setState(() => _isBusy = true);
    try {
      await action();
    } catch (e) {
      MonekinSnackbar.error(SnackbarParams.fromError(e));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _purchase() => _runBusy(() async {
    if (!await plus.purchase(_selectedPlan!) || !plus.isPlusActive) return;
    if (mounted) await _showWelcomeDialog();
  });

  Future<void> _restore() => _runBusy(() async {
    await plus.restorePurchases();

    if (plus.isPlusActive) {
      MonekinSnackbar.success(SnackbarParams(t.plus.restore_success));
    } else {
      MonekinSnackbar.info(SnackbarParams(t.plus.restore_none));
    }
  });

  Future<void> _showWelcomeDialog() {
    final plusId = plus.plusId!;

    return confirmDialog(
      context,
      icon: Icons.auto_awesome_rounded,
      dialogTitle: t.plus.welcome.title,
      contentParagraphs: [
        Text(t.plus.welcome.descr),
        Text(t.plus.welcome.plus_id_descr),
        PlusIdField(plusId: plusId),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: plus.isPlusActiveStream,
      initialData: plus.isPlusActive,
      builder: (context, snapshot) {
        final isActive = snapshot.data!;

        return FutureBuilder(
          future: _plans,
          builder: (context, plansSnapshot) {
            final showPlans = !isActive && _canPurchase;

            return PageFramework(
              persistentFooterButtons: showPlans && !plansSnapshot.hasError
                  ? [_buildPurchaseButton(isLoading: !plansSnapshot.hasData)]
                  : null,
              body: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  16,
                  8,
                  16,
                  24,
                ).withSafeBottom(context),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 24,
                      children: [
                        _PlusHeader(
                          description: isActive
                              ? t.plus.welcome.descr
                              : t.plus.header_descr,
                          footer: isActive && !plus.isFreeOnThisPlatform
                              ? _buildActivePlan()
                              : null,
                        ),
                        if (plus.isFreeOnThisPlatform)
                          InlineInfoCard(
                            text: t.plus.free_on_windows,
                            mode: InlineInfoCardMode.info,
                          )
                        else if (isActive) ...[
                          if (plus.plusId != null) _buildPlusId(plus.plusId!),
                          _buildIncluded(),
                          _buildSecondaryActions(),
                        ] else ...[
                          const PlusBenefits(),
                          if (!_canPurchase)
                            InlineInfoCard(
                              text: t.plus.not_available,
                              mode: InlineInfoCardMode.info,
                            )
                          else
                            _buildPlans(plansSnapshot),
                          _buildSecondaryActions(),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPlans(AsyncSnapshot<List<Package>> snapshot) {
    if (snapshot.hasError) {
      return Column(
        spacing: 8,
        children: [
          InlineInfoCard(
            text: t.plus.plans_error,
            mode: InlineInfoCardMode.warn,
          ),
          TextButton(
            onPressed: () => setState(() => _plans = _loadPlans()),
            child: Text(t.ui_actions.retry),
          ),
        ],
      );
    }

    final isLoading = !snapshot.hasData;
    final plans = snapshot.data ?? _placeholderPlans;
    final selectedPlan = _selectedPlan ?? _placeholderPlans[1];
    final monthly = plans
        .where((p) => p.packageType == PackageType.monthly)
        .firstOrNull;

    return Skeletonizer(
      enabled: isLoading,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          for (final plan in plans)
            PlusPlanOption(
              plan: plan,
              monthlyPlan: monthly,
              isSelected: plan == selectedPlan,
              onTap: _isBusy || isLoading
                  ? null
                  : () => setState(() => _selectedPlan = plan),
            ),
          const SizedBox(height: 4),
          Text(
            _purchaseNote(selectedPlan),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall!
                .copyWith(color: AppColors.of(context).textHint),
          ),
        ],
      ),
    );
  }

  Widget _buildSecondaryActions() {
    final style = TextButton.styleFrom(
      foregroundColor: AppColors.of(context).textHint,
      visualDensity: VisualDensity.compact,
    );

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      children: [
        if (_canPurchase && !plus.isPlusActive)
          TextButton(
            style: style,
            onPressed: _isBusy ? null : _restore,
            child: Text(t.plus.restore),
          ),
        TextButton.icon(
          style: style,
          icon: const Icon(Icons.favorite_rounded, size: 18),
          label: Text(t.plus.other_ways_to_help),
          onPressed: () => RouteUtils.pushRoute(const HelpUsPage()),
        ),
      ],
    );
  }

  String _purchaseNote(Package plan) {
    if (plan.packageType == PackageType.lifetime) return t.plus.lifetime_note;

    final price = PlusPlanOption.priceText(plan);
    return hasFreeTrial(plan)
        ? t.plus.trial_note(price: price)
        : t.plus.renew_note(price: price);
  }

  Widget _buildPurchaseButton({required bool isLoading}) {
    final plan = _selectedPlan ?? _placeholderPlans[1];

    final label = plan.packageType == PackageType.lifetime
        ? t.plus.buy_lifetime
        : hasFreeTrial(plan)
        ? t.plus.start_trial
        : t.plus.subscribe;

    return PersistentFooterButton(
      child: FilledButton.icon(
        style: getBigButtonStyle(context).merge(
          FilledButton.styleFrom(
            backgroundColor: AppColors.of(context).plusStart,
            foregroundColor: AppColors.of(context).onPlus,
          ),
        ),
        onPressed: _isBusy || isLoading ? null : _purchase,
        icon: _isBusy
            ? const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.auto_awesome_rounded),
        label: Text(label),
      ),
    );
  }

  Widget _buildActivePlan() {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    final plan = plus.activePlan;
    final managementUrl = plus.managementUrl;
    final expiration = DateTime.tryParse(plan?.expirationDate ?? '');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Row(
          spacing: 10,
          children: [
            Icon(Icons.verified_rounded, color: colors.onPlus),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    plan != null
                        ? t.plus.active.your_plan(
                            plan: planName(plan.productIdentifier),
                          )
                        : t.plus.active.title,
                    style: textTheme.titleSmall!.copyWith(
                      color: colors.onPlus,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (expiration != null)
                    Text(
                      (plan!.willRenew
                          ? t.plus.active.renews_on
                          : t.plus.active.ends_on)(
                        date: DateFormat.yMMMd().format(expiration.toLocal()),
                      ),
                      style: textTheme.bodySmall!.copyWith(
                        color: colors.onPlus.withValues(alpha: 0.8),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        if (managementUrl != null && expiration != null)
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: colors.onPlus,
              foregroundColor: colors.plusStart,
            ),
            icon: const Icon(Icons.open_in_new_rounded),
            label: Text(t.plus.active.manage),
            onPressed: () => openExternalURL(context, managementUrl),
          ),
      ],
    );
  }

  Widget _buildPlusId(String plusId) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text(
          t.plus.active.plus_id,
          style: Theme.of(context).textTheme.titleSmall!
              .copyWith(fontWeight: FontWeight.w700),
        ),
        Text(
          t.plus.welcome.plus_id_descr,
          style: Theme.of(context).textTheme.bodySmall!
              .copyWith(color: AppColors.of(context).textHint),
        ),
        PlusIdField(plusId: plusId),
      ],
    );
  }

  Widget _buildIncluded() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Text(
          t.plus.active.included,
          style: Theme.of(context).textTheme.titleSmall!
              .copyWith(fontWeight: FontWeight.w700),
        ),
        const PlusBenefits(),
      ],
    );
  }
}

/// Shown with a skeleton while the real plans load
final _placeholderPlans = [
  for (final (type, id, price) in [
    (PackageType.monthly, 'plus:monthly', 1.0),
    (PackageType.annual, 'plus:yearly', 10.0),
    (PackageType.lifetime, 'plus_lifetime', 20.0),
  ])
    Package(
      type.name,
      type,
      StoreProduct(id, '', '', price, '0,00 €', 'EUR'),
      const PresentedOfferingContext('default', null, null),
    ),
];

/// Whether the user can start a free trial with this plan
bool hasFreeTrial(Package plan) =>
    plan.storeProduct.defaultOption?.freePhase != null;

/// Name of the plan of a product of the `plus` entitlement
String planName(String productId) {
  if (productId.contains('lifetime')) return t.plus.plans.lifetime;
  if (productId.contains('year')) return t.plus.plans.yearly;
  return t.plus.plans.monthly;
}

class _PlusHeader extends StatelessWidget {
  const _PlusHeader({required this.description, this.footer});

  final String description;

  /// Shown under the description, like the current plan
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: colors.plusGradient,
        borderRadius: BorderRadius.circular(24),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned(
              right: -36,
              top: -28,
              child: Icon(
                Icons.auto_awesome_rounded,
                size: 100,
                color: colors.plusAccent.withValues(alpha: 0.25),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  const PlusWordmark(large: true, onGradient: true),
                  Text(
                    description,
                    style: textTheme.bodyMedium!.copyWith(
                      color: colors.onPlus.withValues(alpha: 0.92),
                    ),
                  ),
                  if (footer != null) ...[const SizedBox(height: 8), footer!],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
