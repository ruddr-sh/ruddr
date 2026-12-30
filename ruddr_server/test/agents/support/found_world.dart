import 'dart:async';

import 'package:ruddr_server/src/agents/found_agents.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/projects/repositories.dart';
import 'package:test/test.dart';

import '../../chats/support/chat_world.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../team/support/team_support.dart';
import 'fake_proc.dart';
import 'outside_homes.dart';

/// The scratch homes, the projects, the chats, and the sessions found in
/// them, as Bring in's list and New project's folders read them (S126,
/// S174), with git's answers on remotes held while a test says; git is
/// [git], the executable, and your home, for the projects, [home].
final class FoundWorld {
  FoundWorld._(this.homes, this.projects, this.chats, this.git, this.found);

  static Future<FoundWorld> start(
    TestSessionBuilder sessionBuilder, {
    String git = 'git',
    String? home,
  }) async {
    final proc = await FakeProc.create();
    final homes = await OutsideHomes.create();
    final outside = OutsideSessions(
      homes: {AgentKind.claude: homes.claude, AgentKind.codex: homes.codex},
      system: proc.reader,
    );
    final projects = ProjectService(
      withSession: <T>(action) => action(sessionBuilder.build()),
      git: git,
      home: home,
      environment: scratchGit,
    );
    final chats = await ChatWorld.start(
      sessionBuilder,
      projects: projects,
      outside: outside,
    );
    final held = HeldRemotes(projects.repositories);
    final found = FoundAgents(
      agents: chats.agents,
      outside: outside,
      projects: projects,
      repositories: held,
    );
    // Before the folders and the chats go: the reads that run end.
    addTearDown(() async {
      held.release();
      await found.readFolders().catchError((Object _) {});
      await found.readFound().catchError((Object _) {});
    });
    return FoundWorld._(homes, projects, chats, held, found);
  }

  final OutsideHomes homes;
  final ProjectService projects;
  final ChatWorld chats;
  final HeldRemotes git;
  final FoundAgents found;
  final _folders = <String, String>{};

  /// A new git repository named [name], with a Claude session [id] in it
  /// written at [hour] on 2026-11-19; its folder.
  Future<String> session(String id, String name, {required int hour}) async {
    final folder = _folders[name] = await gitRepository(name: name);
    await homes.claudeSession(
      id,
      cwd: folder,
      at: DateTime.utc(2026, 11, 19, hour),
    );
    return folder;
  }

  /// The folder of the repository [session] made named [name].
  String folder(String name) => _folders[name]!;
}

/// What git says of the found sessions' folders, as [Repositories] reads
/// it, its answers on remotes waiting while the test holds them: a read
/// asks for the remotes of the repositories it found, once it knows them,
/// and ends after.
final class HeldRemotes implements Repositories {
  HeldRemotes(this._git);

  final Repositories _git;
  Completer<void>? _held;
  var _asked = Completer<void>();

  /// Holds every answer on remotes from now on, until [release].
  void hold() {
    _held ??= Completer<void>();
    _asked = Completer<void>();
  }

  /// When a read first asked for remotes since [hold].
  Future<void> get asked => _asked.future;

  /// Lets every answer held go, and those after it.
  void release() {
    _held?.complete();
    _held = null;
  }

  @override
  String get git => _git.git;

  @override
  Map<String, String>? get environment => _git.environment;

  @override
  Future<Repository?> of(String folder) => _git.of(folder);

  @override
  Future<Repository?> saidOf(String folder) => _git.saidOf(folder);

  @override
  Future<Set<String>?> remotesOf(String folder) async {
    await _answered();
    return _git.remotesOf(folder);
  }

  @override
  Future<Map<String, List<String>>?> remotesByName(String folder) async {
    await _answered();
    return _git.remotesByName(folder);
  }

  /// Once an answer on remotes may go: now, unless they're held.
  Future<void> _answered() async {
    if (_held case final held?) {
      if (!_asked.isCompleted) _asked.complete();
      await held.future;
    }
  }

  @override
  Future<String?> firstCommitOf(String folder) => _git.firstCommitOf(folder);

  @override
  Future<bool> isOn(String folder, String commit) => _git.isOn(folder, commit);

  @override
  Future<String?> gitHubOf(String folder) => _git.gitHubOf(folder);
}
