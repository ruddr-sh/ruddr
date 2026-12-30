import 'dart:io';

import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:ruddr_server/src/starts/starts.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show hcMessageIn;
import 'package:test/test.dart';

import '../../agents/support/fleet_shows.dart';
import '../../chats/support/chat_world.dart';
import '../../hc/support/fake_core.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';

/// The params of hc's latest `terminal.run` for chat [chatId].
Map<String, Object?> runOf(FakeHcCore core, int chatId) => core.calls
    .lastWhere(
      (call) =>
          call.$1 == 'terminal.run' &&
          (call.$2['labels'] as Map)['ruddr.chat'] == '$chatId',
    )
    .$2;

/// The token chat [chatId]'s agent got from its latest launch, in
/// RUDDR_TOKEN (SPEC §20).
String tokenOf(FakeHcCore core, int chatId) =>
    (runOf(core, chatId)['env'] as Map)['RUDDR_TOKEN'] as String;

/// The `terminal.send` calls hc got, as (terminal, words, sender): another
/// agent's words out of their wrapper, with the address it names, and any
/// other text as it is, with none.
List<(Object?, Object?, Object?)> sends(FakeHcCore core) => [
  for (final (method, params) in core.calls)
    if (method == 'terminal.send')
      switch (hcMessageIn('${params['text']}')) {
        final mail? => (params['terminal'], mail.text, mail.terminal),
        null => (params['terminal'], params['text'], null),
      },
];

/// A roles folder with the implementer, on Claude, and the reviewer, on
/// Codex.
Future<Roles> teamRoles() async {
  final folder = await Directory.systemTemp.createTemp('roles.');
  addTearDown(() => folder.delete(recursive: true));
  await File(
    '${folder.path}/implementer.md',
  ).writeAsString('---\nagent: claude\n---\nYou implement the task.\n');
  await File(
    '${folder.path}/reviewer.md',
  ).writeAsString('---\nagent: codex\n---\nYou review the change.\n');
  return Roles(directory: folder.path);
}

/// A chat world whose roles are [teamRoles], its sessions from outside
/// coming in from [outside]'s homes when given, and its chats joining
/// [projects]' projects when given.
Future<ChatWorld> teamWorld(
  TestSessionBuilder sessionBuilder, {
  Duration runTimeout = const Duration(seconds: 60),
  OutsideSessions? outside,
  ProjectService? projects,
}) async => ChatWorld.start(
  sessionBuilder,
  roles: await teamRoles(),
  runTimeout: runTimeout,
  outside: outside,
  projects: projects,
);

/// A chat world whose one role, [name], runs on [agent] with [body], and
/// starts its agents fresh as [startsFresh] says, its file's
/// `starts-fresh`, when given (mechanics only: the role's file, in a
/// scratch folder of its own).
Future<ChatWorld> worldWithRole(
  TestSessionBuilder sessionBuilder, {
  required AgentKind agent,
  required String name,
  required String body,
  String? startsFresh,
}) async {
  final folder = await Directory.systemTemp.createTemp('roles.');
  addTearDown(() => folder.delete(recursive: true));
  await File('${folder.path}/$name.md').writeAsString(
    '---\nagent: ${agent.name}\n'
    '${startsFresh == null ? '' : 'starts-fresh: $startsFresh\n'}'
    '---\n$body\n',
  );
  return ChatWorld.start(sessionBuilder, roles: Roles(directory: folder.path));
}

/// One of a team: its agent, its chat and the token it calls with.
typedef Teammate = ({AgentView agent, int chatId, String token});

/// A coordinator: a chat on [kind], Claude unless given, launched with no
/// role, in the fleet and at rest, as what's sent to it before its first
/// word waits (S899), and its token. With [cwd], it runs there.
Future<Teammate> coordinatorIn(
  ChatWorld world, {
  AgentKind kind = AgentKind.claude,
  String? cwd,
}) async {
  final agent = await world.launch(kind: kind, cwd: cwd);
  await statusShown(world.agents, world.terminals, agent.id, 'idle');
  return (
    agent: agent,
    chatId: agent.chatId,
    token: tokenOf(world.core, agent.chatId),
  );
}

/// A coordinator in no project (S353): a Claude chat launched in no
/// project's own folder, so it runs in one of its own in [world]'s home,
/// in the fleet and at rest, as [coordinatorIn]'s, and its token.
Future<Teammate> coordinatorOfNoProject(ChatWorld world) async {
  final agent = await world.agents.launch(
    LaunchRequest(kind: AgentKind.claude, cwd: '~/.ruddr/agents/no_project'),
  );
  await until(() => world.agents.agents.containsKey(agent.id));
  await statusShown(world.agents, world.terminals, agent.id, 'idle');
  return (
    agent: agent,
    chatId: agent.chatId,
    token: tokenOf(world.core, agent.chatId),
  );
}

/// Starts [role]'s member of [coordinator]'s team, named [name] if given,
/// waits for its agent in the fleet, and returns it.
Future<Teammate> startIn(
  ChatWorld world,
  Teammate coordinator,
  String role, {
  String? name,
  String task = 'Fix the parser',
}) async {
  final named = await world.team.start(
    coordinator.token,
    role: role,
    task: task,
    name: name,
  );
  final chat = memberNamed(world, coordinator.chatId, named);
  await until(() => world.agents.agentOf(chat.id!) != null);
  return (
    agent: world.agents.agentOf(chat.id!)!,
    chatId: chat.id!,
    token: tokenOf(world.core, chat.id!),
  );
}

/// Reports [member]'s agent ready, as hc does, and waits until its first
/// message is typed in: nothing waits for it after that (SPEC §21).
Future<void> readyIn(ChatWorld world, Teammate member) async {
  world.terminals.status(member.agent.id, 'idle');
  await until(
    () =>
        sends(world.core).any((send) => send.$1 == member.agent.id) &&
        world.agents.waitingCount(member.chatId) == 0,
  );
}

/// The newest member chat named [name] of [coordinatorChatId]'s team.
Chat memberNamed(ChatWorld world, int coordinatorChatId, String name) =>
    (world.agents.chats.values
            .where(
              (chat) =>
                  chat.coordinatorChatId == coordinatorChatId &&
                  chat.memberName == name,
            )
            .toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt)))
        .last;

/// Ends [teammate]'s agent as hc would, and waits for its chat to end.
Future<void> endIn(ChatWorld world, Teammate teammate) async {
  await world.agents.gateway.kill(teammate.agent.id);
  await until(() => world.agents.rowOf(teammate.chatId)?.endedAt != null);
}

/// What [call] threw, or null.
Future<Object?> failureOf(Future<void> Function() call) async {
  try {
    await call();
  } on Object catch (error) {
    return error;
  }
  return null;
}

/// An [AgentException] of [kind] saying [message] to an agent, and, given,
/// [says] to you.
Matcher agentError(AgentErrorKind kind, String message, {String? says}) {
  final error = isA<AgentException>()
      .having((error) => error.kind, 'kind', kind)
      .having((error) => error.message, 'message', message);
  return says == null
      ? error
      : error.having((error) => error.says, 'says', says);
}

/// A git repository named [name], with one commit on main, in a scratch
/// folder of its own, so the worktrees made beside it go with it; its refs
/// in [refFormat] when given, as `reftable`, else git's files. That folder
/// is made in [within] when given, whose own teardown removes it, as one
/// that outlives the services writing into it (S313); else it goes at the
/// test's end.
Future<String> gitRepository({
  String name = 'app',
  String? refFormat,
  String? within,
}) async {
  // Outside every other repository, as a test run's folder may not be.
  final parent = await Directory(within ?? '/dev/shm').createTemp('repos.');
  if (within == null) addTearDown(() => parent.delete(recursive: true));
  final repository = '${parent.path}/$name';
  await Directory(repository).create();
  await gitInit(repository, refFormat: refFormat);
  return repository;
}

/// Makes the folder [repository] a git repository with one commit on main,
/// its refs in [refFormat] when given, else git's files.
Future<void> gitInit(String repository, {String? refFormat}) async {
  for (final args in [
    [
      'init',
      '-q',
      '-b',
      'main',
      if (refFormat != null) '--ref-format=$refFormat',
    ],
    [
      '-c',
      'user.name=Test',
      '-c',
      'user.email=test@example.com',
      'commit',
      '-q',
      '--allow-empty',
      '-m',
      'First',
    ],
  ]) {
    final result = await Starts.here.run('git', [
      '-C',
      repository,
      ...args,
    ], environment: scratchGit);
    if (result.exitCode != 0) throw StateError('${result.stderr}');
  }
}

/// A clone of [repository] named [name], in a scratch folder of its own.
Future<String> gitClone(
  String repository, {
  required String name,
  int? depth,
}) async {
  final parent = await Directory('/dev/shm').createTemp('clones.');
  addTearDown(() => parent.delete(recursive: true));
  final clone = '${parent.path}/$name';
  final result = await Starts.here.run('git', [
    'clone',
    '-q',
    // Of a path, git takes the whole history, whatever the depth.
    if (depth == null)
      repository
    else ...[
      '--depth=$depth',
      'file://$repository',
    ],
    clone,
  ], environment: scratchGit);
  if (result.exitCode != 0) throw StateError('${result.stderr}');
  return clone;
}

/// Sets [repository]'s remote `origin` to [url], adding it when it has
/// none.
Future<void> gitOrigin(String repository, String url) async {
  final has = await Starts.here.run('git', [
    '-C',
    repository,
    'remote',
  ], environment: scratchGit);
  final result = await Starts.here.run('git', [
    '-C',
    repository,
    'remote',
    if ((has.stdout as String).split('\n').contains('origin'))
      'set-url'
    else
      'add',
    'origin',
    url,
  ], environment: scratchGit);
  if (result.exitCode != 0) throw StateError('${result.stderr}');
}
