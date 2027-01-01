import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:hc_client/testing.dart' show FakeHcCore;
import 'package:ruddr_server/src/agents/agent_machine.dart'
    show AgentMachine, CancelPause, Paused;
import 'package:ruddr_server/src/agents/agent_service.dart'
    show AgentService, WithSession;
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/chats/chat_deletes.dart';
import 'package:ruddr_server/src/chats/chat_models.dart';
import 'package:ruddr_server/src/chats/compactions.dart';
import 'package:ruddr_server/src/chats/not_seen_lines.dart';
import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/files/files_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:ruddr_server/src/chats/pauses.dart';
import 'package:ruddr_server/src/projects/agent_keeps.dart';
import 'package:ruddr_server/src/projects/project_archives.dart';
import 'package:ruddr_server/src/projects/project_deletes.dart';
import 'package:ruddr_server/src/projects/project_renames.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:ruddr_server/src/rows/rule_rows.dart';
import 'package:ruddr_server/src/starts/starts.dart';
import 'package:ruddr_server/src/state/state_service.dart';
import 'package:ruddr_server/src/team/housekeeping.dart';
import 'package:ruddr_server/src/threads/thread_service.dart';
import 'package:ruddr_server/src/units/landing.dart';
import 'package:ruddr_server/src/units/migration_remake.dart';
import 'package:ruddr_server/src/units/nightly.dart';
import 'package:ruddr_server/src/units/review_worktrees.dart';
import 'package:ruddr_server/src/units/team_settings.dart';
import 'package:ruddr_server/src/units/tries.dart';
import 'package:ruddr_server/src/units/unit_files.dart';
import 'package:ruddr_server/src/units/unit_rows.dart';
import 'package:ruddr_server/src/units/units.dart';
import 'package:ruddr_server/src/units/wakes.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../../agents/support/fake_terminals.dart';
import '../../agents/support/fleet_shows.dart';
import '../../chats/support/chat_world.dart';
import '../../chats/support/model_world.dart' show ModelStream;
import '../../chats/support/compaction_world.dart'
    show
        claudeBackgroundCall,
        claudeCommandCall,
        claudeCompaction,
        claudePrompt,
        claudeReply,
        claudeTaskNotice,
        claudeTaskStarted,
        claudeTurnEnd,
        codexCompaction,
        codexPrompt,
        codexReply,
        codexSessionMeta,
        codexTokenCount,
        codexTurnEnd;
import '../../support/hook_run.dart' show HookRun;
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../support/server_process.dart' show compiledServer;
import '../../support/told_sessions.dart';
import '../../team/support/team_support.dart';
import '../../transcripts/support/fixtures.dart' show appendLines, writeLines;

/// The team through Ruddr as `run` wires it (S79): a chat world whose
/// coordinators start members in the `implementer` and `reviewer` roles,
/// on Claude unless started on Codex, joining projects; the compactor on its chat list, whose
/// log names each compaction line's cause; the decisions, which type the
/// units' lines; the state, whose items show them; and the units, with
/// their files and the team's settings in a data directory of their own.
/// Stopped after the test or group that started it.
final class UnitWorld {
  UnitWorld._(
    this.chats,
    this.directory,
    this.compactor,
    this._chatsAgain,
    this._compactionLog,
    this._sessionBuilder,
    this._gather,
    this._now,
    this._timers,
    this._landEnvironment,
    this._git,
    this._gitEnvironment,
    this._landGit,
    this._landSsh,
    this._landGh,
    this._landGhWait,
    this._languages,
    this._tools,
    this._landRunner,
    this._repositories,
    this._reviewGit,
    this._remakes,
    this._nightly,
    this._held,
    this._landLook,
  );

  /// Starts the services; [team] is the team's settings, team.yaml, when
  /// Starts the services; [team] is the team's settings, team.yaml, when
  /// Starts the services; [team] is the team's settings, team.yaml, when
  /// given, [gather] how long the coordinator's wakes wait for those that
  /// come with them, [now] the units' clock, the wall clock's unless
  /// given, and [timers] their timers, the wakes' (S297) and the deadlines
  /// of a land's gh calls (S451), held until the test fires them, when
  /// given; the decisions run [git] with
  /// [gitEnvironment] too, as a HeldGit's script and its folder (S131),
  /// and read a review's code in [languages] (S162); a land runs
  /// [landGit], as a script that holds one of its steps (S164), and
  /// reaches a checker's host with [landSsh], as a stand-in's (S281), and
  /// GitHub's pull requests with [landGh], as a stand-in's, none unless
  /// given, and waits by [landLook] between two looks for an index's lock, when
  /// given, for a test to hold (S883), each of its calls killed once [landGhWait] passed (S425); a
  /// land's git and its worktrees' run with [tools] too, as `run` gives
  /// them the machine's (S303; ThisMachine .toolEnvironment), and its
  /// runner with [landTemp] as its TMPDIR, when given, the test's own
  /// unless (S456); its runner
  /// is the compiled one, as the service's is (S306). A unit's review
  /// worktree is made by [reviewGit], with [reviewGitEnvironment] too, as
  /// a HeldGit's script and its folder (L335). The roles in [codex]
  /// run on Codex (S190), and each role's frontmatter holds [roleKeys]'
  /// lines for it beside its agent, as `lane: light` (L349). The rows it writes go after the test or group
  /// that started it (S306). Its hc's gateway subscribes again each time
  /// nothing comes from hc for [heartbeatTimeout] ([ChatWorld.start]). The
  /// units hold their rows in [held]'s, made at each start of them, when
  /// given, as those that note each unit looked at (S711). With [outside],
  /// each member's session is read in the file it's in there (S778;
  /// [ChatWorld.start]).
  static Future<UnitWorld> start(
    TestSessionBuilder sessionBuilder, {
    String? team,
    Set<String> codex = const {},
    Map<String, String> roleKeys = const {},
    Duration gather = const Duration(milliseconds: 300),
    DateTime Function()? now,
    HeldTimers? timers,
    String git = 'git',
    Map<String, String> gitEnvironment = const {},
    String landGit = 'git',
    String landSsh = 'ssh',
    String? landGh,
    Duration landGhWait = const Duration(minutes: 2),
    String reviewGit = 'git',
    Map<String, String> reviewGitEnvironment = const {},
    Languages languages = Languages.none,
    Map<String, String> tools = const {},
    String? landTemp,
    Duration heartbeatTimeout = const Duration(seconds: 45),
    Duration compactionLimit = AgentMachine.notSeenWithin,
    MigrationRemakes? remakes,
    bool nightly = false,
    UnitRows Function()? held,
    OutsideSessions? outside,
    Future<void> Function()? landLook,
  }) async {
    // First, so the rows go once all else stopped writing them.
    await _rowsGoAfter(sessionBuilder);
    // The repositories its services write into, its reviews' and lands'
    // worktrees and its pushes: they go after its services close, as a
    // teardown runs after those added after it (S313).
    final repositories = await Directory('/dev/shm').createTemp('repos.');
    addTearDown(() => repositories.delete(recursive: true));
    final roles = await Directory.systemTemp.createTemp('roles.');
    addTearDown(() => roles.delete(recursive: true));
    for (final role in ['implementer', 'reviewer']) {
      await File('${roles.path}/$role.md').writeAsString(
        '---\nagent: ${codex.contains(role) ? 'codex' : 'claude'}\n'
        '${roleKeys[role] ?? ''}---\n'
        'You are the $role.\n',
      );
    }
    Future<T> withSession<T>(Future<T> Function(Session) action) =>
        action(sessionBuilder.build());
    final log = CompactionLog(withSession: withSession);
    await log.start();
    // The chats' services, on a new core, or on the one a server before
    // left with its terminals, as a restart's.
    Future<ChatWorld> chatsOn({FakeHcCore? core, FakeTerminals? terminals}) =>
        ChatWorld.start(
          sessionBuilder,
          roles: Roles(directory: roles.path),
          projects: ProjectService(
            withSession: withSession,
            environment: scratchGit,
          ),
          compactionLine: log.lineAt,
          core: core,
          terminals: terminals,
          heartbeatTimeout: heartbeatTimeout,
          compactionLimit: compactionLimit,
          outside: outside,
        );
    final chats = await chatsOn();
    final directory = await Directory.systemTemp.createTemp('data.');
    addTearDown(() => directory.delete(recursive: true));
    // Each run its lands' runner starts, by its lock, a line each, ended
    // once its services closed, before its folders go (L472): one the test
    // left going, as a check at a gate a failing test never opened, holds
    // its lock, and the wait for it, which the units' close lets go of,
    // still holds the test's process, so its file would never end.
    final runs = '${directory.path}/land-runs';
    UnitWorld? started;
    addTearDown(() async {
      final world = started;
      final noted = File(runs);
      if (world == null || !await noted.exists()) return;
      for (final lock in {...await noted.readAsLines()}) {
        await world.units.landing.stop((
          lock: lock,
          status: '',
          output: '',
        ));
      }
    });
    if (team != null) {
      await File('${directory.path}/team.yaml').writeAsString(team);
    }
    // A land's git and its commands read no configuration of yours, and its
    // login shell no profile of yours. A land never runs inside the workflow
    // that tests it: its dart tests print their expanded report, as here,
    // never GitHub's, which names no failing test to run again (L508).
    final home = await Directory('/dev/shm').createTemp('home.');
    addTearDown(() => home.delete(recursive: true));
    final landEnvironment = {
      ...scratchGit,
      ...tools,
      'HOME': home.path,
      // A land's guard starts a run at once only as the land says (S582),
      // never as the run of these tests was told: empty reads as unset,
      // waiting for room.
      'GUARD_WAIT': '',
      'GIT_AUTHOR_NAME': 'Test',
      'GIT_AUTHOR_EMAIL': 'test@example.com',
      'GIT_COMMITTER_NAME': 'Test',
      'GIT_COMMITTER_EMAIL': 'test@example.com',
      'GITHUB_ACTIONS': 'false',
      'TMPDIR': ?landTemp,
    };
    final compactor = Compactor(
      agents: chats.agents,
      transcripts: chats.transcripts,
      list: chats.list,
      log: log,
    )..start();
    addTearDown(compactor.close);
    final world = UnitWorld._(
      chats,
      directory.path,
      compactor,
      (world) => chatsOn(core: world.core, terminals: world.terminals),
      log,
      sessionBuilder,
      gather,
      now,
      timers,
      landEnvironment,
      git,
      gitEnvironment,
      landGit,
      landSsh,
      landGh,
      landGhWait,
      languages,
      tools,
      // The runner compiled, as the service runs its own (S306): from its
      // sources, each start compiled it again. Each run's lock, its first
      // word, noted first, for its end (L472).
      [
        '/bin/sh',
        '-c',
        'printf "%s\\n" "\$1" >> \'$runs\'; '
            'exec \'${await compiledServer(target: 'bin/land_run.dart')}\' "\$@"',
        'land_run',
      ],
      repositories.path,
      (git: reviewGit, environment: reviewGitEnvironment),
      remakes,
      nightly,
      held,
      landLook,
    );
    world.roles = roles.path;
    await world._startUnits();
    started = world;
    // A new server's start clears what round 3 retired (S367) before a
    // test writes, as a server's first start does with no chats yet.
    await until(
      File('${directory.path}/state/.retired-cleared').existsSync,
      what: 'the start clearing what round 3 retired',
    );
    return world;
  }

  /// Your roles' folder, Ruddr's `roles/`: `implementer.md` and
  /// `reviewer.md`.
  late final String roles;

  /// The chats now: the latest [restartServer]'s.
  ChatWorld chats;

  /// The server's data directory: the units' files and team.yaml.
  final String directory;

  /// The compactor now: the latest [restartServer]'s.
  Compactor compactor;

  /// Starts the chats' services again on [ChatWorld]'s core and terminals.
  final Future<ChatWorld> Function(ChatWorld) _chatsAgain;

  /// The compactions' causes, across restarts.
  final CompactionLog _compactionLog;

  /// The state now, whose items show the units: the latest [restart]'s.
  late StateService state;

  /// The clock its agents date their lines by, the computer's: one behind
  /// the server's is a computer whose clock stepped back once the server did
  /// what they answer (S674).
  DateTime Function() agentClock = DateTime.now;

  /// The units now: the latest [restart]'s.
  late Units units;

  /// The decisions now, which type the units' lines.
  late DecisionService decisions;

  /// The agents' asks to be woken now (S157), which the units' lands fire:
  /// the latest [restart]'s.
  late Wakes wakes;

  /// The members' tests on GitHub's machines now (S679), on the units'
  /// clock and timers: the latest [restart]'s.
  late Tries tries;

  /// The settled rules as rows now (S372), which the units' briefs name
  /// and their lands mark: the latest [restart]'s.
  late RuleRows rows;

  /// The projects' nightlies now (S473), on the units' clock and timers,
  /// when the world was started with them: the latest [restart]'s.
  late Nightlies nightlies;

  /// Whether it runs the projects' nightlies (S473).
  final bool _nightly;

  /// The rows the units hold theirs in, made at each start of them (S711),
  /// when given.
  final UnitRows Function()? _held;

  /// What the units logged, across restarts.
  final logLines = <String>[];

  final TestSessionBuilder _sessionBuilder;
  final Duration _gather;
  final DateTime Function()? _now;
  final HeldTimers? _timers;

  /// Each member's transcript, by its chat, and the turns ended in them.
  final _transcripts = <int, String>{};
  var _turns = 0;

  /// How many of the messages typed into each member, by its chat, its
  /// transcript holds the lines of, as Claude writes one at each it takes.
  final _taken = <int, int>{};

  /// What a land's git and its commands run with.
  final Map<String, String> _landEnvironment;

  /// The git the decisions run, and what it runs with beside the scratch
  /// configuration.
  final String _git;
  final Map<String, String> _gitEnvironment;
  final Languages _languages;

  /// The git a land runs.
  final String _landGit;

  /// The ssh a land reaches a checker's host with (S281).
  final String _landSsh;

  /// The gh a land by pull request runs (S425); null for none.
  final String? _landGh;

  /// How long its gh may take (S425).
  final Duration _landGhWait;

  /// How a land waits between two looks for an index's lock (S883); null for
  /// as long as the units' own does.
  final Future<void> Function()? _landLook;

  /// What a land's git and its worktrees' run with of the machine's
  /// (S303).
  final Map<String, String> _tools;

  /// What starts a land's runner (Landing.runner).
  final List<String> _landRunner;

  /// Where its repositories are made, deleted once its services closed.
  final String _repositories;

  /// The git a unit's review worktree is made by, and what it runs with
  /// beside the scratch configuration and [_tools] (L335).
  final ({String git, Map<String, String> environment}) _reviewGit;

  /// Where its patches' migrations are made again (S496), each
  /// repository's own unless given.
  final MigrationRemakes? _remakes;

  String get teamYaml => '$directory/team.yaml';

  /// Starts the state, the units and the decisions, as `run` does: the
  /// state first, so a unit's item a stop left is whole before a line
  /// goes; the units' writes through [unitSessions] when given. The units
  /// follow the members once [beforeFollow] is done, as one that comes as
  /// the server starts is, and, with their wakes, once [beforeListed] is, as
  /// the chats' list comes out, which has those over read (S1040).
  Future<void> _startUnits({
    WithSession? unitSessions,
    Future<void> Function()? beforeFollow,
    Future<void> Function()? beforeListed,
  }) async {
    Future<T> withSession<T>(Future<T> Function(Session) action) =>
        action(_sessionBuilder.build());
    final state = StateService(
      directory: directory,
      withSession: withSession,
      team: chats.team,
      agents: chats.agents,
      rowOf: chats.list.rowOf,
      now: _now,
    );
    await state.start();
    addTearDown(state.close);
    this.state = state;
    final units = Units(
      withSession: unitSessions ?? withSession,
      team: chats.team,
      files: UnitFiles(directory: directory),
      settings: TeamSettings(path: teamYaml, log: logLines.add),
      worktrees: ReviewWorktrees(
        git: _reviewGit.git,
        environment: {...scratchGit, ..._tools, ..._reviewGit.environment},
        repositoryIn: chats.projects?.repositoryIn,
        remakes: _remakes,
      ),
      landing: Landing(
        git: _landGit,
        ssh: _landSsh,
        gh: _landGh,
        ghWait: _landGhWait,
        environment: _landEnvironment,
        runner: _landRunner,
        // Its gh calls' deadlines are the units' timers too (S451).
        timer: _timers?.create,
        untilNextLook: _landLook,
      ),
      compactor: compactor,
      state: state,
      gather: _gather,
      freshWait: const Duration(seconds: 10),
      held: _held?.call(),
      now: _now,
      timer: _timers?.create,
      log: logLines.add,
    );
    final wakes = units.wakes = Wakes(
      withSession: unitSessions ?? withSession,
      team: chats.team,
      units: units,
      now: _now,
      timer: _timers?.create,
      log: logLines.add,
    );
    // The tries' own reads and writes aren't the units', which
    // [unitSessions] answers, as the rows' below aren't.
    final tries = this.tries = Tries(
      withSession: withSession,
      team: chats.team,
      units: units,
      wakes: wakes,
      now: _now,
      timer: _timers?.create,
      log: logLines.add,
    );
    final decisions = DecisionService(
      directory: directory,
      withSession: withSession,
      team: chats.team,
      agents: chats.agents,
      asks: chats.asks,
      units: units,
      // A team's review reads the units (S131).
      teamUnits: units,
      // An agent's asks to be woken, once fired (S157).
      wakes: wakes,
      // A member's compaction not seen, told to its coordinator (S483).
      notSeen: NotSeenLines(chats.agents)..follow(),
      git: _git,
      environment: {...scratchGit, ..._gitEnvironment},
      languages: _languages,
      // The units' clock and timers, as one server's (S374: a team's row
      // counts the units landed today).
      now: _now,
      timer: _timers?.create,
    );
    // A parked unit's release reads its ruling from them (L205), and a land
    // a page's settled decisions (S373).
    units
      ..rulingOf = decisions.ruling
      ..pageOf = decisions.pages.settledOf;
    // `ruddr team report` reads each member's requests (S357).
    units.tokensOf = chats.transcripts.tokens;
    // The rows, which a brief names and a land marks, after the decisions
    // whose settles start their clocks (S372); their own reads and writes
    // aren't the units', which [unitSessions] answers.
    final rows = units.rows = RuleRows(
      withSession: withSession,
      team: chats.team,
      wake: units.wakeWith,
      decisionIn: decisions.decisionIn,
      decisions: decisions.rowChanges,
      now: _now,
      timer: _timers?.create,
      log: logLines.add,
    );
    await units.start();
    // Each member's row names the unit it's on (A480).
    chats.list.followUnits(units);
    await wakes.start();
    await tries.start();
    await decisions.start();
    // What follows git, which `run` sets off once its list is ready (S545).
    await decisions.follow();
    await rows.start();
    addTearDown(units.close);
    addTearDown(wakes.close);
    addTearDown(decisions.close);
    addTearDown(rows.close);
    addTearDown(tries.close);
    this.units = units;
    this.wakes = wakes;
    // As `run` wires it: whose a wake's turn is, once the server starts (S966).
    chats.transcripts.wakesSince = wakes.askedSince;
    this.decisions = decisions;
    this.rows = rows;
    await beforeFollow?.call();
    final list = beforeListed?.call();
    await [units.follow(after: list), wakes.follow(after: list)].wait;
    tries.follow();
    if (_nightly) {
      final nightlies = this.nightlies = Nightlies(
        withSession: unitSessions ?? withSession,
        units: units,
        now: _now,
        timer: _timers?.create,
        log: logLines.add,
      );
      addTearDown(nightlies.close);
      await nightlies.follow();
    }
  }

  /// Writes [night], a project's night (S473; mechanics only).
  Future<void> nightWas(NightlyRun night) =>
      NightlyRun.db.insertRow(_sessionBuilder.build(), night);

  /// Project [project]'s nights (S473), oldest first.
  Future<List<NightlyRun>> nightsOf(String project) => NightlyRun.db.find(
    _sessionBuilder.build(),
    where: (t) => t.project.equals(project),
    orderBy: (t) => t.id,
  );

  /// Stops the whole server, its chats with its units, runs [whileDown],
  /// and starts it again on the same hc, its terminals and rows, as a
  /// server that stops and starts (S207; mechanics only).
  Future<void> restartServer({Future<void> Function()? whileDown}) async {
    if (_nightly) await nightlies.close();
    await tries.close();
    await rows.close();
    await decisions.close();
    await wakes.close();
    await units.close();
    await state.close();
    await compactor.close();
    await chats.close();
    await whileDown?.call();
    chats = await _chatsAgain(chats);
    compactor = Compactor(
      agents: chats.agents,
      transcripts: chats.transcripts,
      list: chats.list,
      log: _compactionLog,
    )..start();
    addTearDown(compactor.close);
    await _startUnits();
  }

  /// Stops the state, the units and the decisions and starts them again on
  /// the same rows and data directory, as a restart of the server does,
  /// once [whileDown] is done, as what happens while the server is down
  /// (S164); the units follow the members once [beforeFollow] is done, as
  /// what comes as the server starts does, and, with their wakes, once
  /// [beforeListed] is, before which the chats' list isn't out (S1040). Each
  /// query of the units' from then on is given to [told].
  Future<void> restart({
    Future<void> Function()? whileDown,
    Future<void> Function()? beforeFollow,
    Future<void> Function()? beforeListed,
    void Function(String query)? told,
  }) async {
    if (_nightly) await nightlies.close();
    await tries.close();
    await rows.close();
    await decisions.close();
    await wakes.close();
    await units.close();
    await state.close();
    await whileDown?.call();
    await _startUnits(
      unitSessions: told == null
          ? null
          : ToldSessions(_sessionBuilder, told).call,
      beforeFollow: beforeFollow,
      beforeListed: beforeListed,
    );
  }

  /// Starts the units and their wakes again on a database that refuses
  /// each of their actions while [down] holds, as one briefly gone does
  /// (mechanics only).
  Future<void> restartRefusingWhile(bool Function() down) async {
    if (_nightly) await nightlies.close();
    await tries.close();
    await rows.close();
    await decisions.close();
    await wakes.close();
    await units.close();
    await state.close();
    Future<T> refusing<T>(Future<T> Function(Session) action) async {
      if (down()) throw StateError('the database is gone for now');
      return action(_sessionBuilder.build());
    }

    await _startUnits(unitSessions: refusing);
  }

  /// Starts the units and their wakes again on a database that answers
  /// each of their actions once [after] is done after it, which may hold
  /// that answer, as a slow database's (mechanics only).
  Future<void> restartAnsweringAfter(Future<void> Function() after) async {
    if (_nightly) await nightlies.close();
    await tries.close();
    await rows.close();
    await decisions.close();
    await wakes.close();
    await units.close();
    await state.close();
    Future<T> answering<T>(Future<T> Function(Session) action) async {
      final result = await action(_sessionBuilder.build());
      await after();
      return result;
    }

    await _startUnits(unitSessions: answering);
  }

  /// Starts the units again on a database whose writes stop once
  /// [written] holds after one, as the server's process stopping there
  /// does: that write is kept, and the units' every action after it fails
  /// (mechanics only). [restart] then is the server coming back.
  Future<void> restartStoppingWhen(Future<bool> Function() written) async {
    if (_nightly) await nightlies.close();
    await tries.close();
    await rows.close();
    await decisions.close();
    await wakes.close();
    await units.close();
    await state.close();
    var stopped = false;
    Future<T> stopping<T>(Future<T> Function(Session) action) async {
      if (stopped) throw StateError('the server stopped');
      final result = await action(_sessionBuilder.build());
      if (await written()) {
        stopped = true;
        throw StateError('the server stopped');
      }
      return result;
    }

    await _startUnits(unitSessions: stopping);
  }

  /// Starts the units again on a database that stops before its first
  /// action once [stops] holds, as the server's process stopping there
  /// does: that action and every one after it fails (S164; mechanics
  /// only). [restart] then is the server coming back.
  Future<void> restartStoppingBefore(Future<bool> Function() stops) async {
    if (_nightly) await nightlies.close();
    await tries.close();
    await rows.close();
    await decisions.close();
    await wakes.close();
    await units.close();
    await state.close();
    var stopped = false;
    Future<T> stopping<T>(Future<T> Function(Session) action) async {
      if (stopped || await stops()) {
        stopped = true;
        throw StateError('the server stopped');
      }
      return action(_sessionBuilder.build());
    }

    await _startUnits(unitSessions: stopping);
  }

  /// [coordinator]'s lands, as their rows are now, the first called first
  /// (S164).
  Future<List<UnitLand>> landsOf(Teammate coordinator) => UnitLand.db.find(
    _sessionBuilder.build(),
    where: (t) => t.coordinatorChatId.equals(coordinator.chatId),
    orderBy: (t) => t.id,
  );

  /// Adds unit [name] for [implementer], a fix when [fix], built over unit
  /// [over] when given, its brief [brief] when given, else one with the
  /// title [title] and the body [body], hands its one round in with the
  /// patch [patch], and has [reviewer] pass it, with the tests patch
  /// [tests] when given (S513), each resting after, ready for the next
  /// (mechanics only).
  Future<void> passedWith(
    Teammate coordinator,
    Teammate implementer,
    Teammate reviewer,
    String name,
    String patch, {
    String? over,
    String title = 'Reviewed',
    String body = 'Build it.',
    String? brief,
    bool fix = false,
    String? tests,
  }) async {
    await units.add(
      coordinator.token,
      member: memberNameOf(implementer),
      brief: brief ?? briefOf(name, title, body: body),
      over: over,
      fix: fix,
    );
    await watchWith(implementer, 'unit $name is yours');
    await units.done(implementer.token, name, patch, '');
    await endTurn(implementer);
    await watchWith(reviewer, 'unit $name to review, round 1');
    await units.pass(reviewer.token, name, tests: tests);
    await endTurn(reviewer);
  }

  /// A coordinator in a git repository of its own, `app`, with one commit
  /// on main and the file `notes.txt`, so its chat is in that repository's
  /// project: among the world's repositories, which outlive its services, in
  /// a [folder] there when given.
  Future<Teammate> coordinator({String folder = ''}) async {
    final within = await Directory('$_repositories/$folder').create();
    final repository = await gitRepository(within: within.path);
    await File('$repository/notes.txt').writeAsString('first\n');
    for (final args in [
      ['add', 'notes.txt'],
      [
        '-c',
        'user.name=Test',
        '-c',
        'user.email=test@example.com',
        'commit',
        '-q',
        '-m',
        'Notes',
      ],
    ]) {
      final result = await Starts.here.run('git', [
        '-C',
        repository,
        ...args,
      ], environment: scratchGit);
      if (result.exitCode != 0) throw StateError('${result.stderr}');
    }
    return coordinatorIn(chats, cwd: repository);
  }

  /// [coordinator]'s member [name] in [role], started and ready: its first
  /// message went in, its turn ended, and it rests, idle.
  Future<Teammate> member(
    Teammate coordinator,
    String role, {
    required String name,
  }) async {
    final member = await startIn(chats, coordinator, role, name: name);
    await readyIn(chats, member);
    await _sessionOf(member);
    return member;
  }

  /// [coordinator]'s navigator, started as [member] starts one, in the
  /// `navigator` role written into the world's roles, named `navigator`
  /// (S372; mechanics only).
  Future<Teammate> navigator(Teammate coordinator) async {
    await File(
      '$roles/navigator.md',
    ).writeAsString('---\nagent: claude\n---\nYou check the rows.\n');
    return member(coordinator, 'navigator', name: 'navigator');
  }

  /// Files over the world's chats, its threads with it, as `run` wires
  /// them, a file's blame naming the lands of the world's units (S199), its
  /// chats [agents]', as of a server that starts, unless none are given; closed
  /// after the test or group that made it.
  Future<FilesService> files({AgentService? agents}) async {
    final threads = ThreadService(
      directory: directory,
      withSession: chats.withSession,
      agents: chats.agents,
      transcripts: chats.transcripts,
      team: chats.team,
      list: chats.list,
    );
    await threads.start();
    addTearDown(threads.close);
    final files = FilesService(
      projects: chats.projects!,
      agents: agents ?? chats.agents,
      threads: threads,
      teamUnits: units,
      git: ReviewGit(environment: scratchGit),
    );
    addTearDown(files.close);
    return files;
  }

  /// The coordinator's repository.
  String repositoryOf(Teammate coordinator) =>
      chats.agents.chat(coordinator.chatId)!.cwd;

  /// A patch of [coordinator]'s repository that adds [line] to
  /// `notes.txt`, over the lines [over] added before it, as a unit built
  /// over another's patch writes it, written to a file of its own; returns
  /// its path. Made from its worktree [worktree]'s `notes.txt` when given,
  /// else the coordinator's folder's, by git's objects alone ([_treeWith]).
  Future<String> patchAdding(
    Teammate coordinator,
    String line, {
    List<String> over = const [],
    String? worktree,
  }) async {
    final repository = worktree ?? repositoryOf(coordinator);
    final before = await File('$repository/notes.txt').readAsString();
    final folder = await _patchFolder();
    final base = '$before${[for (final added in over) '$added\n'].join()}';
    return _patchBetween(
      repository,
      folder,
      await _treeWith(repository, folder, {'notes.txt': base}),
      await _treeWith(repository, folder, {'notes.txt': '$base$line\n'}),
    );
  }

  /// The path of a Markdown file holding [text], as a member writes a report,
  /// named [name], in a folder of its own that goes after the test or group
  /// that made it.
  Future<String> reportSaying(String text, {String name = 'report.md'}) async {
    final path = '${await _patchFolder()}/$name';
    await File(path).writeAsString(text);
    return path;
  }

  /// A folder of its own for a patch and what it's made from.
  Future<String> _patchFolder() async {
    final folder = await Directory('/dev/shm').createTemp('patch.');
    addTearDown(() => folder.delete(recursive: true));
    return folder.path;
  }

  /// The tree of [repository]'s commit or tree [from], or an empty one with
  /// none, with [files] written in it, each path's text whole, and the
  /// files [removing] names gone. It's made of git's objects alone, from an
  /// index of its own in [folder]:
  ///
  /// - the repository's files and its index stay as they were, so a file
  ///   written back the same never reads as changed by its time, as one
  ///   written a second after git's index noted it does (L524);
  /// - no worktree is added to it, which git makes in steps and every other
  ///   `git worktree add` there reads, the server's own among them, so one
  ///   met half made failed whichever came second (L571).
  Future<String> _treeWith(
    String repository,
    String folder,
    Map<String, String> files, {
    String? from,
    Set<String> removing = const {},
  }) async {
    Future<String> git(List<String> args) =>
        _gitAlone(repository, args, index: '$folder/index');
    await git(['read-tree', from ?? '--empty']);
    for (final MapEntry(key: name, value: text) in files.entries) {
      final file = File('$folder/text');
      await file.writeAsString(text);
      final object = await git([
        'hash-object',
        '-w',
        '--path=$name',
        file.path,
      ]);
      // A file that runs stays one.
      final entry = await git(['ls-files', '-s', '--', name]);
      final mode = entry.isEmpty ? '100644' : entry.split(' ').first;
      await git([
        'update-index',
        '--add',
        '--replace',
        '--cacheinfo',
        '$mode,${object.trim()},$name',
      ]);
    }
    if (removing.isNotEmpty) {
      await git(['rm', '-q', '--cached', '--', ...removing]);
    }
    return (await git(['write-tree'])).trim();
  }

  /// The patch from the tree [from] to the tree [to] of [repository],
  /// written in [folder]; returns its path.
  Future<String> _patchBetween(
    String repository,
    String folder,
    String from,
    String to,
  ) async {
    final path = '$folder/unit.patch';
    await File(path).writeAsString(
      await _gitAlone(repository, ['diff', from, to], index: '$folder/index'),
    );
    return path;
  }

  /// What git prints in [repository] for [args], on the index file [index]
  /// in place of its own. Throws [StateError] when it fails.
  Future<String> _gitAlone(
    String repository,
    List<String> args, {
    required String index,
  }) async {
    final run = await Starts.here.run(
      'git',
      ['-C', repository, ...args],
      environment: {...scratchGit, 'GIT_INDEX_FILE': index},
    );
    if (run.exitCode != 0) throw StateError('${run.stderr}');
    return run.stdout as String;
  }

  /// The lines of the thread of [coordinator]'s project's page on
  /// [topic], each decoded (S131).
  List<Map<String, Object?>> pageThreadOf(Teammate coordinator, String topic) {
    final projectId = chats.agents.chat(coordinator.chatId)!.projectId;
    final file = File('$directory/pages/$projectId/$topic/thread.jsonl');
    if (!file.existsSync()) return [];
    return [
      for (final line in file.readAsLinesSync())
        jsonDecode(line) as Map<String, Object?>,
    ];
  }

  /// A patch of [coordinator]'s repository at its HEAD that writes
  /// [files], each path's text whole, a new one added (S131), and removes
  /// the files [removing] names, written to a file of its own; returns its
  /// path. Made of git's objects alone, so the coordinator's folder and its
  /// worktrees stay as they were ([_treeWith]). Over the files [over]
  /// writes, as a unit built over another's patch makes it (S298): its own
  /// changes alone, on the blobs that one's left.
  Future<String> patchWriting(
    Teammate coordinator,
    Map<String, String> files, {
    Map<String, String> over = const {},
    Set<String> removing = const {},
  }) async {
    final repository = repositoryOf(coordinator);
    final folder = await _patchFolder();
    final base = over.isEmpty
        ? 'HEAD'
        : await _treeWith(repository, folder, over, from: 'HEAD');
    final made = await _treeWith(
      repository,
      folder,
      files,
      from: base,
      removing: removing,
    );
    return _patchBetween(repository, folder, base, made);
  }

  /// Reports [teammate]'s agent [state], as hc does, and waits for the
  /// fleet to show it, even for a moment, as [statusShown] does (L230).
  Future<void> status(Teammate teammate, String state) async {
    await statusShown(chats.agents, chats.terminals, teammate.agent.id, state);
    // Its record takes hc's word after the fleet shows it (S168).
    await chats.agents.until(
      teammate.chatId,
      (record) => record.liveTerminal?.status.name == state,
    );
  }

  /// Gives [teammate]'s session its transcript, whose one turn ended now,
  /// after its first message, which it holds, as Claude's does, so what
  /// was typed went in; and waits for its row to read it.
  Future<void> _sessionOf(Teammate teammate) async {
    final folder = await Directory('/dev/shm').createTemp('session.');
    addTearDown(() => folder.delete(recursive: true));
    final path = '${folder.path}/session.jsonl';
    final took = agentClock().toUtc();
    // Its end comes after the line of what it took, as Claude writes them.
    final at = took.add(const Duration(milliseconds: 1));
    final first = typedInto(teammate).firstOrNull;
    await writeLines(path, [
      if (_codex(teammate)) ...[
        codexSessionMeta('session-${teammate.chatId}', took),
        if (first != null) codexPrompt('prompt-0', first, took),
        codexReply('reply-0', 'Ready.', took),
        codexTokenCount(20000, took),
        codexTurnEnd(at),
      ] else ...[
        if (first != null) claudePrompt('prompt-0', first, took),
        claudeReply('reply-0', 'Ready.', took, tokens: 20000),
        claudeTurnEnd('end-0', at),
      ],
    ]);
    _taken[teammate.chatId] = first == null ? 0 : 1;
    _transcripts[teammate.chatId] = path;
    await chats.labelSession(
      teammate.agent.id,
      sessionId: 'session-${teammate.chatId}',
      path: path,
    );
    await rowRead(
      chats.list,
      teammate.chatId,
      (row) => row.lastTurnEndedAt == at,
    );
  }

  /// Has [teammate]'s agent resume [session], which it keeps at [kept], its
  /// hook naming the file [told] (S778): it writes in [kept] from now on
  /// (mechanics only).
  Future<void> resumesSession(
    Teammate teammate,
    String session, {
    required String kept,
    required String told,
  }) async {
    await File(kept).create(recursive: true);
    _transcripts[teammate.chatId] = kept;
    await sessionStarted(teammate, {
      'session_id': session,
      'transcript_path': told,
      'cwd': '/work',
      'hook_event_name': 'SessionStart',
      'source': 'resume',
    });
    await hcHolds(
      chats.agents.gateway,
      address: teammate.agent.id,
      shows: (terminal) => terminal.labels['ruddr.session'] == session,
    );
  }

  /// Runs Ruddr's SessionStart hook (hooks/on-session-start.sh) as
  /// [teammate]'s agent runs it, on [input], at the clock's time now, and
  /// labels its terminal with what the hook labels it, as hc does: a label
  /// given no value goes (mechanics only).
  Future<void> sessionStarted(
    Teammate teammate,
    Map<String, Object?> input,
  ) async {
    final hooks = await HookRun.create();
    await hooks.run(
      'on-session-start.sh',
      environment: {'RUDDR_AGENT': '1', 'HC_TERMINAL_ID': teammate.agent.id},
      input: input,
      now: agentClock().millisecondsSinceEpoch,
    );
    final record = chats.terminals.records[teammate.agent.id]!;
    final labels = {...(record['labels'] as Map).cast<String, String>()};
    for (final call in await hooks.calls()) {
      if (call case ['hc', 'label', _, ...final pairs]) {
        for (final pair in pairs) {
          final at = pair.indexOf('=');
          final (key, value) = (pair.substring(0, at), pair.substring(at + 1));
          if (value.isEmpty) {
            labels.remove(key);
          } else {
            labels[key] = value;
          }
        }
      }
    }
    record['labels'] = labels;
    chats.terminals.push(teammate.agent.id, 'labels', {'labels': labels});
  }

  /// Whether [teammate]'s agent runs on Codex, as its role says.
  bool _codex(Teammate teammate) =>
      chats.agents.agentOf(teammate.chatId)?.kind == AgentKind.codex;

  /// Ends [teammate]'s turn as Claude or Codex does, its transcript marking
  /// the turn's end after all it was typed, each message's line first, but
  /// a command's, as `/compact`, which no message line records, with a
  /// context of [tokens]; waits for its row to read it, and returns when it
  /// ended.
  Future<DateTime> endTurn(Teammate teammate, {int tokens = 20000}) async {
    final at = await turnEnds(teammate, tokens: tokens);
    await rowRead(
      chats.list,
      teammate.chatId,
      (row) => row.lastTurnEndedAt == at && row.contextTokens == tokens,
    );
    return at;
  }

  /// Writes in [teammate]'s transcript, as Claude does, a reply whose
  /// request read [tokens] at [at], reading nothing (S357; mechanics only).
  Future<void> requestAt(
    Teammate teammate,
    DateTime at, {
    required int tokens,
  }) => appendLines(_transcripts[teammate.chatId]!, [
    claudeReply('request-${++_turns}', 'Read.', at, tokens: tokens),
  ]);

  /// Writes the takes for what [teammate] was typed, leaving its turn open.
  Future<void> takeTyped(Teammate teammate) => appendLines(
    _transcripts[teammate.chatId]!,
    _typedLines(teammate, ++_turns, agentClock().toUtc()),
  );

  /// [teammate]'s Claude runs [command] in its turn, on what it was typed,
  /// its result to come: a pause waits for it there (S699).
  Future<void> runsCommand(Teammate teammate, String command) async {
    await takeTyped(teammate);
    await status(teammate, 'working');
    await appendLines(_transcripts[teammate.chatId]!, [
      claudeCommandCall('call-${++_turns}', command, agentClock().toUtc()),
    ]);
    await chats.list.readToEnd(teammate.chatId);
  }

  /// Writes [teammate]'s turn's end in its transcript as [endTurn] does,
  /// reading nothing, as while the server is down; returns when it ended.
  Future<DateTime> turnEnds(Teammate teammate, {int tokens = 20000}) async {
    final took = agentClock().toUtc();
    final at = took.add(const Duration(milliseconds: 1));
    final n = ++_turns;
    await appendLines(_transcripts[teammate.chatId]!, [
      ..._typedLines(teammate, n, took),
      if (_codex(teammate)) ...[
        codexReply('reply-$n', 'Done.', took),
        codexTokenCount(tokens, took),
        codexTurnEnd(at),
      ] else ...[
        claudeReply('reply-$n', 'Done.', took, tokens: tokens),
        claudeTurnEnd('end-$n', at),
      ],
    ]);
    return at;
  }

  List<String> _typedLines(Teammate teammate, int turn, DateTime took) {
    final typed = typedInto(teammate);
    final from = _taken[teammate.chatId] ?? 0;
    _taken[teammate.chatId] = typed.length;
    final messages = [
      for (final text in typed.skip(from))
        if (text != '/compact' && !text.startsWith('/compact ')) text,
    ];
    return [
      for (final (index, text) in messages.indexed)
        if (_codex(teammate))
          codexPrompt('prompt-$turn-$index', text, took)
        else
          claudePrompt('prompt-$turn-$index', text, took),
    ];
  }

  /// Writes in [teammate]'s transcript, as Claude does, a Bash call that
  /// runs [command] in the background as task [id], as [description] says
  /// when given, and its result's line, now, reading nothing.
  Future<void> taskStarts(
    Teammate teammate,
    String id, {
    required String command,
    String? description,
  }) {
    final at = agentClock().toUtc();
    return appendLines(_transcripts[teammate.chatId]!, [
      claudeBackgroundCall(id, command, at, description: description),
      claudeTaskStarted(id, at),
    ]);
  }

  /// Writes [lines] in [teammate]'s transcript, as its agent's kit
  /// recorded them, each dated now, reading nothing (mechanics only).
  Future<void> recordedLines(Teammate teammate, List<String> lines) {
    final at = agentClock().toUtc().toIso8601String();
    return appendLines(_transcripts[teammate.chatId]!, [
      for (final line in lines)
        jsonEncode({
          ...jsonDecode(line) as Map<String, Object?>,
          'timestamp': at,
        }),
    ]);
  }

  /// Writes in [teammate]'s transcript, as Claude does, task [id]'s notice
  /// taken at rest, and the end of the turn it begins, now, reading
  /// nothing, as while the server is down.
  Future<void> taskEnds(Teammate teammate, String id) async {
    final at = agentClock().toUtc();
    await appendLines(_transcripts[teammate.chatId]!, [
      claudeTaskNotice(id, 'Sleep completed', at),
      claudeTurnEnd('end-$id', at.add(const Duration(milliseconds: 1))),
    ]);
  }

  /// Writes [teammate]'s compaction line in its transcript, as Claude or
  /// Codex does once a `/compact` went in, from [before] to [after] tokens,
  /// and waits for its row to read it.
  Future<void> compactionLine(
    Teammate teammate, {
    required int before,
    required int after,
  }) async {
    final n = ++_turns;
    final at = agentClock().toUtc();
    await appendLines(_transcripts[teammate.chatId]!, [
      if (_codex(teammate)) ...[
        codexCompaction('compaction-$n', at),
        codexTokenCount(after, at),
      ] else
        claudeCompaction(
          'compaction-$n',
          at,
          trigger: 'manual',
          before: before,
          after: after,
        ),
    ]);
    await until(
      () => chats.list.rowOf(teammate.chatId)?.contextTokens == after,
    );
  }

  /// Each compaction line in [teammate]'s chat, as its page reads it: its
  /// cause, and the context before and after it.
  Future<List<(CompactionCause?, int?, int?)>> compactionLinesOf(
    Teammate teammate,
  ) async => [
    for (final item in (await chats.streams.page(teammate.chatId)).items)
      if (item.kind == ChatItemKind.compaction)
        (item.compactionCause, item.contextBefore, item.contextAfter),
  ];

  /// Has each agent compact as Claude does once `/compact` is typed in:
  /// once its row says it compacts, hc tells it working, then idle
  /// (mechanics only).
  void compactOnCommand() {
    chats.terminals.answeringSend = (terminal, text) {
      if (text != '/compact') return;
      final chatId = chats.agents.agents[terminal]!.chatId;
      unawaited(() async {
        await until(() => chats.list.rowOf(chatId)?.compactingSince != null);
        await statusShown(chats.agents, chats.terminals, terminal, 'working');
        chats.terminals.status(terminal, 'idle');
      }());
    };
  }

  /// The messages the server typed into [teammate]'s agent, in order.
  List<String> typedInto(Teammate teammate) => [
    for (final (terminal, text, _) in sends(chats.core))
      if (terminal == teammate.agent.id) text! as String,
  ];

  /// The `<ruddr-watch>` messages typed into [teammate]'s agent, each as
  /// its lines between the tags.
  List<List<String>> watchesOf(Teammate teammate) => [
    for (final text in typedInto(teammate))
      if (text.startsWith('<ruddr-watch>\n'))
        text
            .substring(
              '<ruddr-watch>\n'.length,
              text.length - '\n</ruddr-watch>'.length,
            )
            .split('\n'),
  ];

  /// Waits until [teammate] was typed a `<ruddr-watch>` message holding a
  /// line that starts with [start], and returns that message's lines; for
  /// as long as a test waits ([hangAfter]), as a test process beside others
  /// can stall for seconds (a 300 ms gather's timer once fired 3.7 s late).
  Future<List<String>> watchWith(Teammate teammate, String start) async {
    List<String>? found() => watchesOf(
      teammate,
    ).where((lines) => lines.any((line) => line.startsWith(start))).firstOrNull;
    await until(() => found() != null);
    return found()!;
  }

  /// Waits, as [watchWith] does, until a watch typed into [teammate] holds
  /// its unit's line that starts with [start], and returns that line's own
  /// lines as the watch held them: its first and those it carries under
  /// it, whatever wakes were gathered with it (S80).
  Future<List<String>> lineIn(Teammate teammate, String start) async {
    final watch = await watchWith(teammate, start);
    final rows = await UnitLine.db.find(
      _sessionBuilder.build(),
      where: (t) => t.chatId.equals(teammate.chatId),
      orderBy: (t) => t.id,
    );
    final own = rows.lastWhere((row) => row.line.startsWith(start)).line;
    final at = watch.indexWhere((line) => line.startsWith(start));
    final end = at + own.split('\n').length;
    return watch.sublist(at, end > watch.length ? watch.length : end);
  }

  /// Waits until what the units asked of [teammate]'s record as they
  /// looked at it at its latest move, a resume among it, is stored or
  /// refused (mechanics only): they look at a member as each of its moves
  /// is told, and ask in its record's turn, so Cancel asked after it,
  /// which neither a paused nor a resuming record takes, is answered after
  /// theirs.
  Future<void> lookedAt(Teammate teammate) async {
    await chats.agents.ask(teammate.chatId, const CancelPause());
  }

  /// [coordinator]'s unit [name]'s row now.
  Future<TeamUnit> unitOf(Teammate coordinator, String name) async =>
      (await TeamUnit.db.findFirstRow(
        _sessionBuilder.build(),
        where: (t) =>
            t.coordinatorChatId.equals(coordinator.chatId) &
            t.name.equals(name),
      ))!;

  /// Gives [coordinator]'s team [count] units more just as its unit [name]
  /// stands, each by a name of its own, as months of them leave (mechanics only).
  Future<void> manyAs(Teammate coordinator, String name, int count) async {
    final unit = await unitOf(coordinator, name);
    await TeamUnit.db.insert(_sessionBuilder.build(), [
      for (var number = 1; number <= count; number++)
        unit.copyWith(id: null, name: '$name.$number'),
    ]);
  }

  /// Rewrites the note of [coordinator]'s unit [name]'s last done, or of its
  /// last step of [kind], as [note], as a server from before S373 kept a done
  /// whose `Leaves:` and `Changes:` lines it never read, or one from before
  /// S721 a line naming a unit dropped since (mechanics only).
  Future<void> doneNoted(
    Teammate coordinator,
    String name,
    String note, {
    UnitStepKind kind = UnitStepKind.done,
  }) async {
    final unit = await unitOf(coordinator, name);
    final session = _sessionBuilder.build();
    final done = (await UnitStep.db.find(
      session,
      where: (t) => t.unitId.equals(unit.id!) & t.kind.equals(kind),
      orderBy: (t) => t.id,
    )).last;
    await UnitStep.db.updateRow(session, done.copyWith(text: note));
  }

  /// [coordinator]'s unit [name]'s steps, oldest first, as (kind, by).
  Future<List<(UnitStepKind, String)>> stepsOf(
    Teammate coordinator,
    String name,
  ) async {
    final unit = await unitOf(coordinator, name);
    return [
      for (final step in await UnitStep.db.find(
        _sessionBuilder.build(),
        where: (t) => t.unitId.equals(unit.id!),
        orderBy: (t) => t.id,
      ))
        (step.kind, step.by),
    ];
  }

  /// The file [path] of [coordinator]'s units' folder, relative to it,
  /// as it is now; null when it's not there.
  String? fileOf(Teammate coordinator, String path) {
    final file = File('$directory/units/${coordinator.chatId}/$path');
    return file.existsSync() ? file.readAsStringSync() : null;
  }

  /// Member [member]'s queue in [coordinator]'s team as `ruddr agent ls`
  /// gives it, from the rows: its unit in hand, then the rest, by name.
  Future<List<String>> queueOf(Teammate coordinator, String member) async {
    final view = units
        .withWork(await chats.team.list(coordinator.token))
        .firstWhere((view) => view.name == member);
    return [?view.unit, ...?view.queue];
  }

  /// The folder of [coordinator]'s state item [block], in the data
  /// directory, which holds its versions.
  String itemFolderOf(Teammate coordinator, String block) {
    final chat = chats.agents.chat(coordinator.chatId)!;
    return '$directory/state/${chat.projectId}/${chat.id}/$block';
  }

  /// The line [coordinator]'s state item [block] says now, as its folder's
  /// latest version holds it, read at once, as from a hook that can't
  /// wait (mechanics only); null for none.
  String? itemLineOf(Teammate coordinator, String block) {
    final folder = Directory(itemFolderOf(coordinator, block));
    if (!folder.existsSync()) return null;
    final versions = [
      for (final entry in folder.listSync())
        if (RegExp(r'/v([0-9]+)\.md$').firstMatch(entry.path) case final match?)
          (int.parse(match[1]!), entry.path),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    if (versions.isEmpty) return null;
    return File(versions.last.$2).readAsLinesSync().first.trim();
  }

  /// What the app gets of [coordinator]'s state item [block] now, as its
  /// stream's snapshot has it.
  Future<StateBlockView> viewOf(Teammate coordinator, String block) async {
    final snapshot = await state.watch(coordinator.chatId).first;
    return snapshot.blocks!.singleWhere((view) => view.block == block);
  }

  /// What the app gets of [coordinator]'s state, as it comes: the stream's
  /// snapshot first, waited for, then each change. Followed until the test
  /// ends.
  Future<List<StateEvent>> watching(Teammate coordinator) async {
    final events = <StateEvent>[];
    final subscription = state.watch(coordinator.chatId).listen(events.add);
    addTearDown(subscription.cancel);
    await until(() => events.isNotEmpty);
    return events;
  }

  /// A device's stream of the chats' models (S154), the app's way to their
  /// state, built over [chats] and [state] as they are now, with
  /// [decisions], as `run` wires them. With [recentUnits], its app takes a
  /// team's units of the last day alone (S924). Stopped after the test or
  /// group that opened it.
  ModelStream models({bool recentUnits = false}) =>
      ModelStream(chatModels().watch(recentUnits: recentUnits));

  /// The chats' models, as [models]' stream is built over them, for more
  /// than one stream of theirs. Closed after the test or group.
  ChatModels chatModels() {
    final models = ChatModels(
      agents: chats.agents,
      list: chats.list,
      transcripts: chats.transcripts,
      decisions: decisions,
      state: state,
    )..start();
    addTearDown(models.close);
    return models;
  }

  /// The names of what [coordinator]'s units' folder holds now, files and
  /// folders alike.
  List<String> filesOf(Teammate coordinator) {
    final folder = Directory('$directory/units/${coordinator.chatId}');
    if (!folder.existsSync()) return const [];
    return [
      for (final entry in folder.listSync())
        entry.path.substring(entry.path.lastIndexOf('/') + 1),
    ];
  }

  /// The file [path] of [coordinator]'s repository, relative to it, as it
  /// is now; null when it's not there.
  String? fileIn(Teammate coordinator, String path) {
    final file = File('${repositoryOf(coordinator)}/$path');
    return file.existsSync() ? file.readAsStringSync() : null;
  }

  /// What git prints in [repository] for [args], trimmed. Throws
  /// [StateError] when it fails (mechanics only).
  Future<String> git(String repository, List<String> args) async {
    final result = await Starts.here.run('git', [
      '-C',
      repository,
      ...args,
    ], environment: _landEnvironment);
    if (result.exitCode != 0) throw StateError('${result.stderr}');
    return '${result.stdout}'.trim();
  }

  /// Commits [files], each path's text whole, on [coordinator]'s branch,
  /// as its main holds them from then on (mechanics only).
  Future<void> commitWriting(
    Teammate coordinator,
    Map<String, String> files,
  ) async {
    final repository = repositoryOf(coordinator);
    for (final MapEntry(key: name, value: text) in files.entries) {
      final file = File('$repository/$name');
      await file.parent.create(recursive: true);
      await file.writeAsString(text);
    }
    await git(repository, ['add', ...files.keys]);
    await git(repository, [
      '-c',
      'user.name=Test',
      '-c',
      'user.email=test@example.com',
      'commit',
      '-q',
      '-m',
      'Lay ${files.keys.join(', ')} out',
    ]);
  }

  /// A bare repository, [coordinator]'s repository's `origin`, which takes
  /// its main as it is now, among the world's repositories, which outlive
  /// its services; returns its path.
  Future<String> remoteOf(Teammate coordinator) async {
    final folder = await Directory(_repositories).createTemp('remote.');
    final remote = '${folder.path}/app.git';
    await git(folder.path, ['init', '-q', '--bare', remote]);
    final repository = repositoryOf(coordinator);
    await git(repository, ['remote', 'add', 'origin', remote]);
    await git(repository, ['push', '-q', 'origin', 'main']);
    return remote;
  }

  /// The lines that woke [coordinator], told or not, in the order they
  /// came.
  Future<List<String>> wakesOf(Teammate coordinator) async => [
    for (final line in await UnitLine.db.find(
      _sessionBuilder.build(),
      where: (t) => t.chatId.equals(coordinator.chatId) & t.wakes.equals(true),
      orderBy: (t) => t.id,
    ))
      line.line,
  ];

  /// The lines that woke [coordinator] as [wakesOf] reads them, but each
  /// that says a member rests with nothing to start (S439), for a test of
  /// what else wakes it.
  Future<List<String>> wakesButRestsOf(Teammate coordinator) async => [
    for (final line in await wakesOf(coordinator))
      if (!_rest.hasMatch(line)) line,
  ];

  static final _rest = RegExp(
    r'^\S+ rests with (no unit$|nothing to start: )',
  );

  /// Adds unit [name] for [implementer], both resting, then hands it on to
  /// [reviewer] round after round until its round [round]'s review is
  /// handed to the reviewer: each round before it given back with the
  /// findings `blocker: round <n>. meets: the owner sees round <n>.`, a
  /// blocker that holds on any round (S310; team/p15 A), mechanics only.
  Future<void> inReview(
    Teammate coordinator,
    Teammate implementer,
    Teammate reviewer,
    String name, {
    required int round,
  }) async {
    await units.add(
      coordinator.token,
      member: memberNameOf(implementer),
      brief: briefOf(name, 'Reviewed'),
    );
    await watchWith(implementer, 'unit $name is yours');
    for (var n = 1; n <= round; n++) {
      await units.done(
        implementer.token,
        name,
        await patchAdding(coordinator, '$name round $n'),
        '',
      );
      await endTurn(implementer);
      await watchWith(reviewer, 'unit $name to review, round $n');
      if (n < round) {
        await units.findings(
          reviewer.token,
          name,
          'blocker: round $n. meets: the owner sees round $n.',
        );
        await endTurn(reviewer);
        await watchWith(implementer, 'unit $name findings, round $n');
      }
    }
  }

  /// Deletes [teammate]'s chat as your Delete does, each service the
  /// world runs forgetting it, its units' too (mechanics only).
  Future<void> delete(Teammate teammate) => _deletes().delete(teammate.chatId);

  /// [coordinator], which has no session yet, names one, whose first turn
  /// took what it was typed and ended (mechanics only).
  Future<void> firstTurnEnds(Teammate coordinator) => _sessionOf(coordinator);

  /// Waits until [teammate]'s agent is paused, its terminal ended.
  Future<void> untilPaused(Teammate teammate) => until(
    () => chats.agents.recordOf(teammate.chatId)?.stand is Paused,
    what: 'its pause',
  );

  /// Pause all and Resume all over the chats, as `run` wires them.
  Pauses pausesNow() {
    final pauses = Pauses(
      agents: chats.agents,
      list: chats.list,
      compactor: compactor,
      team: chats.team,
      logLine: logLines.add,
    );
    addTearDown(pauses.close);
    return pauses;
  }

  /// Your housekeeping over the world's chats and units as `run` wires it
  /// (S358): a member's rename renames its units with it (S525). Its
  /// projects' renames keep no agent's files (mechanics only).
  Housekeeping house() {
    final pauses = pausesNow();
    final deletes = _deletes();
    return Housekeeping(
      team: chats.team,
      agents: chats.agents,
      pauses: pauses,
      deletes: deletes,
      list: chats.list,
      projects: chats.projects!,
      archives: ProjectArchives(
        projects: chats.projects!,
        agents: chats.agents,
        pauses: pauses,
      ),
      projectDeletes: ProjectDeletes(
        projects: chats.projects!,
        agents: chats.agents,
        chats: deletes,
        decisions: decisions,
      ),
      renames: ProjectRenames(
        projects: chats.projects!,
        agents: chats.agents,
        pauses: pauses,
        keeps: AgentKeeps(),
      ),
      units: units,
      log: logLines.add,
    );
  }

  /// The world's Delete, as `run` wires it.
  ChatDeletes _deletes() => ChatDeletes(
    agents: chats.agents,
    list: chats.list,
    transcripts: chats.transcripts,
    state: state,
    units: units,
    asks: chats.asks,
    wakes: wakes,
    decisions: decisions,
  );

  /// The lines of your housekeeping the server keeps for [teammate]'s
  /// chat (S358), oldest first: each one's kind, the name the chat it
  /// changed showed, that chat, and its text.
  Future<List<(ChatItemKind, String?, int?, String?)>> houseLinesOf(
    Teammate teammate,
  ) async => [
    for (final line in await HouseLine.db.find(
      _sessionBuilder.build(),
      where: (t) => t.chatId.equals(teammate.chatId),
      orderBy: (t) => t.id,
    ))
      (line.kind, line.toName, line.toChatId, line.text),
  ];

  /// [teammate]'s name in its team.
  String memberNameOf(Teammate teammate) =>
      chats.agents.chat(teammate.chatId)!.memberName!;
}

/// The units' timers, each held until the test fires it, whatever its
/// clock reads then (mechanics only).
final class HeldTimers {
  final _made = <_HeldTimer>[];

  /// A timer for [duration] that runs [callback] once fired, as the units
  /// make theirs.
  Timer create(Duration duration, void Function() callback) {
    final timer = _HeldTimer(duration, callback);
    _made.add(timer);
    return timer;
  }

  /// What each timer neither fired nor cancelled was set for.
  List<Duration> get running => [
    for (final timer in _made)
      if (timer.isActive) timer.duration,
  ];

  /// Fires every timer running, none when none runs.
  void fireAll() {
    for (final timer in [..._made]) {
      if (timer.isActive) timer.fire();
    }
  }

  /// Fires each timer running that was set for [duration] (S281), none
  /// when none was.
  void fireFor(Duration duration) {
    for (final timer in [..._made]) {
      if (timer.isActive && timer.duration == duration) timer.fire();
    }
  }

  /// Fires each timer running that was set for [duration] or less, as that
  /// long passes for them (L590).
  void fireWithin(Duration duration) {
    for (final timer in [..._made]) {
      if (timer.isActive && timer.duration <= duration) timer.fire();
    }
  }

  /// Fires the one timer running. Throws [StateError] when none, or more
  /// than one, runs.
  void fire() {
    final running = [
      for (final timer in _made)
        if (timer.isActive) timer,
    ];
    if (running.length != 1) {
      throw StateError('${running.length} of the units\' timers run, not one');
    }
    running.single.fire();
  }
}

final class _HeldTimer implements Timer {
  _HeldTimer(this.duration, this._callback);

  final Duration duration;
  final void Function() _callback;
  var _active = true;
  var _tick = 0;

  void fire() {
    _active = false;
    _tick++;
    _callback();
  }

  @override
  void cancel() => _active = false;

  @override
  bool get isActive => _active;

  @override
  int get tick => _tick;
}

/// Deletes, after the test or group that calls it, the rows the app's
/// tables gain from now on, each table's past the id it holds now
/// (S306; mechanics only). A file's scenarios share its database, and the
/// units' start asks git of each team and land it finds there, so a world
/// that left its rows would make every scenario after it start on them
/// all: the next starts on its own team, as its Given says.
Future<void> _rowsGoAfter(TestSessionBuilder sessionBuilder) async {
  final session = sessionBuilder.build();
  final module = Protocol().getModuleName();
  final last = <String, int>{};
  for (final table in Protocol.targetTableDefinitions) {
    if (table.module != module) continue;
    final rows = await session.db.unsafeQuery(
      'SELECT MAX(id) FROM "${table.name}"',
    );
    last[table.name] = (rows.first.first as int?) ?? 0;
  }
  addTearDown(() async {
    final session = sessionBuilder.build();
    // Their foreign keys cascade or set null, so any order deletes.
    for (final MapEntry(key: table, value: id) in last.entries) {
      await session.db.unsafeExecute('DELETE FROM "$table" WHERE id > $id');
    }
  });
}

/// The first 12 characters of the sha256 of the patch at [path], as a done
/// prints it (mechanics only).
String shortShaOf(String path) =>
    sha256.convert(File(path).readAsBytesSync()).toString().substring(0, 12);

/// A brief for unit [name], titled [title]: its first line names it.
String briefOf(String name, String title, {String body = 'Build it.'}) =>
    '- **$name. $title** (a made-up unit)\n  $body';

/// Our settings for these tests: the server-implementer's units in the
/// standard lane, reviewed by the server-reviewer, the light-implementer's
/// in the light lane, no compaction, and no stall.
const quietTeam = '''
lanes:
  light: { review: coordinator }
  standard: { review: reviewer, wake: [pass, third round], repeats: park }
members:
  server-implementer: { lane: standard, reviewer: server-reviewer }
  light-implementer: { lane: light }
compact:
  reviewer: never
  implementer: never
stall: never
''';
