import 'dart:async';

import 'package:bitsdojo_window/bitsdojo_window.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:monekin/app/app_lock/app_lock_gate.dart';
import 'package:monekin/app/layout/page_switcher.dart';
import 'package:monekin/app/layout/widgets/app_navigation_sidebar.dart';
import 'package:monekin/app/layout/window_bar.dart';
import 'package:monekin/app/onboarding/intro.page.dart';
import 'package:monekin/core/database/backup/auto_backup_service.dart';
import 'package:monekin/core/database/services/app-data/app_data_service.dart';
import 'package:monekin/core/database/services/user-setting/app_lock_service.dart';
import 'package:monekin/core/database/services/user-setting/private_mode_service.dart';
import 'package:monekin/core/database/services/user-setting/user_setting_service.dart';
import 'package:monekin/core/database/services/user-setting/utils/get_theme_from_string.dart';
import 'package:monekin/core/presentation/helpers/global_snackbar.dart';
import 'package:monekin/core/presentation/responsive/breakpoints.dart';
import 'package:monekin/core/presentation/theme.dart';
import 'package:monekin/core/routes/content_modal_observer.dart';
import 'package:monekin/core/routes/handle_will_pop_scope.dart';
import 'package:monekin/core/routes/root_navigator_observer.dart';
import 'package:monekin/core/routes/route_utils.dart';
import 'package:monekin/core/services/exchange-rate/auto_exchange_rate_update_service.dart';
import 'package:monekin/core/services/home_widgets/home_widget_service.dart';
import 'package:monekin/core/services/notifications/inactivity_reminder_service.dart';
import 'package:monekin/core/services/notifications/pending_reminders_service.dart';
import 'package:monekin/core/services/plus/plus_service.dart';
import 'package:monekin/core/utils/app_utils.dart';
import 'package:monekin/core/utils/keyboard_intents.dart';
import 'package:monekin/core/utils/logger.dart';
import 'package:monekin/core/utils/scroll_behavior_override.dart';
import 'package:monekin/core/utils/unique_app_widgets_keys.dart';
import 'package:monekin/i18n/generated/translations.g.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await UserSettingService.instance.initializeGlobalStateMap();
  await AppDataService.instance.initializeGlobalStateMap();

  PrivateModeService.instance.setPrivateMode(
    appStateSettings[SettingKey.privateModeAtLaunch] == '1',
  );

  AppLockService.instance.lockIfEnabled();

  // The automatic exchange rates update needs the Plus status to be known
  unawaited(
    PlusService.instance.init().whenComplete(
      AutoExchangeRateUpdateService.instance.start,
    ),
  );

  HomeWidgetService.instance.init();

  PendingRemindersService.instance.start();
  InactivityReminderService.instance.start();

  AutoBackupService.instance.start();

  // Set plural resolver for Turkish
  LocaleSettings.setPluralResolver(
    language: 'tr',
    cardinalResolver:
        (
          n, {
          String? few,
          String? many,
          String? one,
          String? other,
          String? two,
          String? zero,
        }) {
          if (n == 1) return 'one';
          return 'other';
        },
  );

  debugPaintSizeEnabled = false;
  runApp(InitializeApp(key: appStateKey));

  _setupDesktopWindow();
}

/// Configures the desktop window (min size + initial size) once bitsdojo's
/// custom-frame window is ready.
void _setupDesktopWindow() {
  if (kIsWeb || !AppUtils.isDesktop) return;

  doWhenWindowReady(() {
    const initialSize = Size(1280, 720);

    appWindow.minSize = const Size(380, 500);
    appWindow.size = initialSize;
    appWindow.alignment = Alignment.center;
    appWindow.show();
  });
}

// ignore: library_private_types_in_public_api
GlobalKey<_InitializeAppState> appStateKey = GlobalKey();

class InitializeApp extends StatefulWidget {
  const InitializeApp({super.key});

  @override
  State<InitializeApp> createState() => _InitializeAppState();
}

class _InitializeAppState extends State<InitializeApp> {
  void refreshAppState() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // ignore: prefer_const_constructors
    return MonekinAppEntryPoint(key: const ValueKey('App Entry Point'));
  }
}

class MonekinAppEntryPoint extends StatelessWidget {
  const MonekinAppEntryPoint({super.key});

  @override
  Widget build(BuildContext context) {
    Logger.printDebug('------------------ APP ENTRY POINT ------------------');

    _setAppLanguage();

    return TranslationProvider(
      child: MaterialAppContainer(
        amoledMode: appStateSettings[SettingKey.amoledMode]! == '1',
        accentColor: appStateSettings[SettingKey.accentColor]!,
        themeMode: getThemeFromString(appStateSettings[SettingKey.themeMode]!),
      ),
    );
  }

  void _setAppLanguage() {
    final lang = appStateSettings[SettingKey.appLanguage];

    if (lang != null && lang.isNotEmpty) {
      Logger.printDebug(
        'App language found in DB. Setting the locale to `$lang`...',
      );
      LocaleSettings.setLocaleRaw(lang).then((setLocale) {
        if (setLocale.languageTag != lang) {
          Logger.printDebug(
            'Warning: The requested locale `$lang` is not available. Fallback to `${setLocale.languageTag}`.',
          );

          // Set auto as a language:
          UserSettingService.instance
              .setItem(SettingKey.appLanguage, null)
              .then((value) {});
        } else {
          Logger.printDebug('App language set with success');
        }
      });

      return;
    }

    Logger.printDebug(
      'App language not found in DB. Setting the app locale...',
    );

    if (lang != null) {
      // Set auto as a language:
      UserSettingService.instance.setItem(SettingKey.appLanguage, null);
    }

    // Uses locale of the device, fallbacks to base locale. Returns the locale which has been set:
    LocaleSettings.useDeviceLocale()
        .then((setLocale) {
          Logger.printDebug(
            'App language set to device language: ${setLocale.languageTag}',
          );
        })
        .catchError((error) {
          Logger.printDebug(
            'Error setting app language to device language: $error',
          );
        })
        .whenComplete(() {
          // The set locale should be accessible via LocaleSettings.currentLocale
          Logger.printDebug(
            'Current locale: ${LocaleSettings.currentLocale.languageTag}',
          );
        });
  }
}

class MaterialAppContainer extends StatelessWidget {
  const MaterialAppContainer({
    super.key,
    required this.themeMode,
    required this.accentColor,
    required this.amoledMode,
  });

  final ThemeMode themeMode;
  final String accentColor;
  final bool amoledMode;

  SystemUiOverlayStyle getSystemUiOverlayStyle(Brightness brightness) {
    if (brightness == Brightness.light) {
      return SystemUiOverlayStyle(
        statusBarBrightness: Brightness.light,
        systemStatusBarContrastEnforced: false,
        statusBarIconBrightness: Brightness.dark,
        statusBarColor: kIsWeb ? Colors.black : Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      );
    } else {
      return SystemUiOverlayStyle(
        statusBarBrightness: Brightness.dark,
        systemStatusBarContrastEnforced: false,
        statusBarIconBrightness: Brightness.light,
        statusBarColor: kIsWeb ? Colors.black : Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
        systemNavigationBarContrastEnforced: false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Get the language of the Intl in each rebuild of the TranslationProvider:
    Intl.defaultLocale = LocaleSettings.currentLocale.languageTag;

    final introSeen = appStateData[AppDataKey.introSeen] == '1';
    return DynamicColorBuilder(
      builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
        return MaterialApp(
          title: 'Monekin',
          debugShowCheckedModeBanner: false,
          color: Theme.of(context).colorScheme.primary,
          shortcuts: {...WidgetsApp.defaultShortcuts, ...appShortcuts},
          actions: {...WidgetsApp.defaultActions, ...keyboardIntents},
          locale: TranslationProvider.of(context).flutterLocale,
          scrollBehavior: ScrollBehaviorOverride(),
          supportedLocales: AppLocaleUtils.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          scaffoldMessengerKey: snackbarKey,
          theme: getThemeData(
            context,
            isDark: false,
            amoledMode: amoledMode,
            lightDynamic: lightDynamic,
            darkDynamic: darkDynamic,
            accentColor: accentColor,
          ),
          darkTheme: getThemeData(
            context,
            isDark: true,
            amoledMode: amoledMode,
            lightDynamic: lightDynamic,
            darkDynamic: darkDynamic,
            accentColor: accentColor,
          ),
          themeMode: themeMode,
          navigatorKey: rootNavigatorKey,
          onNavigationNotification: RouteUtils.onNavigationNotification,
          navigatorObservers: [MainLayoutNavObserver()],
          builder: (context, child) {
            SystemChrome.setSystemUIOverlayStyle(
              getSystemUiOverlayStyle(Theme.of(context).brightness),
            );

            // Only the app content is locked: the window controls stay usable
            Widget content = AppLockGate(
              child: child ?? const SizedBox.shrink(),
            );

            // The window title bar lives *above* the root navigator, so nothing
            // routed on top of it (side drawers, popovers, dialogs and their
            // scrims) can ever cover the window controls or the drag area.
            if (AppUtils.isDesktop) {
              content = Column(
                children: [
                  WindowBar(key: windowBarKey),
                  Expanded(child: content),
                ],
              );
            }

            return BreakpointProvider(child: content);
          },
          home: HandleWillPopScope(
            child: Builder(
              builder: (context) {
                final mainSide = Stack(
                  children: [
                    InitialPageRouteNavigator(introSeen: introSeen),
                    GlobalSnackbar(key: globalSnackbarKey),
                  ],
                );

                return ColoredBox(
                  color: getWindowBackgroundColor(context),
                  child: Row(
                    children: [
                      if (introSeen)
                        AppNavigationSidebar(key: navigationSidebarKey),
                      Expanded(
                        child: Builder(
                          builder: (context) {
                            if (AppUtils.isDesktop &&
                                !AppUtils.isMobileLayout(context)) {
                              // Square content area, separated from the sidebar
                              // by a thin border instead of a rounded corner.
                              return DecoratedBox(
                                position: DecorationPosition.foreground,
                                decoration: BoxDecoration(
                                  border: Border(
                                    left: BorderSide(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .outlineVariant
                                          .withValues(alpha: 0.5),
                                    ),
                                  ),
                                ),
                                child: mainSide,
                              );
                            }

                            return mainSide;
                          },
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

// Handles onboarding too!
class InitialPageRouteNavigator extends StatelessWidget {
  const InitialPageRouteNavigator({super.key, required this.introSeen});

  final bool introSeen;

  @override
  Widget build(BuildContext context) {
    return HeroControllerScope(
      controller: MaterialApp.createMaterialHeroController(),
      child: Navigator(
        key: navigatorKey,
        observers: [contentModalObserver],
        onGenerateRoute: (settings) => RouteUtils.getPageRouteBuilder(
          introSeen ? PageSwitcher(key: tabsPageKey) : const IntroPage(),
        ),
      ),
    );
  }
}
