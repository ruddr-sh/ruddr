import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/antigravity/antigravity_keeps.dart';
import 'package:ruddr_server/src/antigravity/antigravity_sessions.dart';
import 'package:ruddr_server/src/codex/codex_keeps.dart';
import 'package:ruddr_server/src/claude/claude_keeps.dart';
import 'package:ruddr_server/src/claude/claude_sessions.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/github/github_client.dart';
import 'package:ruddr_server/src/grok/grok_keeps.dart';
import 'package:ruddr_server/src/projects/agent_keeps.dart';
import 'package:ruddr_server/src/projects/folder_work.dart';
import 'package:ruddr_server/src/projects/project_archives.dart';
import 'package:ruddr_server/src/projects/project_renames.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:ruddr_server/src/threads/thread_service.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../../antigravity/support/antigravity_summaries.dart';
import '../../chats/support/chat_world.dart' show scratchGit;
import '../../chats/support/compaction_world.dart'
    show
        claudePrompt,
        claudeReply,
        claudeTurnEnd,
        codexPrompt,
        codexReply,
        codexTurnEnd;
import '../../chats/support/pause_world.dart';
import '../../chats/support/relaunch_fixtures.dart' show antigravityStep;
import '../../grok/support/grok_lines.dart';
import '../../grok/support/grok_records.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../team/support/team_support.dart' show tokenOf;
import '../../transcripts/support/fixtures.dart' show appendLines, writeLines;
import 'github_projects.dart' show addRemotes;
import 'places_beside.dart';

/// A project to rename, as `run` wires a rename (S129; agents.md,
/// Rename): its folder a git repository with one commit, in a scratch
/// parent of its own on one file system with the rest; Claude's home, its
/// config and its temporary folder, Codex's, Grok's and Antigravity's
/// homes, in scratch folders there, none of yours; a pause world whose
/// chats join their folders'
/// projects, its fake core loading a resumed session from those homes; and
/// the renames, which count the server's work in a folder ([work]) of
/// their own. [events] holds what the projects' stream told from its
/// snapshot on, which comes before the start returns. Stopped after the
/// test or group that started it.
final class RenameWorld {
  RenameWorld._(
    this.chats,
    this.projects,
    this.renames,
    this.work,
    this.parent,
    this.folder,
    this.projectId,
    this.claudeHome,
    this.claudeConfig,
    this.claudeTemp,
    this.codexHome,
    this.grokHome,
    this.antigravityHome,
    this.teamSettings,
    this.events,
    this.threads,
    this.archives,
  );

  /// Starts the services, with project [name] made of its folder, `name`
  /// in the scratch parent, before any chat runs there; [roles] are the
  /// roles a team starts members in, and [sessionWithin] how long after
  /// its terminal started an agent may report its session. With
  /// [decisions], the chats' world runs the decisions' service, which a
  /// chat's delete needs (PauseWorld.start). The renames run [git]. The
  /// server reaches a folder as Windows names it where [fromWindows] says
  /// (L697), and none without it. The projects ask [gitHub], when given, and the
  /// folder has [remotes], each `owner/name` on GitHub by its name, as the project
  /// is made of it.
  static Future<RenameWorld> start(
    TestSessionBuilder builder, {
    required String name,
    Roles? roles,
    Duration sessionWithin = const Duration(minutes: 1),
    bool decisions = false,
    String git = 'git',
    Future<String?> Function(String windows)? fromWindows,
    GitHubClient? gitHub,
    Map<String, String> remotes = const {},
  }) async {
    final scratch = await Directory('/dev/shm').createTemp('rename.');
    addTearDown(() => scratch.delete(recursive: true));
    final root = await scratch.resolveSymbolicLinks();
    final parent = '$root/work';
    final folder = '$parent/$name';
    await Directory(folder).create(recursive: true);
    await RenameWorld.git(folder, ['init', '-q']);
    await RenameWorld.git(folder, [
      'commit',
      '-q',
      '--allow-empty',
      '-m',
      'One',
    ]);
    await addRemotes(folder, remotes);
    final claudeHome = '$root/claude';
    final claudeConfig = '$root/claude.json';
    final claudeTemp = '$root/tmp/claude-1000';
    final codexHome = '$root/codex';
    final grokHome = '$root/grok';
    final antigravityHome = '$root/antigravity';
    final teamSettings = '$root/team.yaml';
    for (final made in [
      claudeHome,
      claudeTemp,
      codexHome,
      grokHome,
      antigravityHome,
    ]) {
      await Directory(made).create(recursive: true);
    }
    Future<T> withSession<T>(Future<T> Function(Session) action) =>
        action(builder.build());
    final projects = ProjectService(
      withSession: withSession,
      environment: scratchGit,
      gitHub: gitHub,
      fromWindows: fromWindows ?? (_) async => null,
    );
    await projects.start();
    final made = await projects.make(folder, name: name);
    final outside = OutsideSessions(
      homes: {
        AgentKind.claude: claudeHome,
        AgentKind.codex: codexHome,
        AgentKind.grok: grokHome,
        AgentKind.antigravity: antigravityHome,
      },
    );
    final chats = await PauseWorld.start(
      builder,
      projects: projects,
      outside: outside,
      roles: roles,
      sessionWithin: sessionWithin,
      decisions: decisions,
    );
    chats.terminals.outside = outside;
    // The chats' threads, whose Files' notes move with a rename (S132).
    final threads = ThreadService(
      directory: '$root/data',
      withSession: withSession,
      agents: chats.agents,
      transcripts: chats.transcripts,
      team: chats.team,
      list: chats.list,
    );
    await threads.start();
    addTearDown(threads.close);
    final work = FolderWork();
    final places = placesBeside(projects, parent);
    final renames = ProjectRenames(
      places: places,
      projects: projects,
      agents: chats.agents,
      pauses: chats.pauses,
      keeps: AgentKeeps(
        agents: [
          ClaudeKeeps(
            home: claudeHome,
            config: claudeConfig,
            temp: claudeTemp,
            log: chats.logLines.add,
          ),
          CodexKeeps(home: codexHome, log: chats.logLines.add),
          GrokKeeps(home: grokHome, log: chats.logLines.add),
          AntigravityKeeps(home: antigravityHome, log: chats.logLines.add),
        ],
      ),
      work: work,
      teamSettings: teamSettings,
      threads: threads,
      pages: chats.decisions?.pages,
      git: git,
      environment: scratchGit,
      log: chats.logLines.add,
    );
    final events = <ProjectEvent>[];
    final told = projects.watch().listen(events.add);
    addTearDown(told.cancel);
    // The stream tells its changes only once its snapshot is out, which
    // reads every project first: a rename's before then goes untold.
    await until(
      () => events.isNotEmpty,
      what: 'the projects\' snapshot',
    );
    return RenameWorld._(
      chats,
      projects,
      renames,
      work,
      parent,
      folder,
      made.id,
      claudeHome,
      claudeConfig,
      claudeTemp,
      codexHome,
      grokHome,
      antigravityHome,
      teamSettings,
      events,
      threads,
      ProjectArchives(
        projects: projects,
        agents: chats.agents,
        pauses: chats.pauses,
        log: chats.logLines.add,
      ),
    );
  }

  final PauseWorld chats;
  final ProjectService projects;
  final ProjectRenames renames;

  /// The server's work in the folders, which a rename waits for.
  final FolderWork work;

  /// The project's folder's parent, and the project's folder.
  final String parent;
  final String folder;

  final int projectId;

  /// Claude's home, its config and its temporary folder, `claude-<uid>`.
  final String claudeHome;
  final String claudeConfig;
  final String claudeTemp;

  /// Codex's home.
  final String codexHome;

  /// Grok's home, `~/.grok`'s, and Antigravity's,
  /// `~/.gemini/antigravity-cli`'s.
  final String grokHome;
  final String antigravityHome;

  /// The team's settings, `team.yaml`, which no world writes: a test
  /// that needs them does.
  final String teamSettings;

  /// What the projects' stream told, from the world's start.
  final List<ProjectEvent> events;

  /// The chats' threads (S94), Files' notes on lines among them (S132).
  final ThreadService threads;

  /// The projects' Archive and Reopen (S837), following the chats once
  /// started.
  final ProjectArchives archives;

  /// The project as the projects' stream last told it.
  ProjectView get told => [
    for (final event in events) ...[...?event.projects, ?event.project],
  ].lastWhere((project) => project.id == projectId);

  /// Whether chat [chatId] is archived.
  bool isArchived(int chatId) => chats.agents.rowOf(chatId)?.archivedAt != null;

  /// Claude's folder for [path], under its home's `projects/`.
  String claudeFolderOf(String path) =>
      '$claudeHome/projects/${ClaudeSessions.projectOf(path)}';

  /// Claude's folder of scratchpads for [path], under its temporary
  /// folder.
  String scratchpadsOf(String path) =>
      '$claudeTemp/${ClaudeSessions.projectOf(path)}';

  /// Launches Claude in [cwd], the project's folder unless given, on
  /// [model] at [effort], reporting [session], its transcript in Claude's
  /// folder for [cwd] with one turn that ended, hc saying it's idle once
  /// its row read that turn's end. Returns its agent.
  Future<AgentView> claude({
    required String session,
    required String model,
    required String effort,
    String? cwd,
  }) async {
    final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
    final place = cwd ?? folder;
    return _launch(
      AgentKind.claude,
      cwd: place,
      model: model,
      effort: effort,
      session: session,
      path: '${claudeFolderOf(place)}/$session.jsonl',
      lines: [
        claudeReply(
          'reply-$session',
          'Ready.',
          at,
          tokens: 40000,
          model: model,
        ),
        claudeTurnEnd('end-$session', at),
      ],
    );
  }

  /// [agent]'s record, Claude's in the project's folder, reporting
  /// [session], taking what the server typed into it, each as your prompt,
  /// then a turn that ended, so nothing it was sent waits to be seen
  /// (S132's notes, before a rename).
  Future<void> tookTyped(AgentView agent, {required String session}) async {
    final at = DateTime.now().toUtc();
    await appendLines('${claudeFolderOf(folder)}/$session.jsonl', [
      for (final (index, text) in chats.typedInto(agent.id).indexed)
        claudePrompt('typed-$session-$index', text, at),
      claudeReply('seen-$session', 'Seen.', at, tokens: 40000),
      claudeTurnEnd('seen-end-$session', at),
    ]);
    await until(() => chats.agents.heldOf(agent.chatId).isEmpty);
  }

  /// Launches Codex in the project's folder on [model] at [effort],
  /// reporting thread [session], its rollout in Codex's home with one turn
  /// that ended, hc saying it's idle once its row read that turn's end.
  /// Returns its agent.
  Future<AgentView> codex({
    required String session,
    required String model,
    required String effort,
  }) async {
    final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
    return _launch(
      AgentKind.codex,
      cwd: folder,
      model: model,
      effort: effort,
      session: session,
      path:
          '$codexHome/sessions/2026/11/19/'
          'rollout-2026-11-19T10-00-00-$session.jsonl',
      lines: [
        codexPrompt('prompt-$session', 'Ready?', at),
        codexReply('reply-$session', 'Ready.', at),
        codexTurnEnd(at),
      ],
    );
  }

  /// Launches Grok in the project's folder on [model] at [effort],
  /// reporting session [session], Grok's record of it naming that folder,
  /// as Grok writes it (S388), its transcript, the server's own, with one
  /// turn that ended, hc saying it's idle once its row read that turn's
  /// end. Returns its agent.
  Future<AgentView> grok({
    required String session,
    required String model,
    required String effort,
  }) async {
    final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
    await grokRecord(grokHome, session, folders: [folder]);
    return _launch(
      AgentKind.grok,
      cwd: folder,
      model: model,
      effort: effort,
      session: session,
      path: '$grokHome/transcripts/$session.jsonl',
      lines: [
        grokUser(session, 0, 'Ready?', at),
        grokReply(session, 1, 'Ready.', at),
        grokTurn(session, 1, at, model: model),
      ],
    );
  }

  /// Launches Antigravity in the project's folder on [model] at [effort],
  /// reporting conversation [session], its summary naming that folder, as
  /// agy writes it (S388), its steps in its brain with one turn that
  /// ended, hc saying it's idle once its row read that turn's end. Returns
  /// its agent.
  Future<AgentView> antigravity({
    required String session,
    required String model,
    required String effort,
  }) async {
    final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
    await antigravitySummary(antigravityHome, session, folders: [folder]);
    return _launch(
      AgentKind.antigravity,
      cwd: folder,
      model: model,
      effort: effort,
      session: session,
      path: antigravityTranscriptOf(antigravityHome, session),
      lines: [
        antigravityStep(0, 'USER_INPUT', at, content: 'Ready?'),
        antigravityStep(
          1,
          'PLANNER_RESPONSE',
          at,
          content: 'Ready.',
          model: '$model-$effort',
        ),
      ],
    );
  }

  Future<AgentView> _launch(
    AgentKind kind, {
    required String cwd,
    required String model,
    required String effort,
    required String session,
    required String path,
    required List<String> lines,
  }) async {
    final agent = await chats.agents.launch(
      LaunchRequest(kind: kind, cwd: cwd, model: model, effort: effort),
    );
    await until(
      () => chats.agents.agents.containsKey(agent.id),
    );
    await File(path).parent.create(recursive: true);
    await writeLines(path, lines);
    await chats.labelSession(agent.id, sessionId: session, path: path);
    await rowRead(
      chats.list,
      agent.chatId,
      (row) => row.lastTurnEndedAt != null,
    );
    await chats.status(agent.id, 'idle');
    return agent;
  }

  /// Starts [coordinator]'s member in [role], in its folder, or in the
  /// worktree of branch [worktree] beside its repository, its task
  /// [task] typed in and in its transcript, in Claude's folder for it,
  /// its turn ended, reporting [session], idle. Returns its agent.
  Future<AgentView> member(
    AgentView coordinator, {
    required String role,
    required String task,
    required String session,
    String? worktree,
  }) async {
    final name = await chats.team.start(
      tokenOf(chats.core, coordinator.chatId),
      role: role,
      task: task,
      worktree: worktree,
    );
    final chat = chats.agents.chats.values.singleWhere(
      (chat) =>
          chat.coordinatorChatId == coordinator.chatId &&
          chat.memberName == name,
    );
    await until(() => chats.agentOf(chat.id!) != null);
    final member = chats.agentOf(chat.id!)!;
    await chats.status(member.id, 'idle');
    await until(() => chats.agents.waitingCount(chat.id!) == 0);
    final path = '${claudeFolderOf(chat.cwd)}/$session.jsonl';
    await File(path).parent.create(recursive: true);
    await writeLines(path, []);
    await chats.labelSession(member.id, sessionId: session, path: path);
    final at = DateTime.now().toUtc();
    await appendLines(path, [
      claudePrompt('task-$session', task, at),
      claudeReply('reply-$session', 'Done.', at, tokens: 40000),
      claudeTurnEnd('end-$session', at),
    ]);
    await rowRead(chats.list, chat.id!, (row) => row.lastTurnEndedAt == at);
    await until(() => chats.agents.heldOf(chat.id!).isEmpty);
    return member;
  }

  /// The `terminal.run` calls hc was asked for [chatIds]' chats, in
  /// order: each one's chat and the terminal it runs under.
  List<(int, String?)> runsUnder(Set<int> chatIds) => [
    for (final (method, params) in chats.core.calls)
      if (method == 'terminal.run' &&
          chatIds.contains(
            int.tryParse('${(params['labels'] as Map?)?['ruddr.chat']}'),
          ))
        (
          int.parse('${(params['labels'] as Map)['ruddr.chat']}'),
          params['parent'] as String?,
        ),
  ];

  /// The folders hc was asked to run [chatId]'s agents in, in order.
  List<String> foldersRunFor(int chatId) => [
    for (final (method, params) in chats.core.calls)
      if (method == 'terminal.run' &&
          (params['labels'] as Map?)?['ruddr.chat'] == '$chatId')
        params['cwd']! as String,
  ];

  /// The value after [flag] in [argv], or null.
  static String? valueAfter(List<String> argv, String flag) {
    final at = argv.indexOf(flag);
    return at < 0 || at + 1 >= argv.length ? null : argv[at + 1];
  }

  /// What git printed for [args] in [folder], trimmed, under a scratch
  /// configuration; throws when it fails.
  static Future<String> git(String folder, List<String> args) async {
    final ran = await Process.run(
      'git',
      ['-C', folder, ...args],
      environment: {
        ...scratchGit,
        'GIT_AUTHOR_NAME': 'Test',
        'GIT_AUTHOR_EMAIL': 'test@example.com',
        'GIT_COMMITTER_NAME': 'Test',
        'GIT_COMMITTER_EMAIL': 'test@example.com',
      },
    );
    if (ran.exitCode != 0) {
      throw StateError('git ${args.join(' ')} in $folder: ${ran.stderr}');
    }
    return '${ran.stdout}'.trim();
  }
}
