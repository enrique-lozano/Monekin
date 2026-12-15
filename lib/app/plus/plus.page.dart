import 'dart:async';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monekin/app/layout/page_framework.dart';
import 'package:monekin/app/plus/widgets/plus_comparison.dart';
import 'package:monekin/app/plus/widgets/plus_plan_option.dart';
import 'package:monekin/core/extensions/padding.extension.dart';
import 'package:monekin/core/presentation/app_colors.dart';
import 'package:monekin/core/presentation/helpers/snackbar.dart';
import 'package:monekin/core/presentation/styles/button_styles.dart';
import 'package:monekin/core/presentation/widgets/confirm_dialog.dart';
import 'package:monekin/core/presentation/widgets/inline_info_card.dart';
import 'package:monekin/core/routes/route_utils.dart';
import 'package:monekin/core/services/plus/plus_service.dart';
import 'package:monekin/core/utils/open_external_url.dart';
import 'package:monekin/i18n/generated/translations.g.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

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
        SelectableText(
          plusId,
          style: Theme.of(context).textTheme.bodyMedium!
              .copyWith(fontFamily: 'monospace', fontWeight: FontWeight.w600),
        ),
        TextButton.icon(
          icon: const Icon(Icons.copy_rounded),
          label: Text(t.plus.welcome.copy_plus_id),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: plusId));
            MonekinSnackbar.success(SnackbarParams(t.plus.welcome.copied));
          },
        ),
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
              title: t.plus.title,
              persistentFooterButtons: showPlans && plansSnapshot.hasData
                  ? [_buildPurchaseButton()]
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
                        const _PlusHeader(),
                        if (plus.isFreeOnThisPlatform)
                          InlineInfoCard(
                            text: t.plus.free_on_windows,
                            mode: InlineInfoCardMode.info,
                          )
                        else if (isActive)
                          _buildActivePlan()
                        else ...[
                          const PlusComparison(),
                          if (!_canPurchase)
                            InlineInfoCard(
                              text: t.plus.not_available,
                              mode: InlineInfoCardMode.info,
                            )
                          else
                            _buildPlans(plansSnapshot),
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

    if (!snapshot.hasData) {
      return const Center(child: CircularProgressIndicator());
    }

    final plans = snapshot.data!;
    final monthly = plans
        .where((p) => p.packageType == PackageType.monthly)
        .firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        for (final plan in plans)
          PlusPlanOption(
            plan: plan,
            monthlyPlan: monthly,
            isSelected: plan == _selectedPlan,
            onTap: _isBusy ? null : () => setState(() => _selectedPlan = plan),
          ),
        const SizedBox(height: 4),
        Text(
          _purchaseNote(_selectedPlan!),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall!
              .copyWith(color: AppColors.of(context).textHint),
        ),
        TextButton(
          onPressed: _isBusy ? null : _restore,
          child: Text(t.plus.restore),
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

  Widget _buildPurchaseButton() {
    final plan = _selectedPlan!;

    final label = plan.packageType == PackageType.lifetime
        ? t.plus.buy_lifetime
        : hasFreeTrial(plan)
        ? t.plus.start_trial
        : t.plus.subscribe;

    return FilledButton.icon(
      style: getBigButtonStyle(context).merge(
        FilledButton.styleFrom(
          backgroundColor: AppColors.of(context).plusEnd,
          foregroundColor: Colors.white,
        ),
      ),
      onPressed: _isBusy ? null : _purchase,
      icon: _isBusy
          ? const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.auto_awesome_rounded),
      label: Text(label),
    );
  }

  Widget _buildActivePlan() {
    final plan = plus.activePlan;
    final managementUrl = plus.managementUrl;
    final expiration = DateTime.tryParse(plan?.expirationDate ?? '');

    return Card.outlined(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Text(
              t.plus.active.title,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (plan != null)
              Text(t.plus.active.plan(plan: planName(plan.productIdentifier))),
            if (expiration != null)
              Text(
                (plan!.willRenew
                    ? t.plus.active.renews_on
                    : t.plus.active.ends_on)(
                  date: DateFormat.yMMMd().format(expiration.toLocal()),
                ),
                style: TextStyle(color: AppColors.of(context).textHint),
              ),
            if (managementUrl != null && expiration != null) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.open_in_new_rounded),
                label: Text(t.plus.active.manage),
                onPressed: () => openExternalURL(context, managementUrl),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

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
  const _PlusHeader();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: colors.plusGradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Icon(
              Icons.auto_awesome_rounded,
              color: colors.plusAccent,
              size: 32,
            ),
            Text(
              t.plus.title,
              style: textTheme.headlineSmall!.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              t.plus.header_descr,
              style: textTheme.bodyMedium!.copyWith(
                color: Colors.white.withValues(alpha: 0.9),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
