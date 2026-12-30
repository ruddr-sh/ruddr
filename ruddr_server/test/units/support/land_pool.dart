import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/migration_remake.dart';
import 'package:ruddr_server/src/units/units.dart';
import 'package:test/test.dart';

import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../projects/support/folders.dart';
import '../../team/support/team_support.dart';
import 'land_gates.dart';
import 'unit_world.dart';

/// A land that stands at a step (mechanics only; [LandPool.holdLand]):
/// what waits for it to get there, and what lets it go on.
typedef HeldLand = ({Future<void> Function() reached, void Function() goOn});

/// A team whose project app lands on main (mechanics only): its settings
/// the lanes of [quietTeam] and the `projects:` that [projects] gives once
/// the gates' folder, its argument, is made; its implementer
/// server-implementer and its reviewer server-reviewer; main holding
/// [start]'s `committed` files first, when given; and each of [passed], by
/// its name, passed, writing the files it names. Its lands
/// reach a checker's host with [start]'s `landSsh`, and GitHub with its
/// `landGh`, each call killed once its `landGhWait` passed (S425), and its
/// units' timers are [start]'s `timers`, held
/// till the test fires them, when given (S281), those deadlines too
/// (S451), and their clock its `now`, the wall clock's unless given. Its
/// worktrees are made by its `reviewGit`, git unless given, as a script
/// that holds one of its steps (S456), and its lands' runners take its
/// `landTemp` as their TMPDIR, when given (S456), and wait between two looks
/// for an index's lock by its `landLook`, when given (S883). Its migrations
/// are made again in its `remakes`' folder, when given (S496).
final class LandPool {
  LandPool._(
    this.world,
    this.coordinator,
    this.implementer,
    this.reviewer,
    this.scripts,
    this.repository,
    this.before,
  );

  final UnitWorld world;
  final Teammate coordinator;
  final Teammate implementer;
  final Teammate reviewer;

  /// The folder its checks' gates are made in ([ownGateCheck]).
  final String scripts;
  final String repository;

  /// main's commit before any land.
  final String before;

  static Future<LandPool> start(
    TestSessionBuilder sessionBuilder, {
    required String Function(String scripts) projects,
    required Map<String, Map<String, String>> passed,
    Map<String, String> committed = const {},
    String landSsh = 'ssh',
    String? landGh,
    Duration landGhWait = const Duration(minutes: 2),
    HeldTimers? timers,
    DateTime Function()? now,
    String reviewGit = 'git',
    String? landTemp,
    MigrationRemakes? remakes,
    Future<void> Function()? landLook,
  }) async {
    final world = await UnitWorld.start(
      sessionBuilder,
      team: quietTeam,
      landSsh: landSsh,
      landGh: landGh,
      landGhWait: landGhWait,
      timers: timers,
      now: now,
      reviewGit: reviewGit,
      landTemp: landTemp,
      remakes: remakes,
      landLook: landLook,
    );
    final coordinator = await world.coordinator();
    final scripts = await scratchFolder('gates');
    await File(
      world.teamYaml,
    ).writeAsString('$quietTeam\n${projects(scripts)}');
    final repository = world.repositoryOf(coordinator);
    if (committed.isNotEmpty) {
      for (final MapEntry(key: path, value: text) in committed.entries) {
        await File('$repository/$path').create(recursive: true);
        await File('$repository/$path').writeAsString(text);
        await world.git(repository, ['add', path]);
      }
      await world.git(repository, [
        '-c',
        'user.name=Test',
        '-c',
        'user.email=test@example.com',
        'commit',
        '-q',
        // What's given may stand there already, as notes.txt does.
        '--allow-empty',
        '-m',
        'Committed',
      ]);
    }
    final before = await world.git(repository, ['rev-parse', 'main']);
    final (:implementer, :reviewer) = await _passed(
      world,
      coordinator,
      passed,
    );
    return LandPool._(
      world,
      coordinator,
      implementer,
      reviewer,
      scripts,
      repository,
      before,
    );
  }

  /// [coordinator]'s implementer server-implementer and its reviewer
  /// server-reviewer, and each of [passed], by its name, passed, writing
  /// the files it names, its patch written in [writer]'s repository, its
  /// own unless given; returns them (mechanics only).
  static Future<({Teammate implementer, Teammate reviewer})> _passed(
    UnitWorld world,
    Teammate coordinator,
    Map<String, Map<String, String>> passed, {
    Teammate? writer,
  }) async {
    final implementer = await world.member(
      coordinator,
      'implementer',
      name: 'server-implementer',
    );
    final reviewer = await world.member(
      coordinator,
      'reviewer',
      name: 'server-reviewer',
    );
    for (final MapEntry(key: name, value: files) in passed.entries) {
      await world.passedWith(
        coordinator,
        implementer,
        reviewer,
        name,
        await world.patchWriting(writer ?? coordinator, files),
      );
    }
    return (implementer: implementer, reviewer: reviewer);
  }

  /// Another coordinator's team, its chat started in folder [cwd], and
  /// named [named] first, when given, as the settings' `teams:` name it
  /// (S134), with each of [passed] passed as [start]'s, its patch written
  /// as this one's; returns its coordinator (mechanics only).
  Future<Teammate> team(
    String cwd,
    Map<String, Map<String, String>> passed, {
    String? named,
  }) async {
    final other = await coordinatorIn(world.chats, cwd: cwd);
    if (named != null) await world.chats.agents.rename(other.chatId, named);
    await _passed(world, other, passed, writer: coordinator);
    return other;
  }

  /// Unit [name] passed after its one round, its patch deleting [path]
  /// from the coordinator's HEAD, whose folder keeps it (mechanics only).
  Future<void> passedDeleting(String name, String path) async {
    await File('$repository/$path').delete();
    final diff = await world.git(repository, [
      'diff',
      '--full-index',
      'HEAD',
      '--',
      path,
    ]);
    await world.git(repository, ['restore', '--', path]);
    final patch = File('$scripts/$name.patch');
    await patch.writeAsString('$diff\n');
    await world.passedWith(
      coordinator,
      implementer,
      reviewer,
      name,
      patch.path,
    );
  }

  /// Unit [name] passed after its one round, its patch renaming [from] to
  /// [to] in the coordinator's HEAD, whose folder keeps [from] (mechanics
  /// only).
  Future<void> passedRenaming(String name, String from, String to) async {
    await world.git(repository, ['mv', from, to]);
    final diff = await world.git(repository, [
      'diff',
      '--cached',
      '--full-index',
      '--find-renames',
    ]);
    await world.git(repository, ['mv', to, from]);
    final patch = File('$scripts/$name.patch');
    await patch.writeAsString('$diff\n');
    await world.passedWith(
      coordinator,
      implementer,
      reviewer,
      name,
      patch.path,
    );
  }

  /// Commits [path], holding a line of its own, on main in the
  /// coordinator's repository, as your own commit [subject], outside the
  /// land queue (mechanics only).
  Future<void> commitOwn(String path, String subject) async {
    await File('$repository/$path').create(recursive: true);
    await File('$repository/$path').writeAsString('$subject\n');
    await world.git(repository, ['add', path]);
    await world.git(repository, ['commit', '-q', '-m', subject]);
  }

  /// The folder the after-land script's gate is made in ([afterWaitsFor]).
  String get afters => '$scripts/after';

  /// Makes `after.sh`, in the gates' folder, the script a project's
  /// `after:` runs: for unit [name]'s land, it waits at a gate of its own
  /// in [afters] ([ownGateCheck]); for any other's, it ends at once
  /// (mechanics only).
  Future<void> afterWaitsFor(String name) async {
    await Directory(afters).create();
    await File('$scripts/after.sh').writeAsString(
      'if [ "\$2" = $name ]; then ${ownGateCheck(afters, 'after')}; fi\n',
    );
  }

  /// Starts the units again on a database that holds its answer to the
  /// write that takes unit [name]'s land to [step], as its row says it,
  /// until [HeldLand.goOn] (mechanics only): the land stands there
  /// meanwhile, and every other call goes on.
  Future<HeldLand> holdLand(
    String name,
    bool Function(UnitLand land) step,
  ) async {
    final reached = Completer<void>();
    final goesOn = Completer<void>();
    void goOn() {
      if (!goesOn.isCompleted) goesOn.complete();
    }

    final id = world.units
        .unitsOf(coordinator.chatId)
        .singleWhere((unit) => unit.name == name)
        .id;
    await world.restartAnsweringAfter(() async {
      if (reached.isCompleted) return;
      final lands = await world.landsOf(coordinator);
      if (!lands.any((land) => land.units.contains(id) && step(land))) return;
      if (!reached.isCompleted) reached.complete();
      await goesOn.future;
    });
    // After the units' own end is asked for, so it goes on before they do.
    addTearDown(goOn);
    return (
      reached: () => untilDone(reached.future, '$name\'s land at its step'),
      goOn: goOn,
    );
  }

  /// Commits what's staged as [message], as `ruddr unit commit` does, and
  /// waits for its line, or for it to wait for a land that brings its files
  /// to the coordinator's folder ([Units.bringsWait], one of [timers]);
  /// returns its line, or its refusal's, to come (mechanics only).
  Future<({Future<String> line})> committing(
    HeldTimers timers,
    String message,
  ) async {
    var ended = false;
    final line = world.units
        .commit(coordinator.token, message: message)
        .onError<AgentException>((error, _) => 'refused: ${error.message}')
        .whenComplete(() => ended = true);
    await until(
      () => ended || timers.running.contains(Units.bringsWait),
      what: 'your commit\'s line, or its wait',
    );
    return (line: line);
  }

  /// Writes the team's settings again, the lanes of [quietTeam] and the
  /// `projects:` that [projects] gives for the gates' folder, as the
  /// owner's edit of them does (mechanics only).
  Future<void> relist(String Function(String scripts) projects) =>
      File(world.teamYaml).writeAsString('$quietTeam\n${projects(scripts)}');

  /// Lands unit [name] alone, as `feat: Add <name>`; returns its call's
  /// line.
  Future<String> land(String name) => world.units.land(coordinator.token, [
    name,
  ], message: 'feat: Add $name');

  /// Hands unit [name], back with its findings, in again with a patch
  /// writing [files] at the coordinator's HEAD, and has the reviewer pass
  /// its round 2, each resting after. Its findings have reached the
  /// implementer before this is called (mechanics only).
  Future<void> passedAgain(String name, Map<String, String> files) async {
    await world.units.done(
      implementer.token,
      name,
      await world.patchWriting(coordinator, files),
      '',
    );
    await world.endTurn(implementer);
    await world.watchWith(reviewer, 'unit $name to review, round 2');
    await world.units.pass(reviewer.token, name);
    await world.endTurn(reviewer);
  }

  /// The land queue now, as the coordinator's state draws it, in its
  /// order: each land's units, and whether its check is under way.
  List<(String, bool)> queue() => [
    for (final land in world.units.stateLandsOf(coordinator.chatId))
      (land.units.map((unit) => unit.name).join(' '), land.checking),
  ];

  /// The subjects of [branch]'s commits since [before], main's unless
  /// given, the first first.
  Future<List<String>> landed({String branch = 'main'}) async {
    final log = await world.git(repository, [
      'log',
      '--reverse',
      '--format=%s',
      '$before..$branch',
    ]);
    return log.isEmpty ? const [] : log.split('\n');
  }

  /// The files main holds under [folders], by their paths from the top
  /// (mechanics only).
  Future<Map<String, String>> onMain(List<String> folders) async {
    final listed = await world.git(repository, [
      'ls-tree',
      '-r',
      '--name-only',
      'main',
      '--',
      ...folders,
    ]);
    return {
      for (final path in listed.split('\n'))
        if (path.isNotEmpty)
          path: await world.git(repository, ['show', 'main:$path']),
    };
  }

  /// Whether unit [name], of [of]'s team, this one's unless given, landed.
  bool hasLanded(String name, {Teammate? of}) => world.units
      .unitsOf((of ?? coordinator).chatId)
      .any((unit) => unit.name == name && unit.status == UnitStatus.landed);

  /// Waits for unit [name], of [of]'s team, this one's unless given, to
  /// land.
  Future<void> untilLanded(String name, {Teammate? of}) =>
      until(() => hasLanded(name, of: of), what: '$name landed');

  /// Whether unit [name] went back to its member, its status fixing.
  bool wentBack(String name) => world.units
      .unitsOf(coordinator.chatId)
      .any((unit) => unit.name == name && unit.status == UnitStatus.fixing);

  /// Waits for unit [name] to go back to its member.
  Future<void> untilBack(String name) =>
      until(() => wentBack(name), what: '$name back to its member');

  /// Waits for the land of unit [name], of [of]'s team, this one's unless
  /// given, to be [phase], as its row says.
  Future<void> untilPhase(String name, LandPhase phase, {Teammate? of}) =>
      untilDone(() async {
        while ((await landOf(name, of: of)).phase != phase) {}
      }(), '$name\'s land $phase');

  /// Says pass to each check at its gate as it comes, the first [said]
  /// of them said already, until each of [names] landed (mechanics only).
  Future<void> passUntilLanded(List<String> names, {required int said}) async {
    var answered = said;
    while (!names.every(hasLanded)) {
      await until(
        () => names.every(hasLanded) || gatedChecks(scripts).length > answered,
        what: '${names.join(', ')} landed, or checking on',
      );
      for (final check in gatedChecks(scripts).skip(answered)) {
        addTearDown(() => killGroupIfRunning('${check.gate}.pgid'));
        await sayAt(check, 'pass');
        answered++;
      }
    }
  }

  /// The unit whose land [check] checks, by its worktree's name.
  Future<String> unitOf(GatedCheck check) async {
    final names = {
      for (final unit in world.units.unitsOf(coordinator.chatId))
        unit.id: unit.name,
    };
    final tree = check.worktree.split('/').last;
    final land = (await world.landsOf(coordinator)).singleWhere(
      (land) => land.worktree?.split('/').last == tree,
    );
    return [for (final id in land.units) names[id]].join(' ');
  }

  /// The land of unit [name], of [of]'s team, this one's unless given, as
  /// its row is now: the last called.
  Future<UnitLand> landOf(String name, {Teammate? of}) async {
    final team = of ?? coordinator;
    final id = world.units
        .unitsOf(team.chatId)
        .singleWhere((unit) => unit.name == name)
        .id;
    return (await world.landsOf(
      team,
    )).lastWhere((land) => land.units.contains(id));
  }

  /// The last of [checks] that checks unit [name]'s land.
  Future<GatedCheck> checkOf(String name, List<GatedCheck> checks) async {
    for (final check in checks.reversed) {
      if (await unitOf(check) == name) return check;
    }
    throw StateError('no check of $name');
  }
}
