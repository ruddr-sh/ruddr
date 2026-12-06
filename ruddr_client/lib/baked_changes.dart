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
/// (S282); a file from before it was baked has none.
///
/// The one reading of that file: the server's of its own (BakedChanges),
/// and the apps' of the server they carry (S309, S282).
library;

import 'dart:convert';

/// The build [json] names, its number, none for a file from before it was
/// baked, and its changes, each as the file has it. Throws
/// [FormatException] for anything else.
({String build, int? buildNumber, List<Object?> changes}) bakedChangesIn(
  String json,
) {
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
      changes: changes,
    );
  }
  throw const FormatException('no build and changes');
}
