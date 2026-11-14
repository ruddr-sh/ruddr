import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// A stand-in for Orca's CLI, as `orca worktree list --json` answers:
/// [worktrees], each a folder as Orca names it and its display name. The
/// owner's Orca is never asked. Returns the executable's path, removed
/// after the test or group that made it.
Future<String> fakeOrca(List<({String path, String name})> worktrees) async {
  final folder = await Directory.systemTemp.createTemp('orca.');
  addTearDown(() => folder.delete(recursive: true));
  final answer = File('${folder.path}/worktrees.json');
  await answer.writeAsString(
    jsonEncode({
      'id': 'list-1',
      'ok': true,
      'result': {
        'worktrees': [
          for (final (:path, :name) in worktrees)
            {
              'path': path,
              'displayName': name,
              'isMainWorktree': false,
              'isArchived': false,
            },
        ],
        'totalCount': worktrees.length,
        'truncated': false,
      },
    }),
  );
  final orca = File('${folder.path}/orca');
  await orca.writeAsString('#!/bin/sh\nexec cat "${answer.path}"\n');
  final made = await Process.run('chmod', ['+x', orca.path]);
  if (made.exitCode != 0) throw StateError('${made.stderr}');
  return orca.path;
}
