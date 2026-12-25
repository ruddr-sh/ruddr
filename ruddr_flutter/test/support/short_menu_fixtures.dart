import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/pause_all.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import 'app.dart';
import 'fixtures.dart';

/// Design page 118's chats (small-r4/p2 A; `design/small/round4.html`,
/// `#menu` and `#phone`), made up in kestrel and pebble_sync at 10:16:
/// Ruddr Coordinator at work with its team of 26, 20 of them at work too;
/// Marketing at work alone; Embedded test database at rest; Payments at
/// rest, a command it left running; Ruddr Councilor paused; and Create in
/// CI at rest.
abstract final class ShortMenuPage {
  /// A time on the morning the page draws.
  static DateTime at(int hour, int minute) =>
      DateTime(2026, 12, 24, hour, minute);

  /// When the page draws it.
  static final drawnAt = at(10, 16);

  /// The Friday before, when the last two chats last spoke.
  static final friday = DateTime(2026, 12, 18, 17, 40);

  /// Ruddr Coordinator before its team: at work on its own turn.
  static final _coordinator = Chat(
    id: const ChatId(118),
    name: 'Ruddr Coordinator',
    project: Projects.kestrel.name,
    projectId: Projects.kestrel.id,
    palette: Projects.kestrel.palette,
    folder: Projects.kestrel.folder,
    latest: 'The phone has the PRs since last night.',
    latestAt: at(9, 52),
    seed: 'a1jd',
  );

  /// The names of its team's members, in its order.
  static const memberNames = [
    'app-implementer',
    'app-implementer-2',
    'server-implementer',
    'server-implementer-2',
    'light-implementer',
    'app-reviewer',
    'server-reviewer',
    'app-reviewer-2',
    'server-reviewer-2',
    'cloud-implementer',
    'cloud-reviewer',
    'designer',
    'prototyper',
    'tester',
    'release-keeper',
    'docs-writer',
    'marketing-writer',
    'store-keeper',
    'probe-runner',
    'mac-builder',
    'windows-builder',
    'android-builder',
    'ios-builder',
    'land-keeper',
    'triager',
    'navigator',
  ];

  /// How many of [memberNames], the first ones, are at work.
  static const membersAtWork = 20;

  /// Its team's members: the first [membersAtWork] at work, the rest at
  /// rest.
  static final members = [
    for (final (index, name) in memberNames.indexed)
      TeamState.member(
        id: 200 + index,
        name: name,
        of: _coordinator,
        kind: index.isEven ? AgentKind.claude : AgentKind.codex,
        seed: 'm${index.toString().padLeft(3, '0')}',
        agentId: 't${200 + index}',
        state: index < membersAtWork ? AgentState.working : AgentState.idle,
        word: index < membersAtWork ? 'working' : 'idle',
        status: index < membersAtWork ? 'Working on its unit' : 'Done',
      ),
  ];

  /// app-implementer, its first member, at work.
  static final appImplementer = members.first;

  /// Ruddr Coordinator, at work, with its team.
  static final coordinator = TeamState.teamOf(_coordinator, members).copyWith(
    agentId: 't118',
    state: AgentState.working,
    word: 'working',
    status: 'Reading the round',
  );

  /// Marketing, at work alone.
  static final marketing = Chat(
    id: const ChatId(119),
    name: 'Marketing',
    project: Projects.kestrel.name,
    projectId: Projects.kestrel.id,
    palette: Projects.kestrel.palette,
    folder: Projects.kestrel.folder,
    latest: "The week's posts are ready to read.",
    latestAt: at(10, 15),
    seed: 'a6rl',
    agentId: 't119',
    state: AgentState.working,
    word: 'working',
    status: "Writing the week's posts",
  );

  /// Embedded test database, at rest, with nothing running.
  static final embeddedDatabase = Chat(
    id: const ChatId(120),
    name: 'Embedded test database',
    project: Projects.pebbleSync.name,
    projectId: Projects.pebbleSync.id,
    palette: Projects.pebbleSync.palette,
    folder: Projects.pebbleSync.folder,
    latest: 'Its branch is pushed.',
    latestAt: at(9, 41),
    seed: 'tn08',
    agentId: 't120',
    word: 'idle',
  );

  /// Payments, at rest, its turn ended, a command it left running.
  static final payments = Chat(
    id: const ChatId(121),
    name: 'Payments',
    project: Projects.kestrel.name,
    projectId: Projects.kestrel.id,
    palette: Projects.kestrel.palette,
    folder: Projects.kestrel.folder,
    latest: 'Nothing failed since yesterday.',
    latestAt: at(8, 3),
    seed: 'a8rg',
    agentId: 't121',
    word: 'done',
    running: true,
    command: 'dart test',
  );

  /// Ruddr Councilor, paused.
  static final councilor = Chat(
    id: const ChatId(122),
    name: 'Ruddr Councilor',
    project: Projects.kestrel.name,
    projectId: Projects.kestrel.id,
    palette: Projects.kestrel.palette,
    folder: Projects.kestrel.folder,
    latest: 'The licence stands as you settled it.',
    latestAt: friday,
    seed: 'ap02',
    hadTerminal: true,
    pausedAt: friday,
  );

  /// Create in CI, at rest.
  static final createInCi = Chat(
    id: const ChatId(123),
    name: 'Create in CI',
    project: Projects.pebbleSync.name,
    projectId: Projects.pebbleSync.id,
    palette: Projects.pebbleSync.palette,
    folder: Projects.pebbleSync.folder,
    latest: 'The job runs its create now.',
    latestAt: friday,
    seed: 'kc31',
    agentId: 't123',
    word: 'idle',
  );

  /// Every chat the page draws, its team's members among them.
  static final chats = [
    marketing,
    coordinator,
    embeddedDatabase,
    payments,
    councilor,
    createInCi,
    ...members,
  ];

  /// Every chat as [chats] has it, with [chat] in its place.
  static List<Chat> chatsWith(Chat chat) => [
    for (final each in chats) each.id == chat.id ? chat : each,
  ];

  /// Every chat as [chats] has it, Ruddr Coordinator and its team at rest.
  static final teamAtRest = [
    for (final chat in chats)
      chat.id == coordinator.id || chat.coordinator == coordinator.id
          ? chat.copyWith(state: AgentState.idle, word: 'idle')
          : chat,
  ];

  /// Ruddr Coordinator's thread as the page draws it.
  static final thread = <ThreadItem>[
    YourMessage(
      id: 'short-1',
      at: at(0, 52),
      text:
          "I'm re-thinking the value of the context and compact column on "
          'the project overview.',
    ),
    AgentMessage(
      id: 'short-2',
      at: at(0, 58),
      messageId: 'short-2',
      text:
          'Both are drawn: the Overview with what each agent is on, and the '
          'menu made short. The questions are on their drawings.',
    ),
  ];

  /// The page's backend: [chats] unless given, and Ruddr Coordinator's
  /// thread, on the page's clock; one that stops an agent at its step, with
  /// what it [told], unless given null, as an older one.
  static FakeBackend backend({
    List<Chat>? chats,
    PauseAllTold? told = const PauseAllTold(resumesAfterRestart: true),
  }) => FakeBackend(
    chats: chats ?? ShortMenuPage.chats,
    projects: Projects.all,
    threads: {coordinator.id: thread},
    clock: drawingClock(drawnAt),
    pauseAllTold: told,
  );
}
