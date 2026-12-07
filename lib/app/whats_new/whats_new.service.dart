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

  Future<String> getRunningVersion() async {
    return (await PackageInfo.fromPlatform()).version;
  }

  /// The notes of the latest releases of the app, newest first. Releases
  /// without new features are not included. `null` if they can't be fetched
  /// (e.g. no connection).
  Future<List<WhatsNewNotes>?> fetchReleases() async {
    if (_useSampleNotes) {
      return [
        ?WhatsNewNotes.fromReleaseBody(
          _sampleNotesBody,
          version: await getRunningVersion(),
          date: DateTime.now(),
        ),
      ];
    }

    try {
      final response = await http
          .get(Uri.parse('$_releasesApiUrl?per_page=20'))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return null;

      return WhatsNewNotes.fromReleasesJson(response.body);
    } catch (_) {
      return null;
    }
  }

  /// The notes of a version. `null` if they can't be fetched or if that
  /// release has no new features.
  Future<WhatsNewNotes?> fetchNotesOf(String version) async {
    final releases = await fetchReleases();

    return releases?.where((r) => r.version == version).firstOrNull;
  }

  Future<void> markVersionAsSeen(String version) async {
    await AppDataService.instance.setItem(AppDataKey.lastVersionSeen, version);
  }

  /// Fresh installs have nothing to catch up on, so they start with the running
  /// version as seen
  Future<void> markRunningVersionAsSeen() async {
    await markVersionAsSeen(await getRunningVersion());
  }

  /// Shows the notes of the running version the first time that a new minor
  /// version runs. Patch updates, and releases without new features, show
  /// nothing.
  Future<void> showSheetIfNewMinorVersion() async {
    final runningVersion = await getRunningVersion();
    final lastSeenVersion = _useSampleNotes
        ? null
        : appStateData[AppDataKey.lastVersionSeen];

    if (lastSeenVersion == runningVersion) return;

    // Saved before fetching the notes, so the sheet is never shown twice
    await markVersionAsSeen(runningVersion);

    if (!isNewMinorVersion(lastSeenVersion, runningVersion)) return;

    final notes = await fetchNotesOf(runningVersion);
    final context = rootNavigatorKey.currentContext;

    if (notes == null || context == null || !context.mounted) return;

    await showWhatsNewSheet(context, notes);
  }
}
