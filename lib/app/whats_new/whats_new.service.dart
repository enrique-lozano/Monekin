import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:monekin/app/whats_new/whats_new_notes.dart';
import 'package:monekin/app/whats_new/whats_new_sheet.dart';
import 'package:monekin/core/database/services/app-data/app_data_service.dart';
import 'package:monekin/core/utils/unique_app_widgets_keys.dart';
import 'package:package_info_plus/package_info_plus.dart';

class WhatsNewService {
  WhatsNewService._();
  static final WhatsNewService instance = WhatsNewService._();

  static const _releasesApiUrl =
      'https://api.github.com/repos/enrique-lozano/Monekin/releases';

  /// Run the app with `--dart-define=WHATS_NEW_PREVIEW=true` to see the sheet
  /// on every start with sample notes, whatever the version of the app is
  static const _useSampleNotes = bool.fromEnvironment('WHATS_NEW_PREVIEW');

  static const _sampleNotesBody = '''
## ✨ New features

- Add pull-to-refresh and desktop refresh controls to the dashboard _(PR #1, by @user)_.
- Allow editing category types safely _(PR #2, by @user)_.
- Buy and sell securities from the transaction form _(PR #3, by @user)_.
''';

  /// The latest releases of the app with their highlights, newest first.
  /// Releases without new features are skipped. `null` if they can't be
  /// fetched (e.g. no connection).
  Future<List<WhatsNewNotes>?> fetchReleases() async {
    if (_useSampleNotes) {
      final currentVersion = (await PackageInfo.fromPlatform()).version;

      return [
        ?WhatsNewNotes.parse(
          _sampleNotesBody,
          version: currentVersion,
          date: DateTime.now(),
        ),
      ];
    }

    try {
      final response = await http
          .get(Uri.parse('$_releasesApiUrl?per_page=20'))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return null;

      return [
        for (final release in jsonDecode(response.body) as List)
          ?WhatsNewNotes.parse(
            release['body'] as String? ?? '',
            version: (release['tag_name'] as String).replaceFirst('v', ''),
            date: DateTime.tryParse(release['published_at'] as String? ?? ''),
          ),
      ];
    } catch (_) {
      return null;
    }
  }

  /// The highlights of the running version, if its release has any
  Future<WhatsNewNotes?> loadNotes() async {
    final currentVersion = (await PackageInfo.fromPlatform()).version;
    final releases = await fetchReleases();

    return releases?.where((r) => r.version == currentVersion).firstOrNull;
  }

  /// Saves the running version as seen, so fresh installs don't see the
  /// highlights of the version they start with
  Future<void> markCurrentVersionAsSeen() async {
    await AppDataService.instance.setItem(
      AppDataKey.lastVersionSeen,
      (await PackageInfo.fromPlatform()).version,
    );
  }

  /// Saves the running version as seen. Returns `true` if it is the first run of
  /// a new minor version, so the notes should be shown.
  Future<bool> _updateLastVersionSeen() async {
    final currentVersion = (await PackageInfo.fromPlatform()).version;
    final lastSeen = appStateData[AppDataKey.lastVersionSeen];

    if (lastSeen == currentVersion) return false;

    // Saved before showing the sheet: it won't come back if the app is closed
    await markCurrentVersionAsSeen();

    return isNewMinorVersion(lastSeen, currentVersion);
  }

  /// Shows the sheet only once, the first time that a new minor version runs.
  Future<void> showIfNeeded() async {
    final isFirstRunOfMinor = await _updateLastVersionSeen();

    if (!isFirstRunOfMinor && !_useSampleNotes) return;

    final notes = await loadNotes();
    final context = rootNavigatorKey.currentContext;

    if (notes == null || context == null || !context.mounted) return;

    await showWhatsNewSheet(context, notes);
  }
}
