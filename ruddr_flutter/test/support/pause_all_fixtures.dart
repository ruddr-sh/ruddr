import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import 'fixtures.dart';

/// The shell page's pausing and paused states (`design/shell/index.html`,
/// `#d-pausing`, `#d-paused`) in their own words, as far as the team state's
/// chats back them: every chat's agent live, its session running for as
/// long as the sheet says, the prototyper, the tester, Contagens's
/// members and the triager at work; and its pausewait state, with Retry
/// fix's push waiting for your Allow?.
abstract final class PauseAllPage {
  /// When Pause all is pulled: 18:42 on 6 November 2026.
  static final drawnAt = DateTime(2026, 11, 6, 18, 42);

  /// How long each chat's session has run as the sheet opens, by its id.
  static const ran = {
    1: Duration(hours: 3, minutes: 30),
    2: Duration(hours: 2, minutes: 40),
    3: Duration(hours: 6, minutes: 15),
    4: Duration(hours: 2, minutes: 10),
    5: Duration(hours: 4, minutes: 20),
    6: Duration(hours: 7, minutes: 40),
    7: Duration(hours: 5, minutes: 30),
    8: Duration(days: 1, hours: 3),
    21: Duration(hours: 1, minutes: 15),
    22: Duration(hours: 1, minutes: 50),
    23: Duration(minutes: 35),
    31: Duration(hours: 1, minutes: 10),
    32: Duration(hours: 2, minutes: 45),
    41: Duration(hours: 3, minutes: 5),
    42: Duration(minutes: 25),
    51: Duration(hours: 3, minutes: 20),
  };

  /// Every chat as the team state has it, each agent live, with no Allow?
  /// and its session as long as [ran] says; at work as the team state draws
  /// it, Search's coordinator and Design pages at rest.
  static final running = [
    for (final chat in TeamState.chats)
      Chat(
        id: chat.id,
        name: chat.name,
        project: chat.project,
        projectId: chat.projectId,
        palette: chat.palette,
        folder: chat.folder,
        seed: chat.seed,
        kind: chat.kind,
        latest: chat.latest,
        latestAt: chat.latestAt,
        coordinator: chat.coordinator,
        memberName: chat.memberName,
        members: chat.members,
        agentId: chat.agentId ?? 't${chat.id.value}',
        hadTerminal: true,
        state: chat.coordinator != null ? chat.state : AgentState.idle,
        word: chat.coordinator != null ? chat.word : 'idle',
        status: chat.status,
        sessionSince: drawnAt.subtract(ran[chat.id.value]!),
      ),
  ];

  /// [running] at rest: no agent at work, so that the window can come to
  /// rest.
  static final atRest = [
    for (final chat in running)
      chat.copyWith(state: AgentState.idle, word: 'idle'),
  ];

  /// [atRest], Search's coordinator compacting since a minute before
  /// [drawnAt], its turn over.
  static final compacting = [
    for (final chat in atRest)
      chat.id == ChatState.search.id
          ? chat.copyWith(
              compactingSince: drawnAt.subtract(const Duration(minutes: 1)),
            )
          : chat,
  ];

  /// [atRest], Retry fix waiting for your Allow? of its push, as the
  /// pausewait state draws it.
  static final blocked = [
    for (final chat in atRest)
      chat.id == ChatState.retryFix.id
          ? chat.copyWith(approvals: ChatState.retryFix.approvals)
          : chat,
  ];

  /// [atRest] once Pause all paused it all, at [drawnAt]: each agent paused,
  /// its terminal gone, each chat held by it.
  static final paused = [
    for (final chat in atRest)
      chat.copyWith(agentId: null, pausedAt: drawnAt, inPauseAll: true),
  ];

  /// How many agents [running] has, and in how many chats.
  static const agents = 16, chats = 8;

  /// How many of [running]'s agents are at work, whose turns Pause all
  /// waits for.
  static const working = 5;

  /// A backend with [chats] and the projects, telling the time by [clock].
  static FakeBackend backend(List<Chat> chats, Clock clock) =>
      FakeBackend(chats: chats, projects: Projects.all, clock: clock);
}
