import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monekin/core/routes/handle_will_pop_scope.dart';
import 'package:monekin/core/routes/route_utils.dart';
import 'package:monekin/core/utils/unique_app_widgets_keys.dart';

void main() {
  late List<bool> handlesBack;

  setUp(() => handlesBack = []);

  Future<void> pumpApp(WidgetTester tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
          handlesBack.add(call.arguments as bool);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

    // Same structure as the app: a root navigator for dialogs and drawers
    // with a nested navigator for the pages
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: rootNavigatorKey,
        onNavigationNotification: RouteUtils.onNavigationNotification,
        home: HandleWillPopScope(
          child: Navigator(
            key: navigatorKey,
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('Home')),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Opens a page, then opens and closes a dialog of the root navigator, as
  /// the "Plus ID" dialog does after buying Plus
  Future<void> openPageAndUseDialog(WidgetTester tester) async {
    RouteUtils.pushRoute(const Scaffold(body: Text('Page'))).ignore();
    await tester.pumpAndSettle();

    showDialog<void>(
      context: navigatorKey.currentContext!,
      useRootNavigator: true,
      builder: (_) => const AlertDialog(title: Text('Dialog')),
    ).ignore();
    await tester.pumpAndSettle();

    rootNavigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
  }

  testWidgets('the platform is told the app handles back after a root dialog', (
    tester,
  ) async {
    await pumpApp(tester);
    await openPageAndUseDialog(tester);

    expect(navigatorKey.currentState!.canPop(), isTrue);
    expect(handlesBack.last, isTrue);
  });

  testWidgets('the platform is told the app does not handle back at home', (
    tester,
  ) async {
    await pumpApp(tester);
    await openPageAndUseDialog(tester);

    navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();

    expect(handlesBack.last, isFalse);
  });
}
