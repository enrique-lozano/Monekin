import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monekin/core/presentation/widgets/dashboard_message_card.dart';
import 'package:monekin/core/presentation/widgets/inline_info_card.dart';

void main() {
  Widget buildCard({bool disableAnimations = false}) {
    return MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: const Scaffold(
          body: DashboardMessageCard(
            mode: InlineInfoCardMode.warn,
            icon: Icons.shield_moon_rounded,
            title: 'Title',
            message: 'Message',
            actions: [TextButton(onPressed: null, child: Text('Action'))],
          ),
        ),
      ),
    );
  }

  testWidgets('shows its content and keeps animating', (tester) async {
    await tester.pumpWidget(buildCard());

    expect(find.text('Title'), findsOneWidget);
    expect(find.text('Message'), findsOneWidget);
    expect(find.text('Action'), findsOneWidget);

    // The animation never finishes, so there is always a frame scheduled
    await tester.pump(const Duration(seconds: 3));
    expect(tester.binding.hasScheduledFrame, isTrue);
  });

  testWidgets('does not animate if the system asks to reduce animations', (
    tester,
  ) async {
    await tester.pumpWidget(buildCard(disableAnimations: true));

    await tester.pumpAndSettle();

    expect(find.text('Title'), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
