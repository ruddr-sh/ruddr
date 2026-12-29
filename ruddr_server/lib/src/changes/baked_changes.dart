import 'dart:io';

import 'package:ruddr_client/baked_changes.dart';

import '../agents/versioned_commands.dart';
import '../chats/chat_marks.dart' show MarkMaker;
import '../decisions/ref_follow.dart';
import '../file_watch.dart';
import '../generated/protocol.dart';
import '../held_read.dart';

/// The changes of a baked file, and its mark as they were read ([fileMark]).
typedef _Baked = ({String at, ServerChanges changes});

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
/// prints it, the newest landing first. Held with its mark as the app asks
/// for it ([readFor]), and read again as an install replaces it (S815).
/// A missing file, as a bundle built without git or a
/// development run from the checkout has, is no build and no changes; one
/// that can't be read is the same, logged.
final class BakedChanges {
  BakedChanges({
    required this.path,
    this.every = const Duration(seconds: 5),
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  /// The baked file.
  final String path;

  /// How often it's looked at where no watch can start on its folder.
  final Duration every;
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
    final now = (await _held.now).changes;
    return held == now.mark ? now.copyWith(changes: [], asHeld: true) : now;
  }

  /// The changes with their mark, as the file last held them.
  late final _held = HeldRead<_Baked>(
    follow: (moved) => RefFollow.file(
      path: path,
      every: every,
      moved: moved,
      // An install swaps the folder it's in whole.
      comes: true,
      failed: (error) => _log(
        'could not watch $path (${error.runtimeType}): it is looked at every '
        '${every.inSeconds} s',
      ),
    ),
    read: () async {
      final at = await fileMark(path);
      if (_last case final last? when last.at == at) return last;
      final now = await read();
      return _last = (
        at: at,
        changes: now.copyWith(mark: MarkMaker.digest('$_key changes', now)),
      );
    },
  );
  _Baked? _last;

  /// Follows the file no more.
  Future<void> close() => _held.close();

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
