import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/background_run.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../phone/team_test.dart' show openTeamSheet, sheetTextsOf;
import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/fixtures.dart';
import '../support/held_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import 'agent_card_test.dart' show agentAvatar;
import 'list_order_test.dart' show rowTexts;
import 'live_line_test.dart' show inThread, lineStop, onLine, openOf;
import 'queue_test.dart' as queue;
import 'screen_view_test.dart' show inScreenView, openScreen;
import 'team_test.dart'
    show minisOf, openStrip, rowAvatar, stripAvatarOf, stripRowOf, withMember;
import '../support/keys.dart' show findTip;

/// What the strip's row of the member named [name] reads, column by column.
List<String?> stripTextsOf(WidgetTester tester, String name) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: stripRowOf(name), matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan?.toPlainText(),
];

void main() {
  group(
    "Given Search's reviewer at rest as its machine tells it, while hc still says it works, "
    'and dart test test/integration left running in the background since 14:19, 12 minutes before the drawing,',
    () {
      final reviewer = TeamState.reviewer.copyWith(
        state: AgentState.working,
        word: 'working',
        machineAtWork: false,
        running: true,
        command: 'dart test test/integration',
        commandSince: DateTime(2026, 11, 6, 14, 19),
      );
      final chats = withMember(TeamState.atRest, reviewer);
      final threads = {
        reviewer.id: [
          AgentMessage(
            id: 'opinion',
            at: DateTime(2026, 11, 6, 14, 20),
            messageId: 'opinion-reply',
            text: 'B reads better; the integration tests run on.',
          ),
        ],
      };

      testWidgets(
        "when Search's strip opens, "
        "then the reviewer's row reads its name, Codex, running, "
        'and the command with since when it runs, as its row in Chats does (held/p1 A).',
        (tester) async {
          setDesktopDrawingSize(tester);
          await openStrip(
            tester,
            TeamState.search.id,
            backend: FakeBackend(chats: chats),
          );

          expect(stripTextsOf(tester, 'reviewer'), [
            'reviewer',
            'Codex',
            'running',
            'dart test test/integration · since 14:19',
          ]);
        },
      );

      test('when its word shows, '
          'then it reads running, in the running look.', () {
        expect(StatusWord.of(reviewer, ended: false), (
          'running',
          WordLook.running,
        ));
      });

      testWidgets(
        "when Search's strip opens, "
        'then the tip of its word running names the command and the 12 minutes it has run.',
        (tester) async {
          await openStrip(
            tester,
            TeamState.search.id,
            backend: FakeBackend(chats: chats),
          );

          expect(
            find.ancestor(
              of: find.descendant(
                of: stripRowOf('reviewer'),
                matching: find.text('running'),
              ),
              matching: findTip('dart test test/integration · 12 min'),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets("when Search's strip opens, "
          "then the reviewer's avatar moves.", (tester) async {
        await openStrip(
          tester,
          TeamState.search.id,
          backend: FakeBackend(chats: chats),
        );

        expect(stripAvatarOf(tester, 'reviewer').working, isTrue);
      });

      testWidgets("when the list shows Search's row, "
          'then it shows the reviewer among its members working.', (
        tester,
      ) async {
        await pumpApp(tester, backend: FakeBackend(chats: chats));

        expect(
          tester.widget<TeamAvatars>(minisOf(TeamState.search.id)).members,
          [reviewer.id],
        );
      });

      testWidgets("when the reviewer's chat opens, "
          'then the avatar in its header moves.', (tester) async {
        await pumpApp(
          tester,
          backend: FakeBackend(chats: chats, threads: threads),
        );

        await queue.showChat(tester, reviewer.id);

        expect(
          tester
              .widget<Avatar>(
                find.descendant(of: agentAvatar, matching: find.byType(Avatar)),
              )
              .working,
          isTrue,
        );
      });

      testWidgets(
        "when Search's team sheet opens on the phone, "
        "then the reviewer's row reads its name, Codex, running, "
        'and the command with since when it runs, as its row in Chats does (held/p1 A).',
        (tester) async {
          setPhoneDrawingSize(tester);

          await openTeamSheet(tester, row: 'Search · Larch', chats: chats);

          expect(sheetTextsOf(tester, 'reviewer'), [
            'reviewer',
            'Codex',
            'running',
            'dart test test/integration · since 14:19',
          ]);
        },
      );

      testWidgets(
        "when the reviewer's chat opens, "
        'then its thread ends, under its last words, on a line naming the command.',
        (tester) async {
          await pumpApp(
            tester,
            backend: FakeBackend(chats: chats, threads: threads),
          );

          await queue.showChat(tester, reviewer.id);

          expect(
            tester.getRect(onLine('dart test test/integration')).top,
            greaterThan(
              tester
                  .getRect(
                    inThread('B reads better; the integration tests run on.'),
                  )
                  .bottom,
            ),
          );
        },
      );

      testWidgets(
        "when the reviewer's chat opens, "
        'then the line says since when the command runs, 14:19 (held/p1 A).',
        (tester) async {
          await pumpApp(
            tester,
            backend: FakeBackend(chats: chats, threads: threads),
          );

          await queue.showChat(tester, reviewer.id);

          expect(onLine(' · since 14:19'), findsOneWidget);
        },
      );

      testWidgets(
        "when the reviewer's chat opens, "
        'then no face stands by the line, and no Stop, as no turn runs (held/p1 A).',
        (tester) async {
          await pumpApp(
            tester,
            backend: FakeBackend(chats: chats, threads: threads),
          );

          await queue.showChat(tester, reviewer.id);

          expect(onLine('dart test test/integration'), findsOneWidget);
          expect(lineStop, findsNothing);
          expect(
            find.descendant(
              of: find.byType(LiveLine),
              matching: find.byType(Avatar),
            ),
            findsNothing,
          );
        },
      );
    },
  );

  testWidgets("Given Search's strip open, its reviewer done with dart test "
      'test/integration running in the background, '
      'when the command reports back, '
      "then the reviewer's row goes from the command back to its status.", (
    tester,
  ) async {
    final backend = FakeBackend(
      chats: withMember(
        TeamState.atRest,
        TeamState.reviewer.copyWith(
          running: true,
          command: 'dart test test/integration',
          commandSince: DateTime(2026, 11, 6, 14, 19),
        ),
      ),
    );
    setDesktopDrawingSize(tester);
    await openStrip(tester, TeamState.search.id, backend: backend);

    final running = stripTextsOf(tester, 'reviewer');
    backend.chats = withMember(TeamState.atRest, TeamState.reviewer);
    await deliver(tester);

    expect(
      [running, stripTextsOf(tester, 'reviewer')],
      [
        [
          'reviewer',
          'Codex',
          'running',
          'dart test test/integration · since 14:19',
        ],
        ['reviewer', 'Codex', 'done', 'Second opinion sent: B'],
      ],
    );
  });

  testWidgets(
    "Given the reviewer's chat open, done with dart test test/integration "
    'running in the background, '
    'when the command reports back, '
    'then the line naming it starts folding away.',
    (tester) async {
      final backend = FakeBackend(
        chats: withMember(
          TeamState.atRest,
          TeamState.reviewer.copyWith(
            running: true,
            command: 'dart test test/integration',
            commandSince: DateTime(2026, 11, 6, 14, 19),
          ),
        ),
      );
      await pumpApp(tester, backend: backend);
      await queue.showChat(tester, TeamState.reviewer.id);

      backend.chats = withMember(TeamState.atRest, TeamState.reviewer);
      await deliver(tester);
      await tester.pump(midMotion);

      expect(openOf(tester), inExclusiveRange(0, 1));
    },
  );

  group(
    "Given Search's prototyper on its turn as its machine tells it, "
    'and dart test test/shell running in it since 14:26, 5 minutes before the drawing,',
    () {
      final chats = withMember(
        TeamState.atRest,
        TeamState.prototyper.copyWith(
          machineAtWork: true,
          running: true,
          command: 'dart test test/shell',
          commandSince: DateTime(2026, 11, 6, 14, 26),
        ),
      );

      testWidgets("when Search's strip opens, "
          "then the prototyper's row reads working, "
          'and the command with the 5 minutes it has run.', (tester) async {
        await openStrip(
          tester,
          TeamState.search.id,
          backend: FakeBackend(chats: chats),
        );

        expect(stripTextsOf(tester, 'prototyper').sublist(2), [
          'working',
          'dart test test/shell · 5 min',
        ]);
      });

      testWidgets("when Search's strip opens, "
          "then the prototyper's avatar moves.", (tester) async {
        await openStrip(
          tester,
          TeamState.search.id,
          backend: FakeBackend(chats: chats),
        );

        expect(stripAvatarOf(tester, 'prototyper').working, isTrue);
      });
    },
  );

  group(
    "Given Search's reviewer done as its machine tells it, two subagents of its own and three commands left running,",
    () {
      final chats = withMember(
        TeamState.atRest,
        TeamState.reviewer.copyWith(
          machineAtWork: false,
          background: BackgroundRuns([
            HeldPage.map,
            HeldPage.styles,
            ...HeldPage.three,
          ]),
        ),
      );

      testWidgets(
        "when Search's strip opens, "
        "then the reviewer's row reads running, and how many of each kind, as its row in Chats does (held/p1 A).",
        (tester) async {
          setDesktopDrawingSize(tester);
          await openStrip(
            tester,
            TeamState.search.id,
            backend: FakeBackend(chats: chats),
          );

          expect(stripTextsOf(tester, 'reviewer').sublist(2), [
            'running',
            '2 subagents at work · 3 commands running',
          ]);
        },
      );

      testWidgets("when Search's team sheet opens on the phone, "
          "then the reviewer's row reads the same words (held/p1 A).", (
        tester,
      ) async {
        setPhoneDrawingSize(tester);

        await openTeamSheet(tester, row: 'Search · Larch', chats: chats);

        expect(sheetTextsOf(tester, 'reviewer').sublist(2), [
          'running',
          '2 subagents at work · 3 commands running',
        ]);
      });
    },
  );

  testWidgets(
    "Given Search's prototyper on its turn, which waits on the subagent it started to Map the review pane as built, "
    "when Search's strip opens, "
    "then the prototyper's row says its own step, Capturing B with no search history, never its subagent's (held/p2 A).",
    (tester) async {
      await openStrip(
        tester,
        TeamState.search.id,
        backend: FakeBackend(
          chats: withMember(
            TeamState.atRest,
            TeamState.prototyper.copyWith(
              machineAtWork: true,
              running: true,
              command: 'Map the review pane as built',
              commandSince: DateTime(2026, 11, 6, 14, 26),
              step: const StepWords('Capturing B with no search history'),
              background: BackgroundRuns([HeldPage.map]),
            ),
          ),
        ),
      );

      expect(stripTextsOf(tester, 'prototyper').sublist(2), [
        'working',
        'Capturing B with no search history',
      ]);
    },
  );

  group(
    "Given Search's prototyper on its turn, at the call that started its second subagent, the first still at work,",
    () {
      final chats = withMember(
        TeamState.atRest,
        TeamState.prototyper.copyWith(
          machineAtWork: true,
          running: true,
          command: "Extract the viewer's styles",
          commandSince: DateTime(2026, 11, 6, 14, 26),
          step: HeldPage.starts(HeldPage.styles),
          background: BackgroundRuns([HeldPage.map, HeldPage.styles]),
        ),
      );

      testWidgets(
        "when Search's strip opens, "
        "then the prototyper's row says 2 subagents at work, as its chat's foot does (held/p1 A).",
        (tester) async {
          await openStrip(
            tester,
            TeamState.search.id,
            backend: FakeBackend(chats: chats),
          );

          expect(stripTextsOf(tester, 'prototyper').sublist(2), [
            'working',
            '2 subagents at work',
          ]);
        },
      );

      testWidgets("when Search's team sheet opens on the phone, "
          "then the prototyper's row says the same words (held/p1 A).", (
        tester,
      ) async {
        setPhoneDrawingSize(tester);

        await openTeamSheet(tester, row: 'Search · Larch', chats: chats);

        expect(sheetTextsOf(tester, 'prototyper').sublist(2), [
          'working',
          '2 subagents at work',
        ]);
      });
    },
  );

  testWidgets(
    "Given Search's prototyper on its turn, polling Run the tests, which it left running 5 minutes ago, while a subagent of its own is on a task of the same words, "
    "when Search's strip opens, "
    "then the prototyper's row says the command it polls, as that is its own step (held/p2 A).",
    (tester) async {
      setDesktopDrawingSize(tester);
      await openStrip(
        tester,
        TeamState.search.id,
        backend: FakeBackend(
          chats: withMember(
            TeamState.atRest,
            TeamState.prototyper.copyWith(
              machineAtWork: true,
              running: true,
              command: 'Run the tests',
              commandSince: DateTime(2026, 11, 6, 14, 26),
              step: const StepWaits('Run the tests', run: 'tests'),
              background: BackgroundRuns([
                HeldPage.command(
                  'tests',
                  'Run the tests',
                  DateTime(2026, 11, 6, 14, 26),
                ),
                HeldPage.subagent('map', 'Run the tests', seconds: 15),
              ]),
            ),
          ),
        ),
      );

      expect(stripTextsOf(tester, 'prototyper').sublist(2), [
        'working',
        'Run the tests · 5 min',
      ]);
    },
  );

  group(
    "Given Search's reviewer done as its machine tells it, with nothing running,",
    () {
      final chats = withMember(
        TeamState.atRest,
        TeamState.reviewer.copyWith(machineAtWork: false),
      );

      testWidgets("when Search's strip opens, "
          "then the reviewer's row reads done, and its status.", (
        tester,
      ) async {
        await openStrip(
          tester,
          TeamState.search.id,
          backend: FakeBackend(chats: chats),
        );

        expect(stripTextsOf(tester, 'reviewer').sublist(2), [
          'done',
          'Second opinion sent: B',
        ]);
      });

      testWidgets("when Search's strip opens, "
          "then the reviewer's avatar rests.", (tester) async {
        await openStrip(
          tester,
          TeamState.search.id,
          backend: FakeBackend(chats: chats),
        );

        expect(stripAvatarOf(tester, 'reviewer').working, isFalse);
      });
    },
  );

  group(
    "Given Search's implementer idle as its machine tells it, with nothing running,",
    () {
      final chats = withMember(
        TeamState.atRest,
        TeamState.implementer.copyWith(machineAtWork: false),
      );

      testWidgets("when Search's strip opens, "
          "then the implementer's row reads idle, and its status.", (
        tester,
      ) async {
        await openStrip(
          tester,
          TeamState.search.id,
          backend: FakeBackend(chats: chats),
        );

        expect(stripTextsOf(tester, 'implementer').sublist(2), [
          'idle',
          'Waiting for the decision',
        ]);
      });

      testWidgets("when Search's strip opens, "
          "then the implementer's avatar rests.", (tester) async {
        await openStrip(
          tester,
          TeamState.search.id,
          backend: FakeBackend(chats: chats),
        );

        expect(stripAvatarOf(tester, 'implementer').working, isFalse);
      });
    },
  );

  testWidgets('Given Design pages done, with flutter build web left running '
      'in the background, '
      'when the list shows it, '
      'then its avatar moves.', (tester) async {
    final designPages = ChatState.designPages.copyWith(
      state: AgentState.idle,
      word: 'done',
      running: true,
      command: 'flutter build web',
      commandSince: DateTime(2026, 11, 6, 14, 25),
    );

    await pumpApp(tester, backend: FakeBackend(chats: [designPages]));

    expect(rowAvatar(tester, designPages).working, isTrue);
  });

  group(
    'Given Design pages done, with flutter build web --release --base-href /ruddr/ --source-maps left running in the background since 14:25,',
    () {
      const command =
          'flutter build web --release --base-href /ruddr/ --source-maps';
      final chats = [
        ChatState.designPages.copyWith(
          state: AgentState.idle,
          word: 'done',
          machineAtWork: false,
          running: true,
          command: command,
          commandSince: DateTime(2026, 11, 6, 14, 25),
        ),
      ];

      testWidgets("when the list shows with the rail at its narrowest, "
          "then Design pages' row reads the command's start cut short with …, "
          'and since 14:25 whole after it (L386).', (tester) async {
        await pumpApp(
          tester,
          backend: FakeBackend(chats: chats),
          frame: FakeFrame(
            sideWidths: const SideWidths(rail: SideWidths.railLeast),
          ),
        );

        final line = rowTexts(tester, 'Design pages · kestrel').last;
        expect(line, endsWith('… · since 14:25'));
        expect(command, startsWith(line.substring(0, line.indexOf('…'))));
      });

      testWidgets('when the list shows on the phone, '
          "then Design pages' row reads the command's start cut short with …, "
          'and since 14:25 whole after it (L386).', (tester) async {
        setPhoneDrawingSize(tester);

        await pumpApp(tester, backend: FakeBackend(chats: chats));

        final line = rowTexts(tester, 'Design pages · kestrel').last;
        expect(line, endsWith('… · since 14:25'));
        expect(command, startsWith(line.substring(0, line.indexOf('…'))));
      });
    },
  );

  testWidgets(
    'Given Design pages done, make web left running in the background since 14:25, '
    'when the list shows with the rail as drawn, '
    "then Design pages' row reads the command whole, and since 14:25.",
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            ChatState.designPages.copyWith(
              state: AgentState.idle,
              word: 'done',
              machineAtWork: false,
              running: true,
              command: 'make web',
              commandSince: DateTime(2026, 11, 6, 14, 25),
            ),
          ],
        ),
      );

      expect(
        rowTexts(tester, 'Design pages · kestrel').last,
        'make web · since 14:25',
      );
    },
  );

  testWidgets(
    "Given Retry fix's screen open on its agent stopped at its own dialog, "
    'when its agent goes on and ends its turn with dart test left running in '
    'the background, '
    "then the screen's header reads done, hc's word for the agent.",
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      final start = clock.now();
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock(
          () => FailedState.drawnAt.add(clock.now().difference(start)),
        ),
      );
      await queue.showChat(tester, ChatState.retryFix.id);
      await openScreen(tester);

      backend.chats = FailedState.atRest(
        FailedState.asking.copyWith(
          approvals: const [],
          word: 'done',
          running: true,
          command: 'dart test',
          commandSince: FailedState.drawnAt,
        ),
      );
      await deliver(tester);

      expect(inScreenView('Retry fix · pebble_sync · done'), findsOneWidget);
    },
  );
}
