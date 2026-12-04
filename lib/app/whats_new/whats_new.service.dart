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
      'https://api.github.com/repos/enrique-lozano/Monekin/releases/tags';

  /// Run the app with `--dart-define=WHATS_NEW_PREVIEW=true` to see the sheet
  /// on every start with sample notes, whatever the version of the app is
  static const _useSampleNotes = bool.fromEnvironment('WHATS_NEW_PREVIEW');

  static const _sampleNotesBody = '''
## ✨ New features

- Add pull-to-refresh and desktop refresh controls to the dashboard _(PR #1, by @user)_.
- Allow editing category types safely _(PR #2, by @user)_.
- Buy and sell securities from the transaction form _(PR #3, by @user)_.
''';

  /// The highlights of the running version, taken from its GitHub release.
  /// `null` if there are none or they can't be fetched (e.g. no connection).
  Future<WhatsNewNotes?> loadNotes() async {
    final currentVersion = (await PackageInfo.fromPlatform()).version;

    if (_useSampleNotes) {
      return WhatsNewNotes.parse(_sampleNotesBody, version: currentVersion);
    }

    try {
      final response = await http
          .get(Uri.parse('$_releasesApiUrl/v$currentVersion'))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return null;

      final body = jsonDecode(response.body)['body'] as String? ?? '';

      return WhatsNewNotes.parse(body, version: currentVersion);
    } catch (_) {
      return null;
    }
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
