import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:monekin/core/routes/route_utils.dart';
import 'package:monekin/core/utils/app_utils.dart';
import 'package:monekin/core/utils/unique_app_widgets_keys.dart';

/// Handle when the user presses a back button key on the keyboard/mouse
void _handleKeyBackButton() {
  if (rootNavigatorKey.currentState != null &&
      rootNavigatorKey.currentState!.canPop()) {
    rootNavigatorKey.currentState!.maybePop();
    return;
  }

  RouteUtils.maybePopRoute(navigatorKey.currentContext);
}

Map<Type, Action<Intent>> keyboardIntents = {
  GoBackIntent: CallbackAction<GoBackIntent>(
    onInvoke: (GoBackIntent intent) => _handleKeyBackButton(),
  ),
};

/// Shortcuts applying to the entire app
///
/// Not registered on Android: there the system back button/gesture is already
/// delivered through the framework's pop handling, so also mapping the key
/// would handle a single back gesture twice.
Map<ShortcutActivator, Intent> get appShortcuts {
  if (AppUtils.platform == TargetPlatform.android) return const {};

  return {
    LogicalKeySet(LogicalKeyboardKey.goBack): const GoBackIntent(),
    LogicalKeySet(LogicalKeyboardKey.browserBack): const GoBackIntent(),
  };
}

class GoBackIntent extends Intent {
  const GoBackIntent();
}
