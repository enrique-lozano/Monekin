import 'dart:convert';

/// The highlights of a release, taken from the notes of its GitHub release.
class WhatsNewNotes {
  const WhatsNewNotes({
    required this.version,
    required this.highlights,
    this.date,
  });

  /// Version these notes belong to (e.g. `10.4.0`)
  final String version;

  final List<String> highlights;

  /// Publication date of the release
  final DateTime? date;

  /// Notes of every release of the response of the GitHub releases API, in the
  /// same order. Pre-releases and releases without new features are skipped.
  static List<WhatsNewNotes> fromReleasesJson(String json) {
    return [
      for (final release in jsonDecode(json) as List)
        if (release['prerelease'] != true)
          ?fromReleaseBody(
            release['body'] as String? ?? '',
            version: (release['tag_name'] as String).replaceFirst(
              RegExp(r'^v'),
              '',
            ),
            date: DateTime.tryParse(release['published_at'] as String? ?? ''),
          ),
    ];
  }

  /// Notes of a release body, keeping only the bullets of its "New features"
  /// section.
  ///
  /// Returns `null` if the release has no new features to highlight.
  static WhatsNewNotes? fromReleaseBody(
    String body, {
    required String version,
    DateTime? date,
  }) {
    final lines = body.split(RegExp(r'\r?\n')).map((l) => l.trim());

    final highlights = <String>[];
    var inFeaturesSection = false;

    for (final line in lines) {
      if (line.startsWith('#')) {
        inFeaturesSection = RegExp(
          r'^##\s.*new features',
          caseSensitive: false,
        ).hasMatch(line);
      } else if (inFeaturesSection && line.startsWith('- ')) {
        final highlight = _cleanBullet(line.substring(2));

        if (highlight.isNotEmpty) highlights.add(highlight);
      }
    }

    if (highlights.isEmpty) return null;

    return WhatsNewNotes(version: version, highlights: highlights, date: date);
  }

  /// Removes the `_(PR #123, by @user)_.` suffix added by Release Drafter and
  /// the markdown escapes of the PR title
  static String _cleanBullet(String bullet) {
    return bullet
        .replaceFirst(RegExp(r'\s*_\(PR #\d+, by .*\)_\.?$'), '')
        .replaceAllMapped(RegExp(r'\\(.)'), (m) => m[1]!)
        .trim();
  }
}

/// Whether the `major.minor` of [current] is greater than the one of
/// [lastSeen]. A `null` [lastSeen] means that the user has never seen the
/// notes, so any version is considered new.
bool isNewMinorVersion(String? lastSeen, String current) {
  if (lastSeen == null) return true;

  final last = _majorMinor(lastSeen);
  final curr = _majorMinor(current);

  if (last == null || curr == null) return false;

  return curr.$1 > last.$1 || (curr.$1 == last.$1 && curr.$2 > last.$2);
}

(int, int)? _majorMinor(String version) {
  final match = RegExp(r'^(\d+)\.(\d+)').firstMatch(version);

  if (match == null) return null;

  return (int.parse(match[1]!), int.parse(match[2]!));
}
