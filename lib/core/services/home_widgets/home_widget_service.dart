import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';
import 'package:monekin/app/budgets/budget_details_page.dart';
import 'package:monekin/core/database/services/budget/budget_service.dart';
import 'package:monekin/core/database/services/currency/currency_service.dart';
import 'package:monekin/core/database/services/user-setting/private_mode_service.dart';
import 'package:monekin/core/database/services/user-setting/user_setting_service.dart';
import 'package:monekin/core/models/budget/budget.dart';
import 'package:monekin/core/services/home_widgets/budget_widget_data.dart';
import 'package:monekin/core/services/home_widgets/widget_theme_data.dart';
import 'package:monekin/core/utils/logger.dart';
import 'package:monekin/core/utils/unique_app_widgets_keys.dart';
import 'package:monekin/i18n/generated/translations.g.dart';
import 'package:rxdart/rxdart.dart';

/// Keeps the Android home screen widgets ("Quick add" and "This month") in sync
/// with the app, and receives the actions that the widgets trigger.
///
/// The widgets are drawn natively, so the app publishes the already formatted
/// data in the shared preferences of the `home_widget` plugin. The widgets
/// are refreshed whenever the app is running and the data changes.
class HomeWidgetService {
  HomeWidgetService._();
  static final HomeWidgetService instance = HomeWidgetService._();

  static const _quickAddUri = 'monekin://quick-add';
  static const _androidPackage = 'com.monekin.app';
  static const _providers = [
    'QuickAddWidgetProvider',
    'ThisMonthWidgetProvider',
  ];

  static bool get isSupported => !kIsWeb && Platform.isAndroid;

  // Lives as long as the app (singleton), so it is never cancelled
  // ignore: cancel_subscriptions
  StreamSubscription<void>? _publishSubscription;
  // ignore: cancel_subscriptions, unused_field
  StreamSubscription<void>? _themeSubscription;
  StreamSubscription<Uri?>? _clicksSubscription;
  bool _initialLaunchHandled = false;
  DateTime? _lastActionAt;
  static const _actionThrottle = Duration(milliseconds: 500);

  /// Starts publishing the data of the widgets. Does nothing outside of Android
  void init() {
    if (!isSupported || _publishSubscription != null) return;

    final settings = UserSettingService.instance;

    _themeSubscription =
        Rx.combineLatest3(
              settings.getSettingFromDB(SettingKey.accentColor),
              settings.getSettingFromDB(SettingKey.themeMode),
              settings.getSettingFromDB(SettingKey.amoledMode),
              (accent, themeMode, amoled) => WidgetThemeData.toPrefs(
                accentColor: accent ?? 'auto',
                themeMode: themeMode ?? 'system',
                amoledMode: amoled == '1',
              ),
            )
            .debounceTime(const Duration(milliseconds: 500))
            .asyncMap((prefs) async {
              for (final entry in prefs.entries) {
                await HomeWidget.saveWidgetData<int>(entry.key, entry.value);
              }

              await _updateWidgets();
            })
            .listen(
              null,
              onError: (Object e) => Logger.printDebug('Widgets theme: $e'),
            );

    _publishSubscription = _getBudgetsData()
        .debounceTime(const Duration(milliseconds: 500))
        .asyncMap(_publish)
        .listen(null, onError: (Object e) => Logger.printDebug('Widgets: $e'));
  }

  /// Handles the taps on the widgets, including the one that launched the app.
  /// [onQuickAdd] is called when the "Quick add" widget is tapped
  void listenToActions({required VoidCallback onQuickAdd}) {
    if (!isSupported) return;

    Future<void> handle(Uri? uri) async {
      if (uri == null) return;

      // A single tap can be delivered twice (e.g. by the launch intent and by
      // the stream), which would open the same screen twice
      final now = DateTime.now();
      final last = _lastActionAt;
      _lastActionAt = now;
      if (last != null && now.difference(last) < _actionThrottle) return;

      if (uri.toString() == _quickAddUri) {
        onQuickAdd();
      } else if (uri.host == 'budget' && uri.pathSegments.isNotEmpty) {
        final budget = await BudgetServive.instance
            .getBudgetById(uri.pathSegments.first)
            .first;

        if (budget != null) {
          // No transition: the dashboard shouldn't flash before the budget
          unawaited(
            navigatorKey.currentState?.push(
              PageRouteBuilder<void>(
                transitionDuration: Duration.zero,
                reverseTransitionDuration: Duration.zero,
                pageBuilder: (_, _, _) => BudgetDetailsPage(budget: budget),
              ),
            ),
          );
        }
      }
    }

    unawaited(_clicksSubscription?.cancel());
    _clicksSubscription = HomeWidget.widgetClicked.listen(handle);

    // The tap that launched the app is only handled once
    if (_initialLaunchHandled) return;
    _initialLaunchHandled = true;

    unawaited(HomeWidget.initiallyLaunchedFromHomeWidget().then(handle));
  }

  void stopListeningToActions() {
    unawaited(_clicksSubscription?.cancel());
    _clicksSubscription = null;
  }

  Stream<(List<BudgetWidgetData>, bool)> _getBudgetsData() {
    return Rx.combineLatest3(
      BudgetServive.instance.getBudgets(),
      CurrencyService.instance.ensureAndGetPreferredCurrency(),
      PrivateModeService.instance.privateModeStream,
      (budgets, currency, isPrivate) => (budgets, currency, isPrivate),
    ).switchMap((data) {
      final (budgets, currency, isPrivate) = data;

      if (budgets.isEmpty) {
        return Stream.value((<BudgetWidgetData>[], isPrivate));
      }

      // `currentValue` freezes "now" when subscribed, so transactions added
      // afterwards would be ignored: use the end of the day instead
      final now = DateTime.now();
      final endOfToday = DateTime(now.year, now.month, now.day + 1);

      return Rx.combineLatestList(
        budgets.map((b) => b.getValueOnDate(endOfToday)),
      ).map((spentValues) {
        final result = <BudgetWidgetData>[];

        for (var i = 0; i < budgets.length; i++) {
          final Budget budget = budgets[i];
          final range = budget.currentDateRange;

          result.add(
            BudgetWidgetData.from(
              id: budget.id,
              name: budget.name,
              spent: spentValues[i],
              limitAmount: budget.limitAmount,
              periodStart: range.start,
              periodEnd: range.end,
              currency: currency,
              isPrivateMode: isPrivate,
            ),
          );
        }

        return (result, isPrivate);
      });
    });
  }

  Future<void> _publish((List<BudgetWidgetData>, bool) data) async {
    final budgets = data.$1;
    final texts = t.home_widgets;

    // Remove the data of the budgets that no longer exist
    final previousIds = await HomeWidget.getWidgetData<String>('budgets_json');
    for (final old in _decodeBudgetIds(previousIds)) {
      if (budgets.any((b) => b.id == old)) continue;

      for (final key in BudgetWidgetData(
        id: old,
        name: '',
        spent: '',
        limit: '',
        period: '',
        progress: null,
      ).toPrefs().keys) {
        await HomeWidget.saveWidgetData<String>(key, null);
      }
    }

    final entries = <String, Object?>{
      'quick_add_label': texts.quick_add,
      'open_app_label': texts.open_app,
      'choose_budget_label': texts.choose_budget,
      'no_budgets_label': texts.no_budgets,
      'budgets_json': jsonEncode([
        for (final b in budgets) {'id': b.id, 'name': b.name},
      ]),
      for (final b in budgets) ...b.toPrefs(),
    };

    for (final entry in entries.entries) {
      await HomeWidget.saveWidgetData<Object>(entry.key, entry.value);
    }

    await _updateWidgets();
  }

  Future<void> _updateWidgets() async {
    for (final provider in _providers) {
      await HomeWidget.updateWidget(
        qualifiedAndroidName: '$_androidPackage.$provider',
      );
    }
  }

  List<String> _decodeBudgetIds(String? json) {
    if (json == null) return const [];

    return (jsonDecode(json) as List)
        .map((e) => (e as Map)['id'] as String)
        .toList();
  }
}
