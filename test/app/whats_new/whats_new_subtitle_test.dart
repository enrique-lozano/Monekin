import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monekin/core/presentation/widgets/html_text.dart';
import 'package:monekin/i18n/generated/translations.g.dart';

void main() {
  for (final locale in AppLocale.values) {
    testWidgets('page subtitle renders its link in ${locale.languageTag}', (
      tester,
    ) async {
      final text = (await tester.runAsync(locale.build))!
          .whats_new
          .page_subtitle;

      await tester.pumpWidget(
        MaterialApp(
          home: HTMLText(htmlString: text, tags: const {'a': TextStyle()}),
        ),
      );

      final rendered = tester
          .widget<RichText>(find.byType(RichText).first)
          .text
          .toPlainText();

      expect(rendered, isNot(contains('<')));
      expect(rendered, contains('GitHub'));
    });
  }
}
