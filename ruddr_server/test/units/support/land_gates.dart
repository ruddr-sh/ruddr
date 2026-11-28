import 'dart:io';

import 'package:test/test.dart';

import '../../hc/support/waits.dart';
import '../../projects/support/folders.dart';

// A land's gates (S164; S227): a check or a script of a land that waits at
// a named pipe until the test says a word there, and the process groups a
// test kills as a crash does (mechanics only).

/// A scratch folder with a gate in it, `gate`, a named pipe a land's script
/// waits at until the test writes a word to it (mechanics only).
Future<String> gatedFolder() async {
  final scripts = await scratchFolder('land');
  final made = await Process.run('mkfifo', ['$scripts/gate']);
  if (made.exitCode != 0) throw StateError('${made.stderr}');
  return scripts;
}

/// Says [word] at [scripts]' gate, once a script waits there to read it:
/// a pipe's word goes to its reader alone (mechanics only).
Future<void> say(String scripts, String word) => File(
  '$scripts/gate',
).writeAsString('$word\n', mode: FileMode.writeOnly);

/// A land's check that notes its process group in [scripts]'
/// `check.pgid`, waits at its gate, prints `notes are <word>` for the word
/// the gate says, and passes for [passingWord] alone, else fails with
/// [failureExit].
String gatedCheck(
  String scripts, {
  required String passingWord,
  required int failureExit,
}) =>
    'ps -o pgid= -p \$\$ | tr -d " " > $scripts/check.pgid; '
    'read word < $scripts/gate; echo "notes are \$word"; '
    '[ "\$word" = $passingWord ] || exit $failureExit';

/// Waits for the check [gatedCheck] made in [scripts] to run, and kills
/// what it runs after the test if it still runs (mechanics only).
Future<void> untilChecking(String scripts) async {
  await until(() => noted('$scripts/check.pgid'));
  addTearDown(() => killGroupIfRunning('$scripts/check.pgid'));
}

/// Whether [file] holds a line, as a process group's id once its script
/// wrote it.
bool noted(String file) {
  try {
    return File(file).readAsStringSync().endsWith('\n');
  } on FileSystemException {
    return false;
  }
}

/// Kills the process group [file] names, a land's runner and all it runs,
/// by its id, as a crash does, and waits for its runner to go (mechanics
/// only).
Future<void> killGroupOf(String file) async {
  final group = (await File(file).readAsString()).trim();
  await Process.run('kill', ['-KILL', '--', '-$group']);
  await until(() => !_runs(group));
}

/// Kills the process group [file] names when its runner, a land's, still
/// runs (mechanics only).
Future<void> killGroupIfRunning(String file) async {
  final group = (await File(file).readAsString()).trim();
  if (!_runs(group)) return;
  try {
    if (!File('/proc/$group/cmdline').readAsStringSync().contains('land')) {
      return;
    }
  } on FileSystemException {
    return;
  }
  await Process.run('kill', ['-KILL', '--', '-$group']);
}

/// Whether process [pid] runs, neither gone nor ended and waiting to be
/// reaped.
bool _runs(String pid) {
  try {
    final stat = File('/proc/$pid/stat').readAsStringSync();
    return !stat.substring(stat.lastIndexOf(')') + 2).startsWith('Z');
  } on FileSystemException {
    return false;
  }
}
