import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monekin/app/whats_new/whats_new_notes.dart';
import 'package:monekin/app/whats_new/whats_new_sheet.dart';
import 'package:monekin/core/database/services/app-data/app_data_service.dart';
import 'package:monekin/core/utils/unique_app_widgets_keys.dart';
import 'package:package_info_plus/package_info_plus.dart';

class WhatsNewService {
  WhatsNewService._();
  static final WhatsNewService instance = WhatsNewService._();

  static const _notesAsset = 'assets/whats_new/notes.md';

  /// Run the app with `--dart-define=WHATS_NEW_PREVIEW=true` to see the sheet
  /// on every start with sample notes, whatever the version of the app is
  static const _preview = bool.fromEnvironment('WHATS_NEW_PREVIEW');

  static const _previewBody = '''
## ✨ New features

- Add pull-to-refresh and desktop refresh controls to the dashboard _(PR #1, by @user)_.
- Allow editing category types safely _(PR #2, by @user)_.
- Buy and sell securities from the transaction form _(PR #3, by @user)_.
''';

  /// The notes baked into this build, if they belong to the running version
  Future<WhatsNewNotes?> loadNotes() async {
    final currentVersion = (await PackageInfo.fromPlatform()).version;

    String raw;

    if (_preview) {
      raw = 'version: $currentVersion\n$_previewBody';
    } else {
      try {
        raw = await rootBundle.loadString(_notesAsset);
      } catch (_) {
        return null;
      }
    }

    final notes = WhatsNewNotes.parse(raw);

    return notes?.version == currentVersion ? notes : null;
  }

  /// Saves the running version as seen, so fresh installs don't see the
  /// highlights of the version they start with
  Future<void> markCurrentVersionAsSeen() async {
    await AppDataService.instance.setItem(
      AppDataKey.lastVersionSeen,
      (await PackageInfo.fromPlatform()).version,
    );
  }

  /// Shows the sheet only once, the first time that a new minor version runs.
  Future<void> showIfNeeded() async {
    if (!_preview) {
      final currentVersion = (await PackageInfo.fromPlatform()).version;
      final lastSeen = appStateData[AppDataKey.lastVersionSeen];

      if (lastSeen == currentVersion) return;

      // Saved before showing it: it won't come back if the app is closed
      await markCurrentVersionAsSeen();

      if (!isNewMinorVersion(lastSeen, currentVersion)) return;
    }

    final notes = await loadNotes();
    final context = rootNavigatorKey.currentContext;

    if (notes == null || context == null || !context.mounted) return;

    await showWhatsNewSheet(context, notes);
  }
}
