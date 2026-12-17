import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/needs_you.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/motion.dart';
import '../support/side_lines.dart' show restMouse;
import '../support/system.dart';
import 'from_agents_test.dart' show foldOf;
import 'new_chat_test.dart' as fresh;
import 'projects_rail_test.dart' show viewLink;
import 'queue_test.dart' as queue;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/tip.dart' show Tip;
import '../support/keys.dart';
import '../support/threads.dart' show restOn;

/// The list's row of [chat].
Finder rowOf(ChatId chat) => find.byWidgetPredicate(
  (widget) => widget is ChatRow && widget.chat.id == chat,
);

/// The avatar drawn from [seed] in what [within] finds.
Finder avatarIn(Finder within, String seed) => find.descendant(
  of: within,
  matching: find.byWidgetPredicate(
    (widget) => widget is Avatar && widget.seed == seed,
  ),
);

/// The seeds of the avatars in what [within] finds, in their order.
List<String> seedsIn(WidgetTester tester, Finder within) => [
  for (final avatar in tester.widgetList<Avatar>(
    find.descendant(of: within, matching: find.byType(Avatar)),
  ))
    avatar.seed,
];

/// The ground the header's team button draws, and the rings of its avatars.
({Color ground, Set<Color?> rings}) teamButtonLookOf(WidgetTester tester) {
  final button = find.byType(TeamButton);
  final ground = tester.widget<DecoratedBox>(
    find.descendant(of: button, matching: find.byType(DecoratedBox)).first,
  );
  return (
    ground: (ground.decoration as BoxDecoration).color!,
    rings: {
      for (final avatar in tester.widgetList<Avatar>(
        find.descendant(of: button, matching: find.byType(Avatar)),
      ))
        avatar.ring,
    },
  );
}

/// The avatar of [chat]'s row in the list.
Avatar rowAvatar(WidgetTester tester, Chat chat) =>
    tester.widget<Avatar>(avatarIn(rowOf(chat.id), chat.avatarSeed));

/// The strip's row of the member named [name].
Finder stripRowOf(String name) => find.widgetWithText(StripRow, name);

/// The avatars of [chat]'s working members, on its row in the list.
Finder minisOf(ChatId chat) =>
    find.descendant(of: rowOf(chat), matching: find.byType(TeamAvatars));

/// The name in the strip's row of the member named [name].
Finder stripNameOf(String name) =>
    find.descendant(of: stripRowOf(name), matching: find.text(name));

/// The avatar in the strip's row of the member named [name].
Avatar stripAvatarOf(WidgetTester tester, String name) => tester.widget<Avatar>(
  find.descendant(of: stripRowOf(name), matching: find.byType(Avatar)),
);

/// [chats] with [member] in place of the chat of its id.
List<Chat> withMember(List<Chat> chats, Chat member) => [
  for (final chat in chats) chat.id == member.id ? member : chat,
];

/// Opens [chat] on [backend] and taps its team button.
Future<void> openStrip(
  WidgetTester tester,
  ChatId chat, {
  required FakeBackend backend,
}) async {
  await pumpApp(tester, backend: backend);
  await queue.showChat(tester, chat);
  await tester.tap(find.byType(TeamButton));
  await settle(tester);
}

/// Search's implementer waiting on its Allow? to push, which Search
/// forwarded to you with its note.
final askingImplementer =
    TeamState.member(
      id: 22,
      name: 'implementer',
      of: ChatState.search,
      kind: AgentKind.codex,
      seed: 'aamy',
      agentId: 't13',
      word: 'blocked',
    ).copyWith(
      approvals: [
        Approval(
          id: 'push-empty-state',
          summary: 'git push origin search-empty-state',
          requestedAt: DateTime(2026, 11, 6, 14, 28),
          tool: 'Bash',
          forward: 'The branch holds the empty state alone; its PR needs it.',
        ),
      ],
    );

/// Search's reviewer, stopped on an error.
final stoppedReviewer = TeamState.member(
  id: 23,
  name: 'reviewer',
  of: ChatState.search,
  kind: AgentKind.codex,
  seed: 'aakn',
  agentId: 't12',
  word: 'error',
).copyWith(state: AgentState.stopped, stop: AgentStop.error);

/// Search's reviewer, whose chat ended: its agent has no terminal.
final endedReviewer = TeamState.member(
  id: 23,
  name: 'reviewer',
  of: ChatState.search,
  kind: AgentKind.codex,
  seed: 'aakn',
  word: 'done',
  status: 'Second opinion sent: B',
);

/// Search's reviewer just started: no terminal yet, as its row says, and
/// nothing in its transcript.
final bareReviewer = TeamState.member(
  id: 23,
  name: 'reviewer',
  of: ChatState.search,
  kind: AgentKind.codex,
  seed: 'aakn',
);

/// Search's reviewer gone before it wrote anything: no terminal and nothing
/// in its transcript, and its row says it had a terminal.
final goneReviewer = bareReviewer.copyWith(hadTerminal: true);

/// Search's reviewer at its terminal, idle, with nothing in its transcript
/// yet.
final silentReviewer = TeamState.member(
  id: 23,
  name: 'reviewer',
  of: ChatState.search,
  kind: AgentKind.codex,
  seed: 'aakn',
  agentId: 't12',
  word: 'idle',
);

/// Search's implementer at work.
final workingImplementer = TeamState.implementer.copyWith(
  state: AgentState.working,
);

void main() {
  testWidgets('Given Search open with its team, '
      'when the pointer rests on Team in its header, '
      'then its tip says Team.', (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));
    await queue.showChat(tester, TeamState.search.id);
    final team = find.descendant(
      of: find.byType(TeamButton),
      matching: find.byType(Tip),
    );

    await restOn(tester, team);

    expect(tipSays(team, 'Team'), findsOneWidget);
  });

  testWidgets("Given the team state's chats, "
      'when the window opens, '
      'then the list has a row for each chat but the members.', (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));

    expect(
      tester
          .widgetList<ChatRow>(find.byType(ChatRow))
          .map((row) => row.chat.id),
      [for (final chat in ChatState.chats) chat.id],
    );
  });

  testWidgets(
    'Given Search with its prototyper at work and its implementer and reviewer not, '
    'when the window opens, '
    "then Search's row shows the prototyper's avatar alone.",
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: TeamState.chats));

      expect(seedsIn(tester, rowOf(TeamState.search.id)), [
        TeamState.search.avatarSeed,
        TeamState.prototyper.avatarSeed,
      ]);
    },
  );

  testWidgets(
    'Given Search with no member at work, and full motion, '
    'when its implementer starts working, '
    "then the implementer's avatar opens in on Search's row within the motion limit.",
    (tester) async {
      final backend = FakeBackend(chats: TeamState.atRest);
      await pumpApp(tester, backend: backend);
      final before = tester.getSize(minisOf(TeamState.search.id)).width;

      backend.chats = withMember(TeamState.atRest, workingImplementer);
      await deliver(tester);
      await tester.pump(midMotion);
      final opening = tester.getSize(minisOf(TeamState.search.id)).width;
      // Its avatar moves on as it works: what has to end by the limit is
      // its opening.
      await tester.pump(motionLimit - midMotion);
      final opened = tester.getRect(minisOf(TeamState.search.id));
      final face = tester.getRect(
        avatarIn(rowOf(TeamState.search.id), workingImplementer.avatarSeed),
      );
      await tester.pump(motionLimit);

      expect(opening, inExclusiveRange(before, opened.width));
      // Whole by then, and still: the avatar inside what the minis take.
      expect(face.left, greaterThanOrEqualTo(opened.left));
      expect(face.right, lessThanOrEqualTo(opened.right));
      expect(opened, tester.getRect(minisOf(TeamState.search.id)));
    },
  );

  testWidgets(
    'Given Search with its implementer at work, and full motion, '
    'when the implementer stops working, '
    "then the implementer's avatar folds away from Search's row within the motion limit.",
    (tester) async {
      final backend = FakeBackend(
        chats: withMember(TeamState.atRest, workingImplementer),
      );
      await pumpApp(tester, backend: backend);
      final before = tester.getSize(minisOf(TeamState.search.id)).width;

      backend.chats = TeamState.atRest;
      await deliver(tester);
      await tester.pump(midMotion);
      final folding = tester.getSize(minisOf(TeamState.search.id)).width;
      final remaining = await settle(tester);

      expect(
        folding,
        inExclusiveRange(
          tester.getSize(minisOf(TeamState.search.id)).width,
          before,
        ),
      );
      expect(midMotion + remaining, lessThanOrEqualTo(motionLimit));
      expect(
        avatarIn(rowOf(TeamState.search.id), workingImplementer.avatarSeed),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Given reduced motion and Search with no member at work, '
    'when its implementer starts working, '
    "then the implementer's avatar is whole on Search's row on the next frame.",
    (tester) async {
      setReducedMotion(tester);
      final backend = FakeBackend(chats: TeamState.atRest);
      await pumpApp(tester, backend: backend);

      backend.chats = withMember(TeamState.atRest, workingImplementer);
      await deliver(tester);
      final next = tester.getSize(minisOf(TeamState.search.id)).width;
      final moving = tester.hasRunningAnimations;
      await tester.pump(motionLimit);

      expect(moving, isFalse);
      expect(next, greaterThan(0));
      expect(next, tester.getSize(minisOf(TeamState.search.id)).width);
    },
  );

  testWidgets(
    'Given Search with its implementer waiting on an Allow? Search forwarded to you, '
    'when the window opens, '
    "then Search's row's avatar carries the dot of a chat that needs you.",
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: withMember(TeamState.atRest, askingImplementer),
        ),
      );

      expect(rowAvatar(tester, TeamState.search).mark, AvatarMark.need);
    },
  );

  testWidgets(
    'Given Search with its reviewer stopped on an error, its stop forwarded to you, '
    'when the window opens, '
    "then Search's row's avatar carries the dot of a stop.",
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: withMember(
            TeamState.atRest,
            stoppedReviewer.copyWith(stopForward: ForwardState.notRunning),
          ),
        ),
      );

      expect(rowAvatar(tester, TeamState.search).mark, AvatarMark.stop);
    },
  );

  testWidgets(
    'Given Search with its implementer waiting on an Allow? Search forwarded to you, '
    'when the window opens, '
    "then Search's row counts it and names it as the implementer's.",
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: withMember(TeamState.atRest, askingImplementer),
        ),
      );

      expect(
        (
          counts: countsOn(tester, 'Search'),
          line: rowReads(tester, 'Search').line,
        ),
        (
          counts: 'gold 1',
          line: 'Allow? · implementer: git push origin search-empty-state',
        ),
      );
    },
  );

  testWidgets(
    'Given Search with its implementer waiting on an Allow? Search forwarded to you, '
    "when the Allow? is clicked in the card beside Search's row, "
    "then the implementer's chat opens, with Back to Search.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: withMember(TeamState.atRest, askingImplementer),
        ),
      );
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(chatRowOf('Search')));
      await tester.pump(Motion.hoverDelay);
      await tester.pump(motionLimit);

      await tester.tap(
        find.descendant(
          of: find.byType(NeedCard),
          matching: find.text('git push origin search-empty-state'),
        ),
      );
      await settle(tester);

      expect(find.widgetWithText(Button, 'Search'), findsOneWidget);
      expect(fresh.inChatArea('implementer'), findsOneWidget);
    },
  );

  testWidgets("Given the implementer's chat open, "
      'when the window shows the list, '
      "then Search's row is the one selected.", (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));

    await queue.showChat(tester, TeamState.implementer.id);

    expect(
      tester
          .widgetList<ChatRow>(find.byType(ChatRow))
          .where((row) => row.selected)
          .map((row) => row.chat.id),
      [TeamState.search.id],
    );
  });

  testWidgets('Given Search open with its team, '
      'when the window shows it, '
      "then its team button shows each member's avatar, the oldest first.", (
    tester,
  ) async {
    await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));

    await queue.showChat(tester, TeamState.search.id);

    expect(seedsIn(tester, find.byType(TeamButton)), [
      TeamState.prototyper.avatarSeed,
      TeamState.implementer.avatarSeed,
      TeamState.reviewer.avatarSeed,
    ]);
  });

  testWidgets(
    'Given Search open with its team at rest, '
    'when the window shows it, '
    "then its team button has no ground, its avatars ringed on the header's page.",
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));

      await queue.showChat(tester, TeamState.search.id);

      final palette = Palette.of(tester.element(find.byType(TeamButton)));
      final look = teamButtonLookOf(tester);
      expect(look.ground.a, 0);
      expect(look.rings, {palette.page});
    },
  );

  testWidgets('Given Search open with its team at rest, '
      'when the mouse rests on its team button, '
      "then it takes the hover's ground, its avatars ringed on it.", (
    tester,
  ) async {
    await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));
    await queue.showChat(tester, TeamState.search.id);

    await restMouse(tester, tester.getCenter(find.byType(TeamButton)));
    await tester.pump(motionLimit);

    final palette = Palette.of(tester.element(find.byType(TeamButton)));
    final look = teamButtonLookOf(tester);
    expect(look.ground, palette.hoverRaised);
    expect(look.rings, {palette.hoverRaised});
  });

  testWidgets(
    'Given Search open with its prototyper at work, its implementer idle and its reviewer done, '
    'when the window shows it, '
    'then its team button fades the implementer and the reviewer, and the prototyper moves.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: TeamState.chats));

      openChat(tester, TeamState.search.id);
      await tester.pump();
      await tester.pump(motionLimit);
      final avatars = {
        for (final avatar in tester.widgetList<Avatar>(
          find.descendant(
            of: find.byType(TeamButton),
            matching: find.byType(Avatar),
          ),
        ))
          avatar.seed: (dim: avatar.dim, working: avatar.working),
      };

      expect(avatars, {
        TeamState.prototyper.avatarSeed: (dim: false, working: true),
        TeamState.implementer.avatarSeed: (dim: true, working: false),
        TeamState.reviewer.avatarSeed: (dim: true, working: false),
      });
    },
  );

  testWidgets(
    'Given Search open with its team at rest, '
    'when its team button is tapped, '
    'then its strip opens under its header with a row per member, the oldest first.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));
      await queue.showChat(tester, TeamState.search.id);

      await tester.tap(find.byType(TeamButton));
      await settle(tester);

      expect(
        tester
            .widgetList<StripRow>(find.byType(StripRow))
            .map((row) => row.name),
        ['prototyper', 'implementer', 'reviewer'],
      );
      expect(
        tester.getRect(find.byType(TeamStrip)).top,
        greaterThanOrEqualTo(tester.getRect(find.byType(TeamButton)).bottom),
      );
      expect(
        tester.getRect(find.byType(ThreadView)).top,
        greaterThanOrEqualTo(tester.getRect(find.byType(TeamStrip)).bottom),
      );
    },
  );

  testWidgets('Given Search open with full motion, '
      'when its team button is tapped, '
      'then its strip grows from its header within the motion limit.', (
    tester,
  ) async {
    await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));
    await queue.showChat(tester, TeamState.search.id);

    await tester.tap(find.byType(TeamButton));
    await tester.pump();
    await tester.pump(midMotion);
    final growing = tester.getRect(foldOf(find.byType(TeamStrip)));
    final remaining = await settle(tester);
    final grown = tester.getRect(foldOf(find.byType(TeamStrip)));

    expect(growing.height, inExclusiveRange(0, grown.height));
    expect(growing.top, grown.top);
    expect(midMotion + remaining, lessThanOrEqualTo(motionLimit));
  });

  testWidgets('Given reduced motion and Search open, '
      'when its team button is tapped, '
      'then its strip is whole on the next frame.', (tester) async {
    setReducedMotion(tester);
    await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));
    await queue.showChat(tester, TeamState.search.id);

    await tester.tap(find.byType(TeamButton));
    await tester.pump();
    final next = tester.getSize(foldOf(find.byType(TeamStrip)));
    final moving = tester.hasRunningAnimations;
    await tester.pump(motionLimit);

    expect(moving, isFalse);
    expect(next, tester.getSize(foldOf(find.byType(TeamStrip))));
  });

  testWidgets("Given Search's strip open, "
      'when its team button is tapped again, '
      'then the strip folds away.', (tester) async {
    await openStrip(
      tester,
      TeamState.search.id,
      backend: FakeBackend(chats: TeamState.atRest),
    );

    await tester.tap(find.byType(TeamButton));
    await settle(tester);

    expect(find.byType(TeamStrip), findsNothing);
  });

  testWidgets('Given Search open with full motion, '
      'when its team button is tapped, '
      'then its strip slides down into its place under the header, '
      'above it a frame later and there once open.', (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));
    await queue.showChat(tester, TeamState.search.id);

    await tester.tap(find.byType(TeamButton));
    await tester.pump();
    final starting = tester.getRect(find.byType(TeamStrip)).top;
    final placeStarting = tester.getRect(foldOf(find.byType(TeamStrip))).top;
    await settle(tester);
    final open = tester.getRect(find.byType(TeamStrip)).top;
    final place = tester.getRect(foldOf(find.byType(TeamStrip))).top;

    expect(starting, lessThan(placeStarting));
    expect(open, place);
  });

  testWidgets("Given Search's strip open, "
      'when its team button is tapped again, '
      'then midway the strip slides up under the header, above its place.', (
    tester,
  ) async {
    await openStrip(
      tester,
      TeamState.search.id,
      backend: FakeBackend(chats: TeamState.atRest),
    );
    final open = tester.getRect(find.byType(TeamStrip));

    await tester.tap(find.byType(TeamButton));
    await tester.pump();
    await tester.pump(midMotion);

    expect(
      tester.getRect(find.byType(TeamStrip)).top,
      inExclusiveRange(open.top - open.height, open.top),
    );
  });

  testWidgets("Given Search's strip open, "
      'when you click its thread, '
      'then the strip folds away.', (tester) async {
    await openStrip(
      tester,
      TeamState.search.id,
      backend: FakeBackend(chats: TeamState.atRest),
    );

    await tester.tap(find.byType(ThreadView));
    await settle(tester);

    expect(find.byType(TeamStrip), findsNothing);
  });

  testWidgets("Given Search's strip open, "
      'when you press Escape, '
      'then the strip folds away.', (tester) async {
    await openStrip(
      tester,
      TeamState.search.id,
      backend: FakeBackend(chats: TeamState.atRest),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);

    expect(find.byType(TeamStrip), findsNothing);
  });

  testWidgets("Given Search's strip open, "
      'when you open Projects and come back to Chats, '
      'then its strip shows closed.', (tester) async {
    await openStrip(
      tester,
      TeamState.search.id,
      backend: FakeBackend(chats: TeamState.atRest),
    );

    await tester.tap(viewLink('Projects'));
    await settle(tester);
    await tester.tap(viewLink('Chats'));
    await settle(tester);

    expect(find.byType(TeamStrip), findsNothing);
  });

  testWidgets(
    "Given Search's strip open, "
    'when the window shows it, '
    "then the implementer's row reads its name, Codex, idle and its status.",
    (tester) async {
      await openStrip(
        tester,
        TeamState.search.id,
        backend: FakeBackend(chats: TeamState.atRest),
      );

      expect(
        [
          for (final text in tester.widgetList<Text>(
            find.descendant(
              of: stripRowOf('implementer'),
              matching: find.byType(Text),
            ),
          ))
            text.data ?? text.textSpan?.toPlainText(),
        ],
        ['implementer', 'Codex', 'idle', 'Waiting for the decision'],
      );
    },
  );

  testWidgets("Given Search's reviewer, whose chat ended, "
      'when its strip opens, '
      "then the reviewer's row reads ended.", (tester) async {
    await openStrip(
      tester,
      TeamState.search.id,
      backend: FakeBackend(chats: withMember(TeamState.atRest, endedReviewer)),
    );

    expect(
      find.descendant(of: stripRowOf('reviewer'), matching: find.text('ended')),
      findsOneWidget,
    );
  });

  testWidgets(
    "Given Search's implementer, its turn ended short on a lost connection, its next try at 14:40, "
    'when its strip opens, '
    "then the implementer's avatar wears the interrupted dot.",
    (tester) async {
      await openStrip(
        tester,
        TeamState.search.id,
        backend: FakeBackend(
          chats: withMember(
            TeamState.atRest,
            TeamState.implementer.copyWith(
              state: AgentState.idle,
              interruption: Interruption(
                cause: InterruptionCause.connection,
                since: DateTime(2026, 11, 6, 14, 20),
                nextTryAt: DateTime(2026, 11, 6, 14, 40),
              ),
            ),
          ),
        ),
      );

      expect(stripAvatarOf(tester, 'implementer').mark, AvatarMark.interrupted);
    },
  );

  testWidgets(
    "Given Search's reviewer, whose chat ended, and its implementer, idle, "
    'when its strip opens, '
    "then the reviewer's avatar and name are faded, unlike the implementer's.",
    (tester) async {
      await openStrip(
        tester,
        TeamState.search.id,
        backend: FakeBackend(
          chats: withMember(TeamState.atRest, endedReviewer),
        ),
      );

      expect(
        [
          stripAvatarOf(tester, 'reviewer').dim,
          stripAvatarOf(tester, 'implementer').dim,
        ],
        [true, false],
      );
      expect(
        opacityOf(tester, stripNameOf('reviewer')),
        lessThan(opacityOf(tester, stripNameOf('implementer'))),
      );
    },
  );

  testWidgets(
    "Given Search's strip open with its reviewer done, and full motion, "
    "when the reviewer's chat ends, "
    "then the reviewer's name fades within the motion limit.",
    (tester) async {
      final backend = FakeBackend(chats: TeamState.atRest);
      await openStrip(tester, TeamState.search.id, backend: backend);

      backend.chats = withMember(TeamState.atRest, endedReviewer);
      await deliver(tester);
      await tester.pump(midMotion);
      final fading = opacityOf(tester, stripNameOf('reviewer'));
      final remaining = await settle(tester);

      expect(
        fading,
        inExclusiveRange(opacityOf(tester, stripNameOf('reviewer')), 1),
      );
      expect(midMotion + remaining, lessThanOrEqualTo(motionLimit));
    },
  );

  testWidgets(
    "Given reduced motion and Search's strip open with its reviewer done, "
    "when the reviewer's chat ends, "
    "then the reviewer's name is faded on the next frame.",
    (tester) async {
      setReducedMotion(tester);
      final backend = FakeBackend(chats: TeamState.atRest);
      await openStrip(tester, TeamState.search.id, backend: backend);

      backend.chats = withMember(TeamState.atRest, endedReviewer);
      await deliver(tester);
      final next = opacityOf(tester, stripNameOf('reviewer'));
      final moving = tester.hasRunningAnimations;
      await tester.pump(motionLimit);

      expect(moving, isFalse);
      expect(next, lessThan(1));
      expect(next, opacityOf(tester, stripNameOf('reviewer')));
    },
  );

  testWidgets("Given Search's reviewer just started, with no terminal yet, "
      'when its strip opens, '
      "then the reviewer's row reads its name and Codex, and no word.", (
    tester,
  ) async {
    await openStrip(
      tester,
      TeamState.search.id,
      backend: FakeBackend(chats: withMember(TeamState.atRest, bareReviewer)),
    );

    expect(
      [
        for (final text in tester.widgetList<Text>(
          find.descendant(
            of: stripRowOf('reviewer'),
            matching: find.byType(Text),
          ),
        ))
          text.data ?? text.textSpan?.toPlainText(),
      ],
      ['reviewer', 'Codex', ''],
    );
  });

  testWidgets(
    "Given Search's strip open, its reviewer at its terminal with nothing in its transcript yet, "
    'when its terminal goes away, '
    "then the reviewer's row reads ended.",
    (tester) async {
      final backend = FakeBackend(
        chats: withMember(TeamState.atRest, silentReviewer),
      );
      await openStrip(tester, TeamState.search.id, backend: backend);

      backend.chats = withMember(TeamState.atRest, goneReviewer);
      await deliver(tester);
      await settle(tester);

      expect(
        find.descendant(
          of: stripRowOf('reviewer'),
          matching: find.text('ended'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given Search's reviewer gone before it wrote anything, its row saying it had a terminal this window never saw, "
    'when its strip opens, '
    "then the reviewer's row reads ended.",
    (tester) async {
      await openStrip(
        tester,
        TeamState.search.id,
        backend: FakeBackend(chats: withMember(TeamState.atRest, goneReviewer)),
      );

      expect(
        find.descendant(
          of: stripRowOf('reviewer'),
          matching: find.text('ended'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets("Given Search's reviewer stopped on an error, "
      'when its strip opens, '
      "then the reviewer's row gives why it stopped as its step.", (
    tester,
  ) async {
    await openStrip(
      tester,
      TeamState.search.id,
      backend: FakeBackend(
        chats: withMember(TeamState.atRest, stoppedReviewer),
      ),
    );

    expect(
      find.descendant(
        of: stripRowOf('reviewer'),
        matching: find.text('Stopped on an error'),
      ),
      findsOneWidget,
    );
  });

  // A member's head shows its name alone, never its first prompt or its
  // transcript's title (L232). The owner, 2026-11-26: "Seems a bad
  // reference that also appears when I open their chats".
  testWidgets(
    "Given Search's strip open, "
    "when the reviewer's row is tapped, "
    "then the reviewer's chat opens with Back to Search, and its name in the team alone (L232).",
    (tester) async {
      await openStrip(
        tester,
        TeamState.search.id,
        backend: FakeBackend(chats: TeamState.atRest),
      );

      await tester.tap(stripRowOf('reviewer'));
      await settle(tester);

      expect(find.widgetWithText(Button, 'Search'), findsOneWidget);
      expect(fresh.inChatArea('reviewer'), findsOneWidget);
    },
  );

  testWidgets("Given the reviewer's chat opened from Search's strip, "
      'when Back is tapped, '
      "then Search's chat shows again, its strip closed, as you left it.", (
    tester,
  ) async {
    await openStrip(
      tester,
      TeamState.search.id,
      backend: FakeBackend(chats: TeamState.atRest),
    );
    await tester.tap(stripRowOf('reviewer'));
    await settle(tester);

    await tester.tap(find.widgetWithText(Button, 'Search'));
    await settle(tester);

    expect(find.byType(TeamButton), findsOneWidget);
    expect(find.byType(TeamStrip), findsNothing);
  });

  testWidgets("Given the reviewer's chat open, "
      'when a message is sent from its composer, '
      "then it goes to the reviewer's chat.", (tester) async {
    final backend = FakeBackend(chats: TeamState.atRest);
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, TeamState.reviewer.id);

    await queue.sendFromComposer(tester, 'Check B with no history too.');
    await deliver(tester);

    expect(backend.sent, [
      (TeamState.reviewer.id, 'Check B with no history too.'),
    ]);
  });

  testWidgets("Given Search's strip open with full motion, "
      "when the reviewer's row is tapped, "
      "then the reviewer's chat rises into place as it fades in.", (
    tester,
  ) async {
    await openStrip(
      tester,
      TeamState.search.id,
      backend: FakeBackend(chats: TeamState.atRest),
    );
    final back = find.widgetWithText(Button, 'Search');

    await tester.tap(stripRowOf('reviewer'));
    await tester.pump();
    await tester.pump(midMotion);
    final rising = tester.getRect(back).top;
    final fading = opacityOf(tester, back);
    final remaining = await settle(tester);

    expect(rising, greaterThan(tester.getRect(back).top));
    expect(fading, inExclusiveRange(0, 1));
    expect(midMotion + remaining, lessThanOrEqualTo(motionLimit));
  });

  testWidgets("Given the reviewer's chat open from Search's with full motion, "
      'when Back is tapped, '
      "then Search's chat comes down into place as it fades in.", (
    tester,
  ) async {
    await openStrip(
      tester,
      TeamState.search.id,
      backend: FakeBackend(chats: TeamState.atRest),
    );
    await tester.tap(stripRowOf('reviewer'));
    await settle(tester);

    await tester.tap(find.widgetWithText(Button, 'Search'));
    await tester.pump();
    await tester.pump(midMotion);
    final coming = tester.getRect(find.byType(TeamButton)).top;
    final fading = opacityOf(tester, find.byType(TeamButton));
    final remaining = await settle(tester);

    expect(coming, lessThan(tester.getRect(find.byType(TeamButton)).top));
    expect(fading, inExclusiveRange(0, 1));
    expect(midMotion + remaining, lessThanOrEqualTo(motionLimit));
  });

  testWidgets("Given reduced motion and Search's strip open, "
      "when the reviewer's row is tapped, "
      "then the reviewer's chat is in place on the next frame.", (
    tester,
  ) async {
    setReducedMotion(tester);
    await openStrip(
      tester,
      TeamState.search.id,
      backend: FakeBackend(chats: TeamState.atRest),
    );
    final back = find.widgetWithText(Button, 'Search');

    await tester.tap(stripRowOf('reviewer'));
    await tester.pump();
    final next = (tester.getRect(back), opacityOf(tester, back));
    final moving = tester.hasRunningAnimations;
    await tester.pump(motionLimit);

    expect(moving, isFalse);
    expect(next, (tester.getRect(back), 1));
  });
}
