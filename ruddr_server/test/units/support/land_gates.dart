import 'dart:io';

import 'package:ruddr_server/src/machine/system_reader.dart' show pidsIn;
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

/// Says [word] to the check [gatedCheck] made in [scripts], waiting at its
/// gate, and waits for the next check to wait there (mechanics only).
Future<void> sayThenUntilNext(String scripts, String word) async {
  await File('$scripts/check.pgid').delete();
  await say(scripts, word);
  await untilChecking(scripts);
}

/// Says [word] to each of [checks] checks [gatedCheck] made in [scripts],
/// one after another, the first waiting at its gate already, each next
/// once it waits there: a check that never comes fails the wait for it
/// ([untilChecking]), rather than a word that waits for ever for its
/// reader (mechanics only).
Future<void> sayToEach(
  String scripts,
  String word, {
  required int checks,
}) async {
  for (var check = 1; check < checks; check++) {
    await sayThenUntilNext(scripts, word);
  }
  await say(scripts, word);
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

/// Kills the process group [file] names when a land's runner, or what it
/// runs, still runs in it (mechanics only).
Future<void> killGroupIfRunning(String file) async {
  final group = (await File(file).readAsString()).trim();
  if (!await _landRunsIn(group)) return;
  await Process.run('kill', ['-KILL', '--', '-$group']);
}

/// Whether a process of group [group] runs whose command names a land, as
/// its runner and its check do: by any of them, as the group's leader may
/// have gone, the `dart` that starts a runner from its sources once it
/// started it. One that ends while it's looked at has gone, never an
/// error (S251): `/proc`'s listing goes on without it ([pidsIn]), and one
/// whose files went after the listing is passed by.
Future<bool> _landRunsIn(String group) async {
  for (final pid in await pidsIn('/proc') ?? const <int>[]) {
    try {
      final stat = File('/proc/$pid/stat').readAsStringSync();
      // After its command: its state, its parent and its group.
      final [state, _, of, ...] = stat
          .substring(stat.lastIndexOf(')') + 2)
          .split(' ');
      if (of != group || state == 'Z') continue;
      if (File('/proc/$pid/cmdline').readAsStringSync().contains('land')) {
        return true;
      }
    } on FileSystemException {
      // Gone since it was listed.
      continue;
    }
  }
  return false;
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
