import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';
import 'package:monekin/app/accounts/details/account_details.dart';
import 'package:monekin/app/budgets/budget_details_page.dart';
import 'package:monekin/app/budgets/budgets_page.dart';
import 'package:monekin/app/plus/plus.page.dart';
import 'package:monekin/core/database/services/account/account_service.dart';
import 'package:monekin/core/database/services/budget/budget_service.dart';
import 'package:monekin/core/database/services/currency/currency_service.dart';
import 'package:monekin/core/database/services/user-setting/private_mode_service.dart';
import 'package:monekin/core/database/services/user-setting/user_setting_service.dart';
import 'package:monekin/core/models/budget/budget.dart';
import 'package:monekin/core/models/budget/target_progress_status.enum.dart';
import 'package:monekin/core/models/budget/target_timeline_status.enum.dart';
import 'package:monekin/core/routes/route_utils.dart';
import 'package:monekin/core/services/home_widgets/account_widget_data.dart';
import 'package:monekin/core/services/home_widgets/budget_widget_data.dart';
import 'package:monekin/core/services/home_widgets/widget_theme_data.dart';
import 'package:monekin/core/services/plus/plus_service.dart';
import 'package:monekin/core/utils/logger.dart';
import 'package:monekin/i18n/generated/translations.g.dart';
import 'package:rxdart/rxdart.dart';

/// Keeps the Android home screen widgets ("Quick add", "This month", "Account
/// balance" and "Budgets progress") in sync with the app, and receives the
/// actions that the widgets trigger.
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
    'AccountBalanceWidgetProvider',
    'BudgetsWidgetProvider',
  ];

  static const _channel = MethodChannel('com.monekin.app/widgets');

  static bool get isSupported => !kIsWeb && Platform.isAndroid;

  // Lives as long as the app (singleton), so it is never cancelled
  // ignore: cancel_subscriptions
  StreamSubscription<void>? _publishSubscription;
  // ignore: cancel_subscriptions, unused_field
  StreamSubscription<void>? _themeSubscription;
  // ignore: cancel_subscriptions, unused_field
  StreamSubscription<void>? _accountsSubscription;
  // ignore: cancel_subscriptions, unused_field
  StreamSubscription<void>? _plusSubscription;
  StreamSubscription<Uri?>? _clicksSubscription;
  bool _initialLaunchHandled = false;
  DateTime? _lastActionAt;
  static const _actionThrottle = Duration(milliseconds: 500);

  /// Emits when the app is resumed, so the values that depend on the current
  /// date (like the days left of a budget) don't stay outdated
  final _resumed = StreamController<void>.broadcast();
  // ignore: unused_field
  AppLifecycleListener? _lifecycleListener;

  /// Starts publishing the data of the widgets. Does nothing outside of Android
  void init() {
    if (!isSupported || _publishSubscription != null) return;

    final settings = UserSettingService.instance;

    _lifecycleListener = AppLifecycleListener(
      onResume: () => _resumed.add(null),
    );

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

    _accountsSubscription = _getAccountsData()
        .debounceTime(const Duration(milliseconds: 500))
        .asyncMap(_publishAccounts)
        .listen(
          null,
          onError: (Object e) => Logger.printDebug('Account widgets: $e'),
        );

    _plusSubscription = PlusService.instance.isPlusActiveStream
        .asyncMap(_publishPlus)
        .listen(
          null,
          onError: (Object e) => Logger.printDebug('Plus widgets: $e'),
        );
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
          unawaited(RouteUtils.pushRoute(BudgetDetailsPage(budget: budget)));
        }
      } else if (uri.host == 'account' && uri.pathSegments.isNotEmpty) {
        final account = await AccountService.instance
            .getAccountById(uri.pathSegments.first)
            .first;

        if (account != null) {
          unawaited(
            RouteUtils.pushRoute(
              AccountDetailsPage(account: account, accountIconHeroTag: null),
            ),
          );
        }
      } else if (uri.host == 'budgets') {
        unawaited(RouteUtils.pushRoute(const BudgetsPage()));
      } else if (uri.host == 'plus') {
        unawaited(PlusPage.open());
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
    return Rx.combineLatest4(
      BudgetServive.instance.getBudgets(),
      CurrencyService.instance.ensureAndGetPreferredCurrency(),
      PrivateModeService.instance.privateModeStream,
      Rx.merge([
        _resumed.stream,
        Stream<void>.periodic(const Duration(hours: 1)),
      ]).startWith(null),
      (budgets, currency, isPrivate, _) => (budgets, currency, isPrivate),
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
              days: _daysLabel(budget),
              status: TargetProgressStatus.fromPercentages(
                budget.targetAmount == 0
                    ? 0
                    : spentValues[i] / budget.targetAmount,
                budget.todayPercent / 100,
                budget.timelineStatus,
                isTargetLimit: true,
              ),
            ),
          );
        }

        return (result, isPrivate);
      });
    });
  }

  String _daysLabel(Budget budget) {
    final texts = t.budgets;

    return switch (budget.timelineStatus) {
      TargetTimelineStatus.active =>
        '${budget.daysToTheEnd} ${texts.days_left}',
      TargetTimelineStatus.past =>
        '${budget.daysToTheEnd.abs()} ${texts.since_expiration}',
      TargetTimelineStatus.future =>
        '${budget.daysToTheStart} ${texts.days_to_start}',
    };
  }

  Stream<List<AccountWidgetData>> _getAccountsData() {
    return Rx.combineLatest2(
      AccountService.instance.getAccounts(),
      PrivateModeService.instance.privateModeStream,
      (accounts, isPrivate) => (accounts, isPrivate),
    ).switchMap((data) {
      final (accounts, isPrivate) = data;

      if (accounts.isEmpty) {
        return Stream.value(<AccountWidgetData>[]);
      }

      return Rx.combineLatestList(
        accounts.map(
          (a) => AccountService.instance.getAccountMoney(account: a),
        ),
      ).map((balances) {
        return [
          for (var i = 0; i < accounts.length; i++)
            AccountWidgetData.from(
              id: accounts[i].id,
              name: accounts[i].name,
              balance: balances[i],
              currency: accounts[i].currency,
              colorHex: accounts[i].color,
              isPrivateMode: isPrivate,
            ),
        ];
      });
    });
  }

  Future<void> _publishAccounts(List<AccountWidgetData> accounts) async {
    final texts = t.home_widgets;

    // Remove the data of the accounts that no longer exist
    final previousIds = await HomeWidget.getWidgetData<String>('accounts_json');
    for (final old in _decodeIds(previousIds)) {
      if (accounts.any((a) => a.id == old)) continue;

      for (final key in AccountWidgetData(
        id: old,
        name: '',
        balance: '',
        currencyCode: '',
        color: null,
      ).toPrefs().keys) {
        await HomeWidget.saveWidgetData<String>(key, null);
      }
    }

    final entries = <String, Object?>{
      'choose_account_label': texts.choose_account,
      'no_accounts_label': texts.no_accounts,
      'accounts_json': jsonEncode([
        for (final a in accounts) {'id': a.id, 'name': a.name},
      ]),
      for (final a in accounts) ...a.toPrefs(),
    };

    for (final entry in entries.entries) {
      await HomeWidget.saveWidgetData<Object>(entry.key, entry.value);
    }

    await _updateWidgets();
  }

  /// Publishes whether Plus is active, which locks the widgets of Plus features
  Future<void> _publishPlus(bool isPlus) async {
    final texts = t.home_widgets;

    final entries = <String, Object>{
      'plus_active': isPlus,
      'requires_plus_label': texts.requires_plus,
      'unlock_label': texts.unlock,
    };

    for (final entry in entries.entries) {
      await HomeWidget.saveWidgetData<Object>(entry.key, entry.value);
    }

    await _updateWidgets();

    try {
      // Hides the "Plus" ribbon of the previews in the widget picker
      await _channel.invokeMethod<void>('setPlusPreviews', {'isPlus': isPlus});
    } on PlatformException catch (e) {
      Logger.printDebug('Widget previews: $e');
    }
  }

  Future<void> _publish((List<BudgetWidgetData>, bool) data) async {
    final budgets = data.$1;
    final texts = t.home_widgets;

    // Remove the data of the budgets that no longer exist
    final previousIds = await HomeWidget.getWidgetData<String>('budgets_json');
    for (final old in _decodeIds(previousIds)) {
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
      'choose_budgets_label': texts.choose_budgets,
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

  List<String> _decodeIds(String? json) {
    if (json == null) return const [];

    return (jsonDecode(json) as List)
        .map((e) => (e as Map)['id'] as String)
        .toList();
  }
}
