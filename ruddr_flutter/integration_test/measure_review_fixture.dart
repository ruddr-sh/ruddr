// The review measure's fixture (A297; A273's ruling 7): A225's own diff in
// this repository, its commit 3ae0b398, at its size: 17 files of the app
// and 49 changes, each change's lines, and each file's text at both ends,
// as JSON for `measure_review.dart` and `measure_review_test.dart` to read.
// Its changelog entry is left out, as a review of code reads none.
//
// Run it from ruddr_flutter, with the Dart SDK alone:
// `dart run integration_test/measure_review_fixture.dart <out.json>`, or
// with another commit as `<out.json> <commit>`.
import 'dart:convert';
import 'dart:io';

/// A225's commit, which landed on 2026-12-09.
const a225 = '3ae0b398';

Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    stderr.writeln('usage: <out.json> [<commit>]');
    exit(64);
  }
  final commit = args.length > 1 ? args[1] : a225;
  final diff = await _git([
    'diff',
    '--no-color',
    '--no-renames',
    '-U3',
    '$commit^',
    commit,
    '--',
    'ruddr_flutter',
  ]);
  final files = _filesOf(diff);
  final texts = <String, Object?>{};
  for (final file in files) {
    final path = file['path']! as String;
    final status = file['status'];
    texts[path] = {
      'base': status == 'added'
          ? null
          : _lines(await _git(['show', '$commit^:$path'])),
      'head': status == 'removed'
          ? null
          : _lines(await _git(['show', '$commit:$path'])),
    };
  }
  File(args.first).writeAsStringSync(
    jsonEncode({'commit': commit, 'files': files, 'texts': texts}),
  );
  final changes = files.fold<int>(
    0,
    (sum, file) => sum + (file['changes']! as List).length,
  );
  stdout.writeln('${files.length} files, $changes changes');
}

/// What git prints for [args], from the repository's root.
Future<String> _git(List<String> args) async {
  final root = (await Process.run('git', [
    'rev-parse',
    '--show-toplevel',
  ])).stdout.toString().trim();
  final run = await Process.run(
    'git',
    args,
    workingDirectory: root,
    stdoutEncoding: utf8,
  );
  if (run.exitCode != 0) {
    stderr.write(run.stderr);
    exit(1);
  }
  return run.stdout as String;
}

/// [text]'s lines, the last newline ending the last.
List<String> _lines(String text) {
  final lines = text.split('\n');
  if (lines.isNotEmpty && lines.last.isEmpty) lines.removeLast();
  return lines;
}

/// The files of a unified [diff], each with its changes and their lines.
List<Map<String, Object?>> _filesOf(String diff) {
  final files = <Map<String, Object?>>[];
  final hunk = RegExp(r'^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@');
  Map<String, Object?>? file;
  List<Map<String, Object?>>? changes;
  Map<String, Object?>? change;
  List<Map<String, Object?>>? lines;
  var old = 0;
  var now = 0;
  var oldPath = '';
  for (final line in _lines(diff)) {
    if (line.startsWith('diff --git ')) {
      file = null;
      continue;
    }
    if (line.startsWith('--- ')) {
      oldPath = line.substring(4);
      continue;
    }
    if (line.startsWith('+++ ')) {
      final newPath = line.substring(4);
      final added = oldPath == '/dev/null';
      final removed = newPath == '/dev/null';
      changes = [];
      file = {
        'path': (removed ? oldPath : newPath).substring(2),
        'status': added
            ? 'added'
            : removed
            ? 'removed'
            : 'changed',
        'changes': changes,
      };
      files.add(file);
      continue;
    }
    if (file == null) continue;
    if (hunk.firstMatch(line) case final match?) {
      old = int.parse(match[1]!);
      now = int.parse(match[3]!);
      lines = [];
      change = {
        'id': '${file['path']}#${changes!.length + 1}',
        'oldStart': old,
        'oldCount': int.parse(match[2] ?? '1'),
        'newStart': now,
        'newCount': int.parse(match[4] ?? '1'),
        'added': 0,
        'removed': 0,
        'lines': lines,
      };
      changes.add(change);
      continue;
    }
    if (change == null || line.startsWith(r'\')) continue;
    switch (line.isEmpty ? ' ' : line[0]) {
      case '+':
        lines!.add({'kind': 'added', 'new': now++, 'text': line.substring(1)});
        change['added'] = (change['added']! as int) + 1;
      case '-':
        lines!.add({
          'kind': 'removed',
          'old': old++,
          'text': line.substring(1),
        });
        change['removed'] = (change['removed']! as int) + 1;
      default:
        lines!.add({
          'kind': 'context',
          'old': old++,
          'new': now++,
          'text': line.isEmpty ? '' : line.substring(1),
        });
    }
  }
  return files;
}
