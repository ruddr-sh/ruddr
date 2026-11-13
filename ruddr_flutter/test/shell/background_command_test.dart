import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../phone/team_test.dart' show openTeamSheet;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import 'live_line_test.dart' show inThread, lineStop, onLine, openOf;
import 'queue_test.dart' as queue;
import 'screen_view_test.dart' show inScreenView, openScreen;
import 'team_test.dart'
    show
        minisOf,
        openStrip,
        rowAvatar,
        seedsIn,
        stripAvatarOf,
        stripRowOf,
        withMember;

/// What the strip's row of the member named [name] reads, column by column.
List<String?> stripTextsOf(WidgetTester tester, String name) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: stripRowOf(name), matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan?.toPlainText(),
];

void main() {
  group("Given Search's reviewer done, with dart test test/integration "
      'left running in the background since 14:19, '
      '12 minutes before the drawing,', () {
    final reviewer = TeamState.reviewer.copyWith(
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

    testWidgets("when Search's strip opens, "
        "then the reviewer's row reads its name, Codex, working, "
        'and the command with the 12 minutes it has run.', (tester) async {
      await openStrip(
        tester,
        TeamState.search.id,
        backend: FakeBackend(chats: chats),
      );

      expect(stripTextsOf(tester, 'reviewer'), [
        'reviewer',
        'Codex',
        'working',
        'dart test test/integration · 12 min',
      ]);
    });

    test("when hc's word for it shows, "
        'then it reads working, in the working look.', () {
      expect(StatusWord.of(reviewer, ended: false), (
        'working',
        WordLook.working,
      ));
    });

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
        "then the reviewer's avatar is the one of its working members.", (
      tester,
    ) async {
      await pumpApp(tester, backend: FakeBackend(chats: chats));

      expect(seedsIn(tester, minisOf(TeamState.search.id)), [
        reviewer.avatarSeed,
      ]);
    });

    testWidgets("when Search's team sheet opens on the phone, "
        "then the reviewer's row reads its name, Codex, working, "
        'and the command with the 12 minutes it has run.', (tester) async {
      setPhoneDrawingSize(tester);

      await openTeamSheet(tester, row: 'Search · Larch', chats: chats);

      expect(stripTextsOf(tester, 'reviewer'), [
        'reviewer',
        'Codex',
        'working',
        'dart test test/integration · 12 min',
      ]);
    });

    testWidgets("when the reviewer's chat opens, "
        'then its thread ends, under its last words, '
        'on a line naming the command.', (tester) async {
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
    });

    testWidgets("when the reviewer's chat opens, "
        'then the line counts the 12 minutes the command has run.', (
      tester,
    ) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: chats, threads: threads),
      );

      await queue.showChat(tester, reviewer.id);

      expect(onLine('12:00'), findsOneWidget);
    });

    testWidgets("when the reviewer's chat opens, "
        'then its time alone ends the line, with no Stop.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: chats, threads: threads),
      );

      await queue.showChat(tester, reviewer.id);

      expect(lineStop, findsNothing);
      expect(
        tester.getRect(onLine('12:00')).right,
        moreOrLessEquals(tester.getRect(find.byType(LiveLine)).right),
      );
    });
  });

  testWidgets("Given Search's strip open, its reviewer done with dart test "
      'test/integration running in the background, '
      'when the command reports back, '
      "then the reviewer's row goes from working and the command back to done "
      'and its status.', (tester) async {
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
    await openStrip(tester, TeamState.search.id, backend: backend);

    final running = stripTextsOf(tester, 'reviewer');
    backend.chats = withMember(TeamState.atRest, TeamState.reviewer);
    await deliver(tester);

    expect(
      [running, stripTextsOf(tester, 'reviewer')],
      [
        ['reviewer', 'Codex', 'working', 'dart test test/integration · 12 min'],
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

  testWidgets(
    "Given Search's prototyper at work on dart test test/shell in its turn "
    'since 14:26, '
    "when Search's strip opens, "
    "then the prototyper's step reads the command and the 5 minutes it has "
    'run.',
    (tester) async {
      await openStrip(
        tester,
        TeamState.search.id,
        backend: FakeBackend(
          chats: withMember(
            TeamState.atRest,
            TeamState.prototyper.copyWith(
              running: true,
              command: 'dart test test/shell',
              commandSince: DateTime(2026, 11, 6, 14, 26),
            ),
          ),
        ),
      );

      expect(
        stripTextsOf(tester, 'prototyper').last,
        'dart test test/shell · 5 min',
      );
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

  testWidgets(
    "Given Retry fix's screen open on its agent stopped at its own dialog, "
    'when its agent goes on and ends its turn with dart test left running in '
    'the background, '
    "then the screen's header reads working as the agent's word.",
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

      expect(
        inScreenView(
          'Retry fix · pebble_sync · working · screen text from 1 s ago',
        ),
        findsOneWidget,
      );
    },
  );
}
