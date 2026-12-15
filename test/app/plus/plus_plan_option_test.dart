import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monekin/app/plus/widgets/plus_plan_option.dart';
import 'package:monekin/core/presentation/app_colors.dart';
import 'package:monekin/i18n/generated/translations.g.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

const _context = PresentedOfferingContext('default', null, null);

const _freeMonth = PricingPhase(
  Period(PeriodUnit.month, 1, 'P1M'),
  RecurrenceMode.finiteRecurring,
  1,
  Price('Free', 0, 'EUR'),
  OfferPaymentMode.freeTrial,
);

Package _plan(
  PackageType type,
  double price,
  String priceString, {
  bool withTrial = false,
}) {
  return Package(
    type.name,
    type,
    StoreProduct(
      'plus:${type.name}',
      '',
      '',
      price,
      priceString,
      'EUR',
      defaultOption: withTrial
          ? const SubscriptionOption(
              'free-trial',
              'plus',
              'plus',
              [_freeMonth],
              [],
              false,
              null,
              false,
              null,
              _freeMonth,
              null,
              null,
              null,
            )
          : null,
    ),
    _context,
  );
}

Future<void> _pump(WidgetTester tester, Package plan, {Package? monthly}) {
  return tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(
        extensions: [AppColors.fromColorScheme(const ColorScheme.light())],
      ),
      home: Scaffold(
        body: PlusPlanOption(
          plan: plan,
          monthlyPlan: monthly,
          isSelected: true,
          onTap: () {},
        ),
      ),
    ),
  );
}

void main() {
  setUp(() => LocaleSettings.setLocale(AppLocale.en));

  final monthly = _plan(PackageType.monthly, 1.49, '1,49 €');

  testWidgets('yearly plan shows its price, savings and free month', (
    tester,
  ) async {
    final yearly = _plan(PackageType.annual, 11.99, '11,99 €', withTrial: true);

    await _pump(tester, yearly, monthly: monthly);

    expect(find.text('Yearly'), findsOneWidget);
    expect(find.text('11,99 €/year'), findsOneWidget);
    expect(find.text('Save 33%'), findsOneWidget);
    expect(find.text('1 month free'), findsOneWidget);
  });

  testWidgets('lifetime plan shows a one-time price and no tags', (
    tester,
  ) async {
    final lifetime = _plan(PackageType.lifetime, 24.99, '24,99 €');

    await _pump(tester, lifetime, monthly: monthly);

    expect(find.text('24,99 €, one payment'), findsOneWidget);
    expect(find.textContaining('Save'), findsNothing);
    expect(find.text('1 month free'), findsNothing);
  });
}
