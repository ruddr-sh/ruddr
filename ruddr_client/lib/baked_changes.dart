/// The server's build and its changes, as `tool/build_bundle.sh` bakes them
/// into its bundle's `config/changes.json` (S90):
///
/// ```json
/// {"build": "<commit>", "changes": [
///   {"file": "20261112192552-S88.md", "unit": "S88", "type": "fix",
///    "text": "Reads …", "commit": "<commit>", "at": "<UTC time>",
///    "only": null, "version": "0.2.0"}
/// ]}
/// ```
///
/// The one reading of that file: the server's of its own (BakedChanges),
/// and the Mac app's of the server it carries (S309).
library;

import 'dart:convert';

/// The build [json] names, and its changes, each as the file has it.
/// Throws [FormatException] for anything else.
({String build, List<Object?> changes}) bakedChangesIn(String json) {
  if (jsonDecode(json) case {
    'build': final String build,
    'changes': final List<Object?> changes,
  }) {
    return (build: build, changes: changes);
  }
  throw const FormatException('no build and changes');
}
