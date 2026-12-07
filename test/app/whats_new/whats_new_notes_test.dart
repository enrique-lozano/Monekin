import 'package:flutter_test/flutter_test.dart';
import 'package:monekin/app/whats_new/whats_new_notes.dart';

void main() {
  group('WhatsNewNotes.fromReleaseBody', () {
    const body = '''
## ✨ New features

- Add pull-to-refresh to the dashboard _(PR #584, by @enrique-lozano)_.
- Bump slang\\_build\\_runner _(PR #502, by @[dependabot[bot]](https://github.com/apps/dependabot))_.

## 🐛 Bug Fixes

- Fix something _(PR #582, by @enrique-lozano)_.
''';

    test('keeps only the cleaned bullets of the new features section', () {
      final notes = WhatsNewNotes.fromReleaseBody(body, version: '10.4.0')!;

      expect(notes.version, '10.4.0');
      expect(notes.highlights, [
        'Add pull-to-refresh to the dashboard',
        'Bump slang_build_runner',
      ]);
    });

    test('supports windows line endings', () {
      final notes = WhatsNewNotes.fromReleaseBody(
        body.replaceAll('\n', '\r\n'),
        version: '10.4.0',
      )!;

      expect(notes.highlights, hasLength(2));
    });

    test('returns null without new features', () {
      expect(
        WhatsNewNotes.fromReleaseBody(
          '## 🐛 Bug Fixes\n\n- A',
          version: '10.4.0',
        ),
        isNull,
      );
      expect(WhatsNewNotes.fromReleaseBody('', version: '10.4.0'), isNull);
    });
  });

  group('WhatsNewNotes.fromReleasesJson', () {
    const releases = '''
[
  {"tag_name": "v10.4.0", "published_at": "2026-12-01T10:00:00Z", "body": "## ✨ New features\\n\\n- Feature A _(PR #1, by @a)_.\\n\\n## 🐛 Bug Fixes\\n\\n- Fix _(PR #2, by @a)_."},
  {"tag_name": "v10.3.1", "published_at": "2026-11-20T10:00:00Z", "body": "## 🐛 Bug Fixes\\n\\n- Only a fix _(PR #3, by @a)_."},
  {"tag_name": "v10.3.0-beta", "prerelease": true, "published_at": "2026-11-10T10:00:00Z", "body": "## ✨ New features\\n\\n- Beta only _(PR #4, by @a)_."},
  {"tag_name": "v10.2.0", "published_at": null, "body": null},
  {"tag_name": "v10.1.0", "published_at": "2026-10-01T10:00:00Z", "body": "## ✨ New features\\n\\n- Feature B _(PR #5, by @a)_."}
]
''';

    test('keeps only the releases with new features, newest first', () {
      final notes = WhatsNewNotes.fromReleasesJson(releases);

      expect(notes.map((n) => n.version), ['10.4.0', '10.1.0']);
      expect(notes.first.highlights, ['Feature A']);
    });

    test('a release with only bug fixes gives no notes', () {
      final notes = WhatsNewNotes.fromReleasesJson(releases);

      expect(notes.where((n) => n.version == '10.3.1'), isEmpty);
    });

    test('reads the publication date', () {
      final notes = WhatsNewNotes.fromReleasesJson(releases);

      expect(notes.first.date, DateTime.utc(2026, 12, 1, 10));
    });

    test('an empty response gives no notes', () {
      expect(WhatsNewNotes.fromReleasesJson('[]'), isEmpty);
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
}
