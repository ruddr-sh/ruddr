import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/migration_remake.dart';
import 'package:ruddr_server/src/units/units.dart';

import '../../hc/support/waits.dart' show until;
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../projects/support/folders.dart' show scratchFolder;
import '../../support/executables.dart' show writeExecutable;
import 'laid_lines.dart';
import 'land_pool.dart';
import 'stand_in_gh.dart';
import 'unit_world.dart' show HeldTimers;

/// A team whose project app lands on main, as [LandPool] makes it, whose
/// lands by pull request reach a stand-in `gh` (S425; mechanics only):
/// its repository's `origin` a bare one, which takes main as it is once
/// its units passed, its units' timers held till the test fires them, and
/// its scripts' folder holding `note.sh`, which notes what it's handed as
/// a line of `<name>.txt` there, its first argument the name.
final class PullLands {
  PullLands._(
    this.sessionBuilder,
    this.pool,
    this.gh,
    this.timers,
    this.remote,
  );

  final TestSessionBuilder sessionBuilder;
  final LandPool pool;
  final StandInGh gh;
  final HeldTimers timers;

  /// The bare repository that's its repository's `origin`.
  final String remote;

  /// Starts it, its settings' `projects:` as [projects] gives them for
  /// the scripts' folder, main holding [committed]'s files first, when
  /// given, each of [passed], by its name, passed, writing the files it
  /// names, its units' clock [now], the wall clock's unless given, and
  /// each of its gh calls killed once [ghWait] passed, by its [timers],
  /// which the test fires (S451), and its patches' migrations made again
  /// in [remakes]' folder, when given (S496).
  static Future<PullLands> start(
    TestSessionBuilder sessionBuilder, {
    required String Function(String scripts) projects,
    required Map<String, Map<String, String>> passed,
    Map<String, String> committed = const {},
    MigrationRemakes? remakes,
    DateTime Function()? now,
    Duration ghWait = const Duration(minutes: 2),
  }) async {
    final gh = await StandInGh.make();
    final timers = HeldTimers();
    final pool = await LandPool.start(
      sessionBuilder,
      projects: projects,
      passed: passed,
      committed: committed,
      remakes: remakes,
      landGh: gh.gh,
      landGhWait: ghWait,
      timers: timers,
      now: now,
    );
    await File(
      '${pool.scripts}/note.sh',
    ).writeAsString(
      'name=\$1; shift; echo "\$*" >> "\$(dirname "\$0")/\$name.txt"\n',
    );
    final remote = await pool.world.remoteOf(pool.coordinator);
    return PullLands._(sessionBuilder, pool, gh, timers, remote);
  }

  /// What `note.sh` was handed, run as `note.sh [name] …`, a line each
  /// run, in their order.
  List<String> notedAs(String name) {
    try {
      return File('${pool.scripts}/$name.txt').readAsLinesSync();
    } on FileSystemException {
      return const [];
    }
  }

  /// Lands unit [name] alone by pull request, as `feat: Add <name>`, and
  /// waits for what its call starts, its pull request opened, to end;
  /// returns its call's line.
  Future<String> land(String name) async {
    final line = await pool.world.units.land(
      pool.coordinator.token,
      [name],
      message: 'feat: Add $name',
      pr: true,
    );
    await pool.world.units.lands;
    return line;
  }

  /// Lands [line], its last commit, as `ruddr unit land --line HEAD` from its
  /// folder, each of [messages]' units with its message, and [reads] the
  /// text of `--read`'s file, or with [dry] only reads it; waits for what
  /// its call starts, its pull request opened, to end, and returns its
  /// call's line (S806).
  Future<String> landLine(
    LaidLine line, {
    required Map<String, String> messages,
    String? reads,
    bool dry = false,
  }) async {
    final printed = await pool.world.units.landLine(
      pool.coordinator.token,
      folder: line.folder,
      commit: 'HEAD',
      message: [
        for (final MapEntry(key: name, value: message) in messages.entries)
          '$name $message',
      ].join('\n'),
      reads: reads,
      dry: dry,
    );
    await pool.world.units.lands;
    return printed;
  }

  /// Where units [names] stand now, in their order.
  Future<List<UnitStatus>> statusesOf(List<String> names) async => [
    for (final name in names)
      (await pool.world.unitOf(pool.coordinator, name)).status,
  ];

  /// Unit [name]'s steps, in their order, each with what it says.
  Future<List<(UnitStepKind, String?)>> stepsOf(String name) async {
    final unit = await pool.world.unitOf(pool.coordinator, name);
    return [
      for (final step in await UnitStep.db.find(
        sessionBuilder.build(),
        where: (t) => t.unitId.equals(unit.id!),
        orderBy: (t) => t.id,
      ))
        (step.kind, step.text),
    ];
  }

  /// What unit [name]'s last landed step says it landed as, its commit's
  /// first 7 digits; null for none.
  Future<String?> landedAs(String name) async {
    final unit = await pool.world.unitOf(pool.coordinator, name);
    final steps = await UnitStep.db.find(
      sessionBuilder.build(),
      where: (t) =>
          t.unitId.equals(unit.id!) & t.kind.equals(UnitStepKind.landed),
      orderBy: (t) => t.id,
    );
    return steps.lastOrNull?.text;
  }

  /// The commit [branch] of its `origin` is at.
  Future<String> headOf(String branch) =>
      pool.world.git(remote, ['rev-parse', 'refs/heads/$branch']);

  /// A commit of someone else's, [subject], on the remote's main, writing
  /// [path] as its text [text], kept there and not on main yet
  /// ([theyPush]; mechanics only); returns it.
  Future<String> theirCommit(
    String subject, {
    required String path,
    required String text,
  }) async {
    final git = pool.world.git;
    final theirs = '${await scratchFolder('theirs')}/app';
    await git(remote, ['clone', '-q', '-b', 'main', remote, theirs]);
    await File('$theirs/$path').create(recursive: true);
    await File('$theirs/$path').writeAsString(text);
    await git(theirs, ['add', path]);
    await git(theirs, ['commit', '-q', '-m', subject]);
    await git(theirs, ['push', '-q', 'origin', 'HEAD:refs/heads/theirs']);
    return git(theirs, ['rev-parse', 'HEAD']);
  }

  /// Someone else puts [commit], as [theirCommit] kept it, on the remote's
  /// main (mechanics only).
  Future<void> theyPush(String commit) =>
      pool.world.git(remote, ['update-ref', 'refs/heads/main', commit]);

  /// Has each read of its repository's `origin` run [script], a bash one,
  /// in place of git's own `upload-pack` of the repository `$1`, which it
  /// runs itself, as a remote slow to answer (mechanics only).
  Future<void> remoteReadsBy(String script) async {
    final reads = '${await scratchFolder('reads')}/upload-pack';
    writeExecutable(reads, '#!/bin/bash\n$script\n');
    await pool.world.git(pool.repository, [
      'config',
      'remote.origin.uploadpack',
      reads,
    ]);
  }

  /// Has each push to its repository's `origin` run [script], a bash one, in
  /// place of git's own `receive-pack` of the repository `$1`, which it runs
  /// itself, as a remote slow to take one (mechanics only).
  Future<void> remoteWritesBy(String script) async {
    final writes = '${await scratchFolder('writes')}/receive-pack';
    writeExecutable(writes, '#!/bin/bash\n$script\n');
    await pool.world.git(pool.repository, [
      'config',
      'remote.origin.receivepack',
      writes,
    ]);
  }

  /// A minute passes, and the reads of the pull requests it times start,
  /// not waited for, as while a check waits at its gate.
  void aMinuteTicks() => timers.fireFor(Units.pullReadEvery);

  /// A minute passes: the reads of the pull requests it times run, and
  /// what they start, a turn, a rebase or a merge and what follows it,
  /// ends.
  Future<void> aMinutePasses() async {
    timers.fireFor(Units.pullReadEvery);
    await pool.world.units.lands;
    await pool.world.units.steps;
  }

  /// Waits for git's clock, the wall clock's whole seconds, to pass the
  /// second the head of [branch] on the remote was committed in, so a land
  /// that commits from then on makes another commit, though its tree, its
  /// parent and its message are the same (mechanics only). The units'
  /// minutes are held timers, but git dates a commit by the wall clock,
  /// and a land's git runs through the spawner fast enough for two lands
  /// to commit in one second (S546).
  Future<void> pastTheSecondOf(String branch) async {
    final at = int.parse(
      await pool.world.git(remote, [
        'log',
        '-1',
        '--format=%ct',
        'refs/heads/$branch',
      ]),
    );
    await until(
      () => DateTime.now().millisecondsSinceEpoch ~/ 1000 > at,
      what: 'git\'s clock past the second $branch was committed in',
    );
  }
}
