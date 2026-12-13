import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monekin/app/whats_new/whats_new_notes.dart';
import 'package:monekin/app/whats_new/whats_new_sheet.dart';
import 'package:monekin/i18n/generated/translations.g.dart';

void main() {
  Widget build(List<String> highlights) {
    return TranslationProvider(
      child: MaterialApp(
        home: Scaffold(
          body: WhatsNewSheet(
            notes: WhatsNewNotes(version: '10.4.0', highlights: highlights),
          ),
        ),
      ),
    );
  }

  testWidgets('shows the title and the highlights', (tester) async {
    await tester.pumpWidget(build(['First', 'Second']));

    expect(find.text('New update'), findsOneWidget);
    expect(find.text('Version 10.4.0'), findsOneWidget);
    expect(find.text('First'), findsOneWidget);
    expect(find.text('Second'), findsOneWidget);
    expect(find.text('…and more'), findsNothing);
  });

  testWidgets('caps the highlights at 5', (tester) async {
    await tester.pumpWidget(build([for (var i = 1; i <= 7; i++) 'Item $i']));

    expect(find.text('Item 5'), findsOneWidget);
    expect(find.text('Item 6'), findsNothing);
    expect(find.text('…and more'), findsOneWidget);
  });
}
