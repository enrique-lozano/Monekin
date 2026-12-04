/// The highlights of a release, taken from the notes of its GitHub release.
class WhatsNewNotes {
  const WhatsNewNotes({required this.version, required this.highlights});

  /// Version these notes belong to (e.g. `10.4.0`)
  final String version;

  final List<String> highlights;

  /// Parses the body of a GitHub release, keeping only the bullets of its
  /// "New features" section.
  ///
  /// Returns `null` if there are no highlights.
  static WhatsNewNotes? parse(String body, {required String version}) {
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

    return WhatsNewNotes(version: version, highlights: highlights);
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

/// `major.minor` of a version, to be displayed to the user (e.g. `10.4`)
String majorMinorOf(String version) {
  final parsed = _majorMinor(version);

  return parsed == null ? version : '${parsed.$1}.${parsed.$2}';
}

(int, int)? _majorMinor(String version) {
  final match = RegExp(r'^(\d+)\.(\d+)').firstMatch(version);

  if (match == null) return null;

  return (int.parse(match[1]!), int.parse(match[2]!));
}
