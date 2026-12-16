import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import 'decision_fixtures.dart';
import 'fixtures.dart';

/// [view] as the server tells it (S102): each block at its latest line's
/// version, and new to you with its lines written after
/// [StateView.seenAt], when you last read it all; with no mark, all of it.
/// When you last closed its panel stays as given.
StateView toldOf(StateView view) {
  final mark = view.seenAt;
  return StateView(
    seenAt: mark,
    units: view.units,
    closedAt: view.closedAt,
    blocks: [
      for (final block in view.blocks)
        StateBlock(
          id: block.id,
          title: block.title,
          members: block.members,
          lines: block.lines,
          changedAt: block.changedAt,
          droppedAt: block.droppedAt,
          thread: block.thread,
          kind: block.kind,
          upNext: block.upNext,
          waits: block.waits,
          version: block.lines.firstOrNull?.version ?? 0,
          news: switch ([
            for (final line in block.lines)
              if (mark == null || line.at.isAfter(mark)) line,
          ]) {
            [] => null,
            final lines => StateNews(
              finished:
                  block.droppedAt != null &&
                  (mark == null || block.droppedAt!.isAfter(mark)),
              lines: lines,
            ),
          },
        ),
    ],
  );
}

/// The quiet page's states (`design/quiet/index.html`), in its own words, as
/// far as A40 draws them: Round 2, kestrel's coordinator, with its team, its
/// thread and its state, at rest, open, since you looked and with its run
/// open, on the desktop and the phone. Its lines are this repository's
/// units, made up, as the page's are; the rail's other chats are the shell
/// page's.
abstract final class QuietPage {
  /// When the desktop's states at rest were drawn: Round 2's row at 17:02,
  /// two minutes before.
  static final restAt = at(17, 4);

  /// When Since you looked was drawn: Round 2's row at 18:51.
  static final sinceAt = at(18, 53);

  /// When the phone's states were drawn: Round 2's row at 18:31, its check
  /// opened now.
  static final phoneAt = at(18, 32);

  /// [hour]:[minute] on the day the page draws.
  static DateTime at(int hour, int minute) =>
      DateTime(2026, 11, 6, hour, minute);

  /// The headline at rest.
  static const headline =
      'Landing round 2: S24 and A24 in their last review, S25 next';

  /// The headline once round 2 is in, since you looked.
  static const laterHeadline =
      'Round 2 is in and installed; A25 waits for the reset';

  /// Round 2 alone, which its members name as their coordinator.
  static final _round2 = Chat(
    id: const ChatId(80),
    name: 'Round 2',
    project: Projects.kestrel.name,
    projectId: Projects.kestrel.id,
    palette: Projects.kestrel.palette,
    folder: Projects.kestrel.folder,
    seed: 'a24a',
  );

  static final serverImplementer = TeamState.member(
    id: 81,
    name: 'server-implementer',
    of: _round2,
    kind: AgentKind.claude,
    seed: 'ac1d',
    agentId: 't61',
    word: 'idle',
  );
  static final appImplementer = TeamState.member(
    id: 82,
    name: 'app-implementer',
    of: _round2,
    kind: AgentKind.claude,
    seed: 'a7f2',
    agentId: 't62',
    word: 'idle',
  );

  /// At work on S24's third round, at rest, running its tests, so that its
  /// avatar moves however long ago its last line came.
  static final serverReviewer = TeamState.member(
    id: 83,
    name: 'server-reviewer',
    of: _round2,
    kind: AgentKind.codex,
    seed: 'a3k9',
    agentId: 't63',
    state: AgentState.working,
    word: 'working',
    status: "Reviewing S24's fix, round 3",
  ).copyWith(running: true);
  static final appReviewer = TeamState.member(
    id: 84,
    name: 'app-reviewer',
    of: _round2,
    kind: AgentKind.codex,
    seed: 'a5q2',
    agentId: 't64',
    word: 'idle',
  );
  static final navigator = TeamState.member(
    id: 85,
    name: 'navigator',
    of: _round2,
    kind: AgentKind.codex,
    seed: 'a8m4',
    agentId: 't65',
    word: 'idle',
  );

  /// Round 2's team, its oldest member first.
  static final members = [
    serverImplementer,
    appImplementer,
    serverReviewer,
    appReviewer,
    navigator,
  ];

  /// Round 2 at rest: its row's latest line its headline, at 17:02.
  static final round2 = Chat(
    id: _round2.id,
    name: _round2.name,
    project: _round2.project,
    projectId: _round2.projectId,
    palette: _round2.palette,
    folder: _round2.folder,
    seed: _round2.seed,
    agentId: 't60',
    latest: headline,
    latestAt: at(17, 2),
    members: [
      for (final member in members)
        Member(chat: member.id, name: member.memberName!),
    ],
  );

  /// Basalt upkeep's PR review, at work.
  static final prReview = Chat(
    id: const ChatId(86),
    name: 'PR review',
    project: Projects.basalt.name,
    projectId: Projects.basalt.id,
    palette: Projects.basalt.palette,
    folder: Projects.basalt.folder,
    seed: 'acag',
    agentId: 't70',
    state: AgentState.working,
    word: 'working',
    running: true,
    latest: 'Tests pass on three of four platforms; Windows runs',
    latestAt: at(16, 40),
  );

  /// Retry fix's tester, at work on its integration tests.
  static final tester = TeamState.tester.copyWith(running: true);

  /// Retry fix, its tester at work.
  static final retryFix = TeamState.teamOf(
    ChatState.retryFix.copyWith(
      latest: 'The retry fix is in, and its tests run.',
      latestAt: at(15, 10),
      approvals: const [],
    ),
    [TeamState.tester, TeamState.retryImplementer],
  );

  /// The rail's chats at rest: Round 2 and its team, then the shell page's,
  /// Observações's for its decision's row.
  static final chats = [
    round2,
    ...members,
    ChatState.search,
    prReview,
    retryFix,
    tester,
    TeamState.retryImplementer,
    ChatState.observacoes,
    ChatState.contagens,
    ChatState.triage,
  ];

  /// The rail's chats at rest with none of their agents at work, so that the
  /// window comes to rest.
  static final chatsAtRest = [
    for (final chat in chats)
      chat.state == AgentState.working
          ? chat.copyWith(state: AgentState.idle, word: 'idle', running: false)
          : chat,
  ];

  /// [chats] with Round 2 an agent working on its own, with no team: its
  /// state is then a list of items to read, as a team's is not
  /// (state-r3/p1 A). The chats that were its members stay, as agents of
  /// its project.
  static List<Chat> alone(List<Chat> chats) => [
    for (final chat in chats)
      chat.id == round2.id ? chat.copyWith(members: const []) : chat,
  ];

  /// The rail's chats since you looked: Round 2's row its later headline at
  /// 18:51, and none of its team at work.
  static final chatsSince = [
    for (final chat in chats)
      if (chat.id == round2.id)
        chat.copyWith(latest: laterHeadline, latestAt: at(18, 51))
      else if (chat.coordinator == round2.id)
        chat.copyWith(state: AgentState.idle, word: 'idle', running: false)
      else
        chat,
  ];

  /// The rail's chats on the phone: Round 2's row at 18:31, the check's.
  static final phoneChats = [
    for (final chat in chats)
      chat.id == round2.id ? chat.copyWith(latestAt: at(18, 31)) : chat,
  ];

  /// The decisions in Needs you and Not blocking on the desktop, as the
  /// rail's rows were drawn at [now]: Search's, waiting for 2 min, and
  /// Observações's question, going on without you for 12 min.
  static List<Decision> decisionsAt(DateTime now) => [
    _search(now),
    Decision(
      id: DecisionsPage.observacoesQuestion.id,
      project: DecisionsPage.observacoesQuestion.project,
      topic: DecisionsPage.observacoesQuestion.topic,
      code: DecisionsPage.observacoesQuestion.code,
      chat: DecisionsPage.observacoesQuestion.chat,
      state: DecisionsPage.observacoesQuestion.state,
      kind: DecisionsPage.observacoesQuestion.kind,
      latestVersion: DecisionsPage.observacoesQuestion.latestVersion,
      goesOnWith: DecisionsPage.observacoesQuestion.goesOnWith,
      openedAt: now.subtract(const Duration(minutes: 12)),
    ),
  ];

  /// Search's decision, waiting for 2 min at [now].
  static Decision _search(DateTime now) => Decision(
    id: DecisionsPage.search.id,
    project: DecisionsPage.search.project,
    topic: DecisionsPage.search.topic,
    code: DecisionsPage.search.code,
    chat: DecisionsPage.search.chat,
    state: DecisionsPage.search.state,
    kind: DecisionsPage.search.kind,
    latestVersion: DecisionsPage.search.latestVersion,
    openedAt: now.subtract(const Duration(minutes: 2)),
  );

  /// Round 2's check, Close Ruddr on Windows, under Not blocking, as the
  /// rail's rows were drawn.
  static final closeRuddr = Decision(
    id: const DecisionId(80),
    project: Projects.kestrel.id,
    topic: 'round2',
    code: 'c1',
    chat: round2.id,
    state: DecisionState.notBlocking,
    kind: DecisionKind.check,
    latestVersion: 1,
    openedAt: DateTime(2026, 11, 6, 18, 31, 40),
  );

  static final closeRuddrView = DecisionView(
    version: 1,
    blocks: const [
      DecisionBlock(id: 'q', text: 'Close Ruddr on Windows'),
      DecisionBlock(
        id: 'ctx',
        text:
            'The new build goes in the moment it closes. Open it again after '
            'ten seconds.',
      ),
    ],
  );

  /// The decisions on the phone: Search's, and Round 2's check.
  static final phoneDecisions = [_search(phoneAt), closeRuddr];

  /// The decisions' views, by their ids.
  static final views = {
    DecisionsPage.search.id: DecisionsPage.searchView,
    DecisionsPage.observacoesQuestion.id: DecisionsPage.observacoesQuestionView,
    closeRuddr.id: closeRuddrView,
  };

  // Round 2's thread.

  /// Your message, and its reply, before the run of a turn you didn't
  /// start.
  static final _talk = <ThreadItem>[
    YourMessage(
      id: 'quiet-you',
      at: at(16, 50),
      text: 'Land S24 first, then S25. Keep A25 for after the reset.',
    ),
    AgentMessage(
      id: 'quiet-reply',
      at: at(16, 52),
      text: 'Will do. S24 is in its last review, and S25 lands right after it.',
    ),
  ];

  /// [count] lines of the agent's own work from [from] on, a member's mail
  /// first, each made up, numbered from [first].
  static List<ThreadItem> _work(
    int count, {
    required DateTime from,
    required int first,
  }) => [
    for (var line = first; line < first + count; line++)
      switch (line % 3) {
        0 => FromAgent(
          id: 'quiet-run-$line',
          at: from,
          text: 'progress: round 2, step $line',
          terminal: 't63',
          name: 'server-reviewer',
          chat: serverReviewer.id,
        ),
        1 => TeamCall(
          id: 'quiet-run-$line',
          at: from,
          kind: TeamCallKind.sent,
          text: 'go on: round 2, step $line',
          toName: 'server-implementer',
          toChat: serverImplementer.id,
        ),
        _ => StateChange(
          id: 'quiet-run-$line',
          at: from,
          block: 'installed',
          line: 'Step $line of round 2 installed',
        ),
      },
  ];

  /// The last four lines of the run at rest (the page's The run open).
  static final _lastFour = <ThreadItem>[
    FromAgent(
      id: 'quiet-from',
      at: at(16, 58),
      text: 'approved: A24 at 2ab2ed0300c8',
      terminal: 't64',
      name: 'app-reviewer',
      chat: appReviewer.id,
    ),
    StateChange(
      id: 'quiet-a24',
      at: at(16, 58),
      block: 'a24',
      line: 'Approved · lands with S24',
    ),
    TeamCall(
      id: 'quiet-to',
      at: at(17, 1),
      kind: TeamCallKind.sent,
      text: "re-review: S24's fix, round 3",
      toName: 'server-reviewer',
      toChat: serverReviewer.id,
    ),
    StateChange(
      id: 'quiet-s24',
      at: at(17, 2),
      block: 's24',
      line: 'Review round 3 · server-reviewer',
    ),
  ];

  /// The line the run at rest rests on.
  static const restingLine = 'Review round 3 · server-reviewer';

  /// Round 2's thread at rest: your message, its reply, and the run of 22
  /// lines that followed, resting on Updated S24.
  static final thread = [
    ..._talk,
    ..._work(18, from: at(16, 53), first: 0),
    ..._lastFour,
  ];

  /// Round 2's thread since you looked: 19 more lines, resting on Updated
  /// Installed.
  static final threadSince = [
    ...thread,
    ..._work(18, from: at(18, 20), first: 18),
    StateChange(
      id: 'quiet-installed',
      at: at(18, 45),
      block: 'installed',
      line: 'Windows and phone at 5d2c0db · server at d982a2d',
    ),
  ];

  /// Round 2's thread on the phone: the run at rest, then the check's card.
  static final phoneThread = [
    ...thread,
    DecisionCard(
      id: 'decision:${closeRuddr.id.value}',
      at: at(18, 31),
      decision: closeRuddr.id,
    ),
  ];

  // Round 2's state.

  static StateLine line(int version, int hour, int minute, String text) =>
      StateLine(version: version, text: text, at: at(hour, minute));

  /// When you last looked at rest: after S24's fix, before A24's approval.
  static final lookedAt = at(16, 50);

  static final now = StateBlock(
    id: StateBlock.now,
    lines: [line(14, 16, 57, headline)],
    changedAt: at(16, 57),
  );

  static final s24 = StateBlock(
    id: 's24',
    title: 'S24 · Pause one agent',
    members: const [Member(chat: ChatId(83), name: 'server-reviewer')],
    lines: [
      line(6, 17, 2, 'Review round 3 · server-reviewer'),
      line(5, 16, 48, 'Fixed for round 3, through the gate'),
      line(4, 16, 31, 'Round 2: fix four, accept three in SPEC §21'),
      line(3, 15, 58, 'Round 1: twelve changes asked'),
      line(2, 15, 20, 'Through the gate, in review'),
    ],
    changedAt: at(17, 2),
  );

  static final a24 = StateBlock(
    id: 'a24',
    title: 'A24 · Pause, in the app',
    members: const [Member(chat: ChatId(84), name: 'app-reviewer')],
    lines: [
      line(4, 16, 58, 'Approved · lands with S24'),
      line(3, 16, 20, 'Review round 2 · app-reviewer'),
      line(2, 15, 45, 'Round 1: four changes asked'),
      line(1, 15, 2, 'Through the gate, in review'),
    ],
    changedAt: at(16, 58),
  );

  static final s25 = StateBlock(
    id: 's25',
    title: 'S25 · Projects and notes',
    members: const [Member(chat: ChatId(81), name: 'server-implementer')],
    lines: [
      line(3, 16, 40, 'Approved · lands after S24, on its tree'),
      line(2, 16, 5, 'Review round 1 · server-reviewer'),
      line(1, 15, 30, 'Through the gate, in review'),
    ],
    changedAt: at(16, 40),
    thread: [
      StateEntry(
        id: 'q1',
        kind: StateEntryKind.question,
        text: 'Why does S25 wait for S24?',
        at: at(16, 42),
      ),
      StateEntry(
        id: 'q2',
        kind: StateEntryKind.answer,
        question: 'q1',
        text:
            "Its migration rebuilds chat with S24's new columns, so it has to "
            'land second.',
        at: at(16, 43),
      ),
    ],
  );

  static final a25 = StateBlock(
    id: 'a25',
    title: 'A25 · Projects view',
    lines: [line(1, 16, 15, 'Held by you until the reset')],
    changedAt: at(16, 15),
  );

  static final installed = StateBlock(
    id: 'installed',
    title: 'Installed',
    lines: [
      line(6, 16, 25, 'Windows and phone at a7e19eb · server at 678b52f'),
      line(5, 15, 40, 'Windows and phone at 9c41d02 · server at 5be8e10'),
      line(4, 14, 55, 'Windows at 3f0a9b1 · server at 5be8e10'),
      line(3, 13, 30, 'Windows and phone at 77ac2d4 · server at 2d9f3c6'),
      line(2, 12, 10, 'Server at 2d9f3c6'),
      line(1, 11, 5, 'Windows and phone at 0e15b77 · server at 8a31f05'),
    ],
    changedAt: at(16, 25),
  );

  static final s23 = StateBlock(
    id: 's23',
    title: 'S23 · Members strip',
    lines: [
      line(4, 15, 7, 'S23 and A23 · landed as a7e19eb'),
      line(3, 14, 40, 'Approved · lands with A23'),
      line(2, 13, 50, 'Review round 1 · server-reviewer'),
      line(1, 13, 5, 'Through the gate, in review'),
    ],
    changedAt: at(15, 7),
    droppedAt: at(15, 7),
  );

  /// Round 2's state at rest: S24 and A24 changed since you last looked,
  /// while the chat showed.
  static final atRest = toldOf(
    StateView(
      blocks: [now, s24, a24, s25, a25, installed, s23],
      seenAt: lookedAt,
    ),
  );

  /// Round 2's state as you came to it, before S24's third round and A24's
  /// approval: nothing changed since you last looked.
  static final beforeRest = toldOf(
    StateView(
      blocks: [
        now,
        StateBlock(
          id: s24.id,
          title: s24.title,
          members: s24.members,
          lines: s24.lines.sublist(1),
          changedAt: s24.lines[1].at,
        ),
        StateBlock(
          id: a24.id,
          title: a24.title,
          members: a24.members,
          lines: a24.lines.sublist(1),
          changedAt: a24.lines[1].at,
        ),
        s25,
        a25,
        installed,
        s23,
      ],
      seenAt: lookedAt,
    ),
  );

  /// Round 2's state since you looked at 17:02: S24 and S25 landed and
  /// dropped, a new install, and A25 waiting for the reset, in that order.
  static final since = toldOf(
    StateView(
      blocks: [
        StateBlock(
          id: StateBlock.now,
          lines: [line(15, 18, 51, laterHeadline), ...now.lines],
          changedAt: at(18, 51),
        ),
        StateBlock(
          id: s24.id,
          title: s24.title,
          members: s24.members,
          lines: [line(7, 18, 10, 'S24 and A24 landed'), ...s24.lines],
          changedAt: at(18, 10),
          droppedAt: at(18, 10),
        ),
        a24,
        StateBlock(
          id: s25.id,
          title: s25.title,
          members: s25.members,
          lines: [line(4, 18, 30, 'S25 landed'), ...s25.lines],
          changedAt: at(18, 30),
          droppedAt: at(18, 30),
          thread: s25.thread,
        ),
        StateBlock(
          id: a25.id,
          title: a25.title,
          lines: [line(2, 18, 50, 'A25 waits for the reset'), ...a25.lines],
          changedAt: at(18, 50),
        ),
        StateBlock(
          id: installed.id,
          title: installed.title,
          lines: [
            line(7, 18, 45, 'Windows and phone at 5d2c0db · server at d982a2d'),
            ...installed.lines,
          ],
          changedAt: at(18, 45),
        ),
        s23,
      ],
      seenAt: at(17, 2),
    ),
  );

  /// S25 as [atRest] has it, with a new line at 17:10.
  static final s25Moved = StateBlock(
    id: s25.id,
    title: s25.title,
    members: s25.members,
    lines: [line(4, 17, 10, 'Rebased on S24, through the gate'), ...s25.lines],
    changedAt: at(17, 10),
    thread: s25.thread,
  );

  /// [atRest] with [block] in the place of the block it changes.
  static StateView atRestWith(StateBlock block) => toldOf(
    atRest.copyWith(
      blocks: [
        for (final each in atRest.blocks) each.id == block.id ? block : each,
      ],
    ),
  );

  /// The page's backend on the desktop, at rest unless given: the rail's
  /// [chats], its [decisions], and Round 2's [thread] and [state].
  static FakeBackend backend({
    StateView? state,
    List<ThreadItem>? thread,
    List<Chat>? chats,
    List<Decision>? decisions,
  }) => FakeBackend(
    chats: chats ?? QuietPage.chats,
    threads: {round2.id: thread ?? QuietPage.thread},
    decisions: decisions ?? decisionsAt(restAt),
    decisionViews: views,
    states: {round2.id: state ?? atRest},
  );
}
