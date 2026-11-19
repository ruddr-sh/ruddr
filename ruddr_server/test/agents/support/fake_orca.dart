import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// A stand-in for Orca's CLI, as `orca worktree list --json` answers:
/// [worktrees], each a folder as Orca names it and its display name, as
/// its linked worktrees, and [mains] as main ones, their repositories' own
/// folders. Written as `orca` in [folder], else in a scratch folder of its
/// own, removed after the test or group that made it. The owner's Orca is
/// never asked. Returns the executable's path.
Future<String> fakeOrca(
  List<({String path, String name})> worktrees, {
  List<({String path, String name})> mains = const [],
  String? folder,
}) async {
  final answer = await _answer(await _folder(folder), worktrees, mains);
  return _script(answer.parent.path, 'exec cat "${answer.path}"');
}

/// A stand-in for Orca's CLI as [fakeOrca] makes it, in a scratch folder,
/// whose every run waits at its gate before it answers, until [OrcaGate.open]
/// lets it through; one left waiting gives up after two minutes.
Future<OrcaGate> gatedOrca(List<({String path, String name})> worktrees) async {
  final folder = await _folder(null);
  final answer = await _answer(folder, worktrees, const []);
  final gate = '$folder/gate';
  final made = await Process.run('mkfifo', [gate]);
  if (made.exitCode != 0) throw StateError('${made.stderr}');
  return OrcaGate._(
    await _script(
      folder,
      'timeout 120 cat "$gate" > /dev/null\nexec cat "${answer.path}"',
    ),
    gate,
  );
}

/// A gated stand-in for Orca's CLI ([gatedOrca]): its path, and its gate.
final class OrcaGate {
  OrcaGate._(this.orca, this._gate);

  final String orca;
  final String _gate;

  /// Lets one run through, once it waits at the gate: a shell's write to
  /// the gate's pipe waits for its reader.
  Future<void> open() async {
    final opened = await Process.run('sh', [
      '-c',
      r'echo go > "$0"',
      _gate,
    ]);
    if (opened.exitCode != 0) throw StateError('${opened.stderr}');
  }
}

/// The answer of Orca's CLI listing [worktrees] linked and [mains], in
/// [folder].
Future<File> _answer(
  String folder,
  List<({String path, String name})> worktrees,
  List<({String path, String name})> mains,
) async {
  final answer = File('$folder/worktrees.json');
  await answer.writeAsString(
    jsonEncode({
      'id': 'list-1',
      'ok': true,
      'result': {
        'worktrees': [
          for (final (:path, :name) in mains) _row(path, name, main: true),
          for (final (:path, :name) in worktrees) _row(path, name, main: false),
        ],
        'totalCount': worktrees.length + mains.length,
        'truncated': false,
      },
    }),
  );
  return answer;
}

/// A worktree's row as Orca's CLI lists it.
Map<String, Object> _row(String path, String name, {required bool main}) => {
  'path': path,
  'displayName': name,
  'isMainWorktree': main,
  'isArchived': false,
};

/// A stand-in for Orca's CLI that fails, as one whose app isn't there: it
/// says [reason] on stderr and exits [code].
Future<String> failingOrca({required int code, required String reason}) async {
  final quoted = reason.replaceAll("'", "'\\''");
  return _script(await _folder(null), "echo '$quoted' >&2\nexit $code");
}

/// A stand-in for Orca's CLI that never answers.
Future<String> silentOrca() async =>
    _script(await _folder(null), 'exec sleep 600');

/// [folder], made if missing, else a scratch folder, removed after the
/// test or group that made it.
Future<String> _folder(String? folder) async {
  if (folder != null) {
    await Directory(folder).create(recursive: true);
    return folder;
  }
  final made = await Directory.systemTemp.createTemp('orca.');
  addTearDown(() => made.delete(recursive: true));
  return made.path;
}

/// An executable `orca` in [folder] that runs [body].
Future<String> _script(String folder, String body) async {
  final orca = File('$folder/orca');
  await orca.writeAsString('#!/bin/sh\n$body\n');
  final made = await Process.run('chmod', ['+x', orca.path]);
  if (made.exitCode != 0) throw StateError('${made.stderr}');
  return orca.path;
}
