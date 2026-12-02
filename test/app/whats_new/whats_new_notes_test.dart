import 'package:flutter_test/flutter_test.dart';
import 'package:monekin/app/whats_new/whats_new_notes.dart';

void main() {
  group('WhatsNewNotes.parse', () {
    const body = '''
version: 10.4.0
## ✨ New features

- Add pull-to-refresh to the dashboard _(PR #584, by @enrique-lozano)_.
- Bump slang\\_build\\_runner _(PR #502, by @[dependabot[bot]](https://github.com/apps/dependabot))_.

## 🐛 Bug Fixes

- Fix something _(PR #582, by @enrique-lozano)_.
''';

    test('keeps only the cleaned bullets of the new features section', () {
      final notes = WhatsNewNotes.parse(body)!;

      expect(notes.version, '10.4.0');
      expect(notes.highlights, [
        'Add pull-to-refresh to the dashboard',
        'Bump slang_build_runner',
      ]);
    });

    test('supports windows line endings', () {
      final notes = WhatsNewNotes.parse(body.replaceAll('\n', '\r\n'))!;

      expect(notes.highlights, hasLength(2));
    });

    test('returns null without version or without new features', () {
      expect(
        WhatsNewNotes.parse('## ✨ New features\n\n- A _(PR #1, by @a)_.'),
        isNull,
      );
      expect(WhatsNewNotes.parse('version: 10.4.0\n'), isNull);
      expect(
        WhatsNewNotes.parse('version: 10.4.0\n## 🐛 Bug Fixes\n\n- A'),
        isNull,
      );
    });
  });

  group('isNewMinorVersion', () {
    test('a user that never saw the notes should see them', () {
      expect(isNewMinorVersion(null, '10.3.0'), isTrue);
    });

    test('only minor and major bumps are new', () {
      expect(isNewMinorVersion('10.3.0', '10.4.0'), isTrue);
      expect(isNewMinorVersion('10.3.2', '11.0.0'), isTrue);
      expect(isNewMinorVersion('10.3.0', '10.6.1'), isTrue);
      expect(isNewMinorVersion('10.3.0', '10.3.1'), isFalse);
      expect(isNewMinorVersion('10.3.0', '10.3.0'), isFalse);
      expect(isNewMinorVersion('10.4.0', '10.3.0'), isFalse);
    });
  });

  test('majorMinorOf', () {
    expect(majorMinorOf('10.4.2'), '10.4');
  });
}
