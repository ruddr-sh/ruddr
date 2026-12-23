/// How `CHANGELOG.md` heads its versions, for the tools that read them:
/// `changelog.dart`, which writes them, and `wire_check.dart`, which checks
/// against the newest ones (S607). Each has its heading, then the commit it
/// was built from, `<!-- at <commit> -->` (L309), and, for a release, when it
/// was cut, `<!-- released <time> -->` (S590).
library;

/// A version heading of the changelog.
final _headingPattern = RegExp(r'^## (\d+\.\d+\.\d+(?:-\d+)?)\s*$');

/// The line under a version's heading naming the commit it was installed
/// from.
final _installedPattern = RegExp(r'^<!-- at ([0-9a-f]{8}) -->$');

/// The line that makes a version a release.
final _releasedPattern = RegExp(
  r'^<!-- released (\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ) -->$',
);

/// The version [line] heads; null for any other line.
String? versionHeadedBy(String line) =>
    _headingPattern.firstMatch(line)?.group(1);

/// The versions [changelog]'s lines head, the newest first as it lists them,
/// each with what stands under its heading: what comes before the first is
/// none's.
List<ChangelogVersion> versionsIn(Iterable<String> changelog) {
  final versions = <ChangelogVersion>[];
  for (final (index, line) in changelog.indexed) {
    if (versionHeadedBy(line) case final version?) {
      versions.add(ChangelogVersion._(version));
    } else if (versions.isNotEmpty) {
      versions.last._take((number: index + 1, text: line));
    }
  }
  return versions;
}

/// A version of the changelog, an install's or a release's.
class ChangelogVersion {
  ChangelogVersion._(this.version);

  final String version;

  /// The commit it was installed from, or a release was cut from, by its
  /// first 8 characters; null for one that names none.
  String? get at => _at;
  String? _at;

  /// When it was cut, for a release; null for an install's version.
  DateTime? get released => _released;
  DateTime? _released;

  bool get isRelease => released != null;

  /// Every other line under its heading, by its number in the file.
  final others = <({int number, String text})>[];

  /// Takes [line], under its heading: what names its commit, what makes it a
  /// release, or one of its [others].
  void _take(({int number, String text}) line) {
    final text = line.text.trim();
    if (_installedPattern.firstMatch(text) case final named?) {
      _at ??= named.group(1);
    } else if (_releasedPattern.firstMatch(text) case final cut?) {
      _released ??= DateTime.parse(cut.group(1)!);
    } else {
      others.add(line);
    }
  }
}
