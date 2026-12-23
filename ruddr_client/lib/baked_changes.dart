/// The server's build and its changes, as `tool/build_bundle.sh` bakes them
/// into its bundle's `config/changes.json` (S90):
///
/// ```json
/// {"build": "<commit>", "buildNumber": 812, "changes": [
///   {"file": "20261112192552-S88.md", "unit": "S88", "type": "fix",
///    "text": "Reads …", "commit": "<commit>", "at": "<UTC time>",
///    "only": null, "version": "0.2.0"}
/// ]}
/// ```
///
/// `buildNumber`, the commits in the build's history, orders builds
/// (S282); a file from before it was baked has none. A release's build bakes
/// its releases there instead (S590; changelog.md, *Releases*).
///
/// The one reading of that file: the server's of its own (BakedChanges),
/// and the apps' of the server they carry (S309, S282). So is
/// [newestVersion] of the versions in it, and in the app's own.
library;

import 'dart:convert';

/// The build [json] names; its number, none for a file from before it was
/// baked; its version, the newest its changes carry, none while none does;
/// and its changes, each as the file has it. Throws [FormatException] for
/// anything else.
({String build, int? buildNumber, String? version, List<Object?> changes})
bakedChangesIn(String json) {
  if (jsonDecode(json)
      case {
            'build': final String build,
            'changes': final List<Object?> changes,
          } &&
          final baked) {
    return (
      build: build,
      buildNumber: switch (baked['buildNumber']) {
        final int number => number,
        null => null,
        final other => throw FormatException('not a number: $other'),
      },
      version: newestVersion([
        for (final change in changes)
          if (change case {'version': final String version}) version,
      ]),
      changes: changes,
    );
  }
  throw const FormatException('no build and changes');
}

/// The newest of [versions], as semver orders them, such as `0.10.0` after
/// `0.9.2`; null with none. An install's on the way to a release, as
/// `1.1.0-14`, comes before that release's, `1.1.0`, and after the installs
/// counted before it, as `1.1.0-4` (S590).
String? newestVersion(Iterable<String> versions) => versions.fold(
  null,
  (newest, version) => newest == null || _compareVersions(version, newest) > 0
      ? version
      : newest,
);

/// [a] against [b], part by part, a part that isn't a number read as 0; and
/// with every part alike, the one with no count of installs after it last.
int _compareVersions(String a, String b) {
  (List<int>, int?) read(String version) {
    final [numbers, ...count] = version.split('-');
    return (
      [for (final part in numbers.split('.')) int.tryParse(part) ?? 0],
      count.isEmpty ? null : int.tryParse(count.first) ?? 0,
    );
  }

  final ((x, counted), (y, against)) = (read(a), read(b));
  for (var i = 0; i < x.length && i < y.length; i++) {
    if (x[i] != y[i]) return x[i].compareTo(y[i]);
  }
  if (x.length != y.length) return x.length.compareTo(y.length);
  return switch ((counted, against)) {
    (null, null) => 0,
    (null, _) => 1,
    (_, null) => -1,
    (final own?, final other?) => own.compareTo(other),
  };
}
