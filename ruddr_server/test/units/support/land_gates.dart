import 'dart:io';

import 'package:ruddr_server/src/machine/system_reader.dart' show pidsIn;
import 'package:ruddr_server/src/starts/starts.dart';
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
  await until(() => !runs(group));
}

/// Whether [check], made by [ownGateCheck], still runs: any process of its
/// process group, neither gone nor waiting to be reaped, as a guard's runs
/// name no land (S281; mechanics only).
Future<bool> checkRuns(GatedCheck check) async {
  final group = (await File('${check.gate}.pgid').readAsString()).trim();
  for (final pid in pidsIn('/proc') ?? const <int>[]) {
    try {
      final stat = File('/proc/$pid/stat').readAsStringSync();
      // After its command: its state, its parent and its group.
      final [state, _, of, ...] = stat
          .substring(stat.lastIndexOf(')') + 2)
          .split(' ');
      if (of == group && state != 'Z') return true;
    } on FileSystemException {
      // Gone since it was listed.
      continue;
    }
  }
  return false;
}

/// Kills the process group [file] names when a land's runner, or what it
/// runs, still runs in it (mechanics only).
Future<void> killGroupIfRunning(String file) async {
  final group = (await File(file).readAsString()).trim();
  // None of it is left, as after most tests: asked before each process here
  // is read (S821).
  final there = await Starts.here.run('kill', ['-0', '--', '-$group']);
  if (there.exitCode != 0 || !await _landRunsIn(group)) return;
  await Process.run('kill', ['-KILL', '--', '-$group']);
}

/// Whether a process of group [group] runs whose command names a land, as
/// its runner and its check do: by any of them, as the group's leader may
/// have gone, the `dart` that starts a runner from its sources once it
/// started it. One that ends while it's looked at has gone, never an
/// error (S251): `/proc`'s listing goes on without it ([pidsIn]), and one
/// whose files went after the listing is passed by.
Future<bool> _landRunsIn(String group) async {
  for (final pid in pidsIn('/proc') ?? const <int>[]) {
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
bool runs(String pid) {
  try {
    final stat = File('/proc/$pid/stat').readAsStringSync();
    return !stat.substring(stat.lastIndexOf(')') + 2).startsWith('Z');
  } on FileSystemException {
    return false;
  }
}

/// A check of a land's, named [name], that waits at a gate of its own
/// (S280), so checks that run at once each wait for their own word: a
/// named pipe it makes in [scripts] as it starts, named apart from every
/// other gate's, so two of one land's checks never read each other's
/// word, its process group noted beside it, then a line of [scripts]'
/// `waiting`, its words apart: its name, its worktree, its gate, its cores
/// and test jobs as `MAX_CPUS` and `RUDDR_TEST_JOBS` give them, `-` for
/// none, and the files of its worktree's folder [name], each followed by a
/// comma. It prints its name
/// and the word its gate says, and passes for `pass` alone, else fails
/// with exit 3 (mechanics only).
String ownGateCheck(String scripts, String name) =>
    'g=\$(mktemp -u $scripts/gate.XXXXXX); mkfifo \$g; '
    'ps -o pgid= -p \$\$ | tr -d " " > \$g.pgid; '
    'echo "$name \$(pwd -P) \$g \${MAX_CPUS:--} \${RUDDR_TEST_JOBS:--} '
    '\$(ls $name 2>/dev/null | tr "\\n" ,)" >> $scripts/waiting; '
    'read word < \$g; echo "$name is \$word"; [ "\$word" = pass ] || exit 3';

/// A check [ownGateCheck] made, as it noted itself waiting at its gate:
/// its name, its worktree's real path, its gate, its cores and test jobs,
/// `-` for none, and the files of its worktree's folder of its name
/// (mechanics only).
typedef GatedCheck = ({
  String name,
  String worktree,
  String gate,
  String cores,
  String jobs,
  List<String> files,
});

/// The checks [ownGateCheck] made in [scripts], in the order they came to
/// wait at their gates (mechanics only).
List<GatedCheck> gatedChecks(String scripts) {
  final List<String> lines;
  try {
    lines = File('$scripts/waiting').readAsLinesSync();
  } on FileSystemException {
    return const [];
  }
  return [
    for (final line in lines)
      if (line.split(' ') case [
        final name,
        final worktree,
        final gate,
        final cores,
        final jobs,
        ...final files,
      ])
        (
          name: name,
          worktree: worktree,
          gate: gate,
          cores: cores,
          jobs: jobs,
          files: [
            for (final file in files.join(' ').split(','))
              if (file.isNotEmpty) file,
          ],
        ),
  ];
}

/// Waits for [count] checks [ownGateCheck] made in [scripts] to wait at
/// their gates, and kills what each runs after the test if it still runs;
/// returns them, in the order they came (mechanics only).
Future<List<GatedCheck>> untilGated(String scripts, int count) async {
  await until(
    () => gatedChecks(scripts).length >= count,
    what: '$count checks at their gates',
  );
  final checks = gatedChecks(scripts);
  for (final check in checks) {
    addTearDown(() => killGroupIfRunning('${check.gate}.pgid'));
  }
  return checks;
}

/// The files of [check]'s worktree's folder [folder], by their names, in
/// their order, as it waits at its gate: none for a folder it hasn't
/// (mechanics only).
List<String> filesIn(GatedCheck check, String folder) {
  final listed = Directory('${check.worktree}/$folder');
  if (!listed.existsSync()) return const [];
  return [
    for (final entry in listed.listSync())
      entry.path.substring(entry.path.lastIndexOf('/') + 1),
  ]..sort();
}

/// [check]'s worktree as it waits at its gate (S456; mechanics only): the
/// commit its HEAD is at, that commit's parent, the files that commit
/// changes from its parent, and the files its index stages against it,
/// each in git's order.
Future<
  ({String head, String parent, List<String> committed, List<String> staged})
>
worktreeOf(GatedCheck check) async {
  Future<String> git(List<String> args) async {
    final ran = await Process.run('git', ['-C', check.worktree, ...args]);
    if (ran.exitCode != 0) throw StateError('${ran.stderr}');
    return '${ran.stdout}'.trim();
  }

  List<String> lines(String text) => [
    for (final line in text.split('\n'))
      if (line.isNotEmpty) line,
  ];
  return (
    head: await git(['rev-parse', 'HEAD']),
    parent: await git(['rev-parse', 'HEAD^']),
    committed: lines(await git(['diff', '--name-only', 'HEAD^', 'HEAD'])),
    staged: lines(await git(['diff', '--cached', '--name-only', 'HEAD'])),
  );
}

/// Says [word] at [check]'s gate, as it waits there (mechanics only).
Future<void> sayAt(GatedCheck check, String word) =>
    File(check.gate).writeAsString('$word\n', mode: FileMode.writeOnly);

/// A project's check that notes a line in [scripts]' `project` as it runs,
/// its words apart by `|`: the subject of its worktree's HEAD, and the
/// files its index stages against it, each followed by a comma; then it
/// passes (S489; mechanics only).
String notingCheck(String scripts) =>
    'echo "\$(git log -1 --format=%s)|'
    '\$(git diff --cached --name-only | tr "\\n" ,)" >> $scripts/project';

/// A check [notingCheck] made, as it noted itself: its worktree's HEAD's
/// subject, and the files its index staged against it, in a line apart by
/// `, `, so two compare equal by their words (mechanics only).
typedef NotedCheck = ({String head, String staged});

/// The checks [notingCheck] noted in [scripts], in the order they ran
/// (mechanics only).
List<NotedCheck> notedChecks(String scripts) {
  final List<String> lines;
  try {
    lines = File('$scripts/project').readAsLinesSync();
  } on FileSystemException {
    return const [];
  }
  return [
    for (final line in lines)
      if (line.split('|') case [final head, final staged])
        (
          head: head,
          staged: [
            for (final file in staged.split(','))
              if (file.isNotEmpty) file,
          ].join(', '),
        ),
  ];
}
