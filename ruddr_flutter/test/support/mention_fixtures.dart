import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import 'fixtures.dart';

/// Mentions' page's states (`design/mentions/index.html`, v2), in its own
/// words: Design pages, kestrel's coordinator, with its team, its thread and
/// the rail's other chats, at 19:31 on the day the shell page draws. Its
/// lines are this repository's units, made up, as the page's are.
abstract final class MentionsPage {
  /// When the page's states are drawn.
  static final drawnAt = at(19, 31);

  /// [hour]:[minute] on the day the page draws.
  static DateTime at(int hour, int minute) =>
      DateTime(2026, 11, 6, hour, minute);

  /// Design pages alone, which its members name as their coordinator.
  static final _designPages = Chat(
    id: const ChatId(3),
    name: 'Design pages',
    project: Projects.kestrel.name,
    projectId: Projects.kestrel.id,
    palette: Projects.kestrel.palette,
    folder: Projects.kestrel.folder,
    seed: 'aa53',
    role: 'coordinator',
  );

  static final appImplementer = TeamState.member(
    id: 91,
    name: 'app-implementer',
    of: _designPages,
    kind: AgentKind.claude,
    seed: 'a9pe',
    agentId: 't71',
    word: 'idle',
  ).copyWith(runsOn: const RunsOn('Opus', 'max'));

  static final appReviewer = TeamState.member(
    id: 92,
    name: 'app-reviewer',
    of: _designPages,
    kind: AgentKind.codex,
    seed: 'a3kd',
    agentId: 't72',
    word: 'idle',
  ).copyWith(runsOn: const RunsOn('Astra', 'xhigh'));

  static final lightImplementer = TeamState.member(
    id: 93,
    name: 'light-implementer',
    of: _designPages,
    kind: AgentKind.claude,
    seed: 'a7k1',
    agentId: 't73',
    word: 'idle',
  ).copyWith(runsOn: const RunsOn('Opus', 'high'));

  /// Design pages' team, its oldest member first.
  static final members = [appImplementer, appReviewer, lightImplementer];

  /// Design pages, at rest, with its team.
  static final designPages = Chat(
    id: _designPages.id,
    name: _designPages.name,
    project: _designPages.project,
    projectId: _designPages.projectId,
    palette: _designPages.palette,
    folder: _designPages.folder,
    seed: _designPages.seed,
    role: _designPages.role,
    agentId: 't70',
    latest: 'L93 landed: Changes stays a sheet on the phone.',
    latestAt: at(19, 3),
    members: [
      for (final member in members)
        Member(chat: member.id, name: member.memberName!),
    ],
  );

  /// Brief, kestrel's other coordinator, planning its app round.
  static final brief = Chat(
    id: const ChatId(10),
    name: 'Brief',
    project: Projects.kestrel.name,
    projectId: Projects.kestrel.id,
    palette: Projects.kestrel.palette,
    folder: Projects.kestrel.folder,
    seed: 'a7q3',
    role: 'coordinator',
    status: 'its app round',
    latest: 'Which next steps start now?',
    latestAt: at(14, 31),
  );

  /// Retry fix, pebble_sync's coordinator, on the app's retry.
  static final retryFix = Chat(
    id: ChatState.retryFix.id,
    name: ChatState.retryFix.name,
    project: ChatState.retryFix.project,
    projectId: ChatState.retryFix.projectId,
    palette: ChatState.retryFix.palette,
    folder: ChatState.retryFix.folder,
    seed: 'aqx7',
    role: 'coordinator',
    status: 'the app retry',
    latest: 'The push needs your OK, since it goes to a PR branch.',
    latestAt: at(14, 30),
  );

  /// Retry fix's tester, of its team in pebble_sync, running the
  /// integration tests.
  static final retryTester = TeamState.member(
    id: 94,
    name: 'tester',
    of: retryFix,
    kind: AgentKind.codex,
    seed: 'ajuy',
    agentId: 't74',
    word: 'idle',
    status: 'dart test test/integration',
  );

  /// Retry fix's implementer, of its team in pebble_sync, idle since its
  /// push.
  static final retryImplementer = TeamState.member(
    id: 95,
    name: 'implementer',
    of: retryFix,
    kind: AgentKind.claude,
    seed: '252m',
    agentId: 't75',
    word: 'idle',
    status: 'Pushed the retry',
  );

  /// Retry fix with its team, its tester and its implementer.
  static final retryTeam = Chat(
    id: retryFix.id,
    name: retryFix.name,
    project: retryFix.project,
    projectId: retryFix.projectId,
    palette: retryFix.palette,
    folder: retryFix.folder,
    seed: retryFix.seed,
    role: retryFix.role,
    status: retryFix.status,
    latest: retryFix.latest,
    latestAt: retryFix.latestAt,
    members: [
      for (final member in [retryTester, retryImplementer])
        Member(chat: member.id, name: member.memberName!),
    ],
  );

  /// A chat in Basalt upkeep its agent hasn't titled yet, which the rail
  /// names New chat.
  static final untitled = Chat(
    id: const ChatId(11),
    name: 'New chat',
    titled: false,
    project: Projects.basalt.name,
    projectId: Projects.basalt.id,
    palette: Projects.basalt.palette,
    folder: '~/code/basalt',
    seed: 'a2nc',
    latest: 'Reading the issue tracker.',
    latestAt: at(13, 40),
  );

  /// Every chat the page draws, as [chats] has them, but Retry fix with its
  /// team in pebble_sync, and one chat not titled yet in Basalt
  /// upkeep.
  static final twoTeams = [
    designPages,
    ...members,
    brief,
    retryTeam,
    retryTester,
    retryImplementer,
    ChatState.search,
    ChatState.contagens,
    ChatState.triage,
    untitled,
  ];

  /// Every chat the page draws: Design pages and its team, Brief, Retry
  /// fix, and the shell page's others.
  static final chats = [
    designPages,
    ...members,
    brief,
    retryFix,
    ChatState.search,
    ChatState.contagens,
    ChatState.triage,
  ];

  /// Your message naming two of Design pages' team, as it went.
  static final yours = YourMessage(
    id: 'yours',
    at: at(19, 12),
    text:
        'Rebase A77 on 929170b, @app-implementer (chat 91), and tell '
        "@app-reviewer (chat 92) when it's ready.",
  );

  /// Design pages' reply to it, naming them bare.
  static final reply = AgentMessage(
    id: 'reply',
    at: at(19, 13),
    messageId: 'reply',
    text:
        'Sent @app-implementer the rebase; @app-reviewer hears from it once '
        'A77 is up.',
  );

  /// Design pages' word that names two of its team bare.
  static final naming = AgentMessage(
    id: 'naming',
    at: at(19, 5),
    messageId: 'naming',
    text:
        'A68 landed too. @app-implementer goes on with A77, and '
        '@light-implementer with L94.',
  );

  /// Design pages' first word.
  static final landed = AgentMessage(
    id: 'landed',
    at: at(19, 3),
    messageId: 'landed',
    text: 'L93 landed: Changes stays a sheet on the phone.',
  );

  /// The page's states' backend: its chats, [chats] unless given, and
  /// Design pages' thread as [thread] has it, its first word alone when
  /// none is given.
  static FakeBackend backend({List<ThreadItem>? thread, List<Chat>? chats}) =>
      FakeBackend(
        chats: chats ?? MentionsPage.chats,
        threads: {
          designPages.id: thread ?? [landed],
        },
      );
}
