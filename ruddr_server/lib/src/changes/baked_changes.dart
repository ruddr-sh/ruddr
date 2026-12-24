import 'dart:io';

import 'package:ruddr_client/baked_changes.dart';

import '../agents/versioned_commands.dart';
import '../chats/chat_marks.dart' show MarkMaker;
import '../generated/protocol.dart';

/// The server's build and its changes, as its install baked them (S90; the
/// changelog, design/changelog/index.html): [path], `config/changes.json`
/// in the server's folder, which `tool/build_bundle.sh` bakes from the
/// checkout's git at the commit it builds, and `tool/install.sh` installs,
/// read as [bakedChangesIn] reads it.
///
/// `buildNumber`, the commits in the build's history, orders builds
/// (S282); a file from before it was baked has none. The server's version is
/// the newest its changes carry (S590). `changes` is
/// `tool/changelog.dart bake --for server`'s output as it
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
      final baked = bakedChangesIn(await file.readAsString());
      return ServerChanges(
        build: baked.build,
        buildNumber: baked.buildNumber,
        version: baked.version,
        changes: [for (final change in baked.changes) _changeOf(change)],
      );
    } on Object catch (error) {
      _log('could not read $path: $error');
      return _none;
    }
  }

  /// What [read] gives, for an app that holds what it was last told by the
  /// mark that came with it, [held] (A461): its mark with it, and none of
  /// its changes while they stand as the app holds them. The server alone
  /// compares, and keeps none of the marks it gave.
  Future<ServerChanges> readFor(String? held) async {
    final now = await read();
    final mark = MarkMaker.digest('$_key changes', now);
    return held == mark
        ? now.copyWith(changes: [], mark: mark, asHeld: true)
        : now.copyWith(mark: mark);
  }

  /// What its marks are made with, its own at each start of the server, so
  /// that none an app kept from an earlier one matches.
  final _key = MarkMaker.newKey();

  /// Ruddr's version as this build names it (S581; changelog.md, *Every
  /// install is a version*): the newest its changes are in, part by part
  /// ([VersionedCommands.compareVersions]), as What's new names a build;
  /// empty for a build whose changes name none, as one from a checkout.
  Future<String> version() async {
    String? newest;
    for (final change in (await read()).changes) {
      final version = change.version;
      if (version == null) continue;
      if (newest == null ||
          VersionedCommands.compareVersions(version, newest) > 0) {
        newest = version;
      }
    }
    return newest ?? '';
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
        only: change['only'] as String?,
        version: change['version'] as String?,
      ),
    _ => throw FormatException('not a change: $change'),
  };
}
