import 'dart:convert';
import 'dart:io';

import '../generated/protocol.dart';

/// The server's build and its changes, as its install baked them (S90; the
/// changelog, design/changelog/index.html): [path], `config/changes.json`
/// in the server's folder, which `tool/build_bundle.sh` bakes from the
/// checkout's git at the commit it builds, and `tool/install.sh` installs:
///
/// ```json
/// {"build": "<commit>", "changes": [
///   {"file": "20261112192552-S88.md", "unit": "S88", "type": "fix",
///    "text": "Reads …", "commit": "<commit>", "at": "<UTC time>",
///    "only": null, "version": "0.2.0"}
/// ]}
/// ```
///
/// `changes` is `tool/changelog.dart bake --for server`'s output as it
/// prints it, the newest landing first. Read at each call, as the install
/// replaces it whole. A missing file, as a bundle built without git or a
/// development run from the checkout has, is no build and no changes; one
/// that can't be read is the same, logged.
final class BakedChanges {
  BakedChanges({required this.path, void Function(String message)? log})
    : _log = log ?? ((_) {});

  /// The baked file.
  final String path;
  final void Function(String message) _log;

  /// The build and the changes the file holds.
  Future<ServerChanges> read() async {
    final file = File(path);
    if (!await file.exists()) return _none;
    try {
      final baked = jsonDecode(await file.readAsString());
      if (baked case {
        'build': final String build,
        'changes': final List<dynamic> changes,
      }) {
        return ServerChanges(
          build: build,
          changes: [for (final change in changes) _changeOf(change)],
        );
      }
      throw const FormatException('no build and changes');
    } on Object catch (error) {
      _log('could not read $path: $error');
      return _none;
    }
  }

  /// No build and no changes.
  static ServerChanges get _none => ServerChanges(build: '', changes: []);

  /// [change], one entry of the tool's output. Throws [FormatException]
  /// for one that isn't.
  static ServerChange _changeOf(Object? change) => switch (change) {
    {
      'file': final String file,
      'unit': final String unit,
      'type': final String type,
      'text': final String text,
      'commit': final String? commit,
      'at': final String? at,
    } =>
      ServerChange(
        file: file,
        unit: unit,
        type: type,
        text: text,
        commit: commit,
        at: at == null ? null : DateTime.parse(at).toUtc(),
        version: change['version'] as String?,
      ),
    _ => throw FormatException('not a change: $change'),
  };
}
