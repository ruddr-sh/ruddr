import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/shell/needs_you.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/pause_all.dart';
import '../support/buttons.dart';

// Auto resume, in the window (A127; agents.md, *Auto resume*): while
// Ruddr resumes an agent whose turn ended short, its chat's working line
// and its row say why, and when it tries again; past its 6 hours it waits
// in Needs you with Resume; the status bar's end counts the interrupted,
// and opens Pause all's panel at them. The page's rows were drawn at 14:31
// on Friday, 6 November 2026.

/// Finds [text] on the line of what the agent does now.
Finder onLine(String text) =>
    find.descendant(of: find.byType(LiveLine), matching: find.text(text));

/// [line] on a chat's row in the list.
Finder rowLine(String line) =>
    find.descendant(of: find.byType(ChatRow), matching: find.text(line));

/// Finds [text] in the open chat's thread.
Finder inThread(String text) =>
    find.descendant(of: find.byType(ThreadView), matching: find.text(text));

/// The row of Needs you whose first line reads [line].
Finder needOf(String line) =>
    find.ancestor(of: find.text(line), matching: find.byType(NeedRow));

/// The button of the open panel that reads [label].
Finder panelButton(String label) => find.descendant(
  of: pausingSheet,
  matching: find.byWidgetPredicate(
    (widget) => widget is Button && widget.label == label,
  ),
);

/// Design pages' row in the list, by its first line.
Finder get designPagesRow => find.ancestor(
  of: find.text('Design pages · herdr'),
  matching: find.byType(ChatRow),
);

/// The dot on the avatar of Design pages' row, if any.
AvatarMark? designPagesMark(WidgetTester tester) => tester
    .widget<Avatar>(
      find.descendant(of: designPagesRow, matching: find.byType(Avatar)),
    )
    .mark;

/// Whether Design pages' name stands bold on its row.
bool designPagesBold(WidgetTester tester) {
  FontWeight? weight;
  tester
      .widget<RichText>(
        find.descendant(
          of: designPagesRow,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is RichText &&
                widget.text.toPlainText() == 'Design pages · herdr',
          ),
        ),
      )
      .text
      .visitChildren((span) {
        if (span is TextSpan && span.text == 'Design pages ') {
          weight = span.style?.fontWeight;
          return false;
        }
        return true;
      });
  return (weight?.value ?? 400) >= FontWeight.w600.value;
}

/// A time on the page's day, 6 November 2026.
DateTime at(int hour, int minute) => DateTime(2026, 11, 6, hour, minute);

/// Every chat at rest, Design pages' agent live in t3.
List<Chat> get chats => [
  for (final chat in ChatState.atRest)
    chat.id == ChatState.designPages.id ? chat.copyWith(agentId: 't3') : chat,
];

void main() {
  group('Given Design pages, its Claude at rest,', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(chats: chats);
    });

    testWidgets('when its turn ends short on Claude at capacity, '
        'its next try at 14:36, and its chat opens, '
        'then its working line says Claude is at capacity, '
        'trying again at 14:36.', (tester) async {
      await pumpApp(tester, backend: backend);
      backend.endsShort(
        ChatState.designPages.id,
        Interruption(
          cause: InterruptionCause.capacity,
          since: at(14, 30),
          nextTryAt: at(14, 36),
        ),
      );
      await deliver(tester);

      await showChat(tester, ChatState.designPages.id);

      expect(
        onLine('Claude is at capacity · trying again at 14:36'),
        findsOneWidget,
      );
    });

    testWidgets('when its turn ends short on a lost connection, '
        'two tries in and its next at 14:40, '
        'then its row says Lost connection, '
        'trying again at 14:40, its 3rd.', (tester) async {
      await pumpApp(tester, backend: backend);

      backend.endsShort(
        ChatState.designPages.id,
        Interruption(
          cause: InterruptionCause.connection,
          since: at(14, 20),
          attempt: 2,
          nextTryAt: at(14, 40),
        ),
      );
      await deliver(tester);

      expect(
        rowLine('Lost connection · trying again at 14:40 (3rd)'),
        findsOneWidget,
      );
    });

    testWidgets("when its turn ends short on Claude's usage limit, "
        'its next try a minute past its reset, Monday at 00:10, '
        "and its chat opens, then its working line says Claude's usage "
        'limit ran out, and resumes Mon 00:11.', (tester) async {
      await pumpApp(tester, backend: backend);
      backend.endsShort(
        ChatState.designPages.id,
        Interruption(
          cause: InterruptionCause.usageLimit,
          since: at(14, 30),
          resetsAt: DateTime(2026, 11, 9, 0, 10),
          nextTryAt: DateTime(2026, 11, 9, 0, 11),
        ),
      );
      await deliver(tester);

      await showChat(tester, ChatState.designPages.id);

      expect(
        onLine("Claude's usage limit ran out · resumes Mon 00:11"),
        findsOneWidget,
      );
    });

    testWidgets(
      "when its turn ends short on Claude's usage limit, its reset at 15:10, Ruddr having answered its question at 14:30, its own try five minutes past the reset, at 15:15, "
      'and its chat opens, '
      "then its working line says Claude's usage limit ran out, and resumes 15:10, as Claude goes on then.",
      (tester) async {
        await pumpApp(tester, backend: backend);
        backend.endsShort(
          ChatState.designPages.id,
          Interruption(
            cause: InterruptionCause.usageLimit,
            since: at(14, 30),
            resetsAt: at(15, 10),
            nextTryAt: at(15, 15),
            answeredAt: at(14, 30),
          ),
        );
        await deliver(tester);

        await showChat(tester, ChatState.designPages.id);

        expect(
          onLine("Claude's usage limit ran out · resumes 15:10"),
          findsOneWidget,
        );
      },
    );

    testWidgets("when its turn ends short on Claude's login, "
        'with no next try, then its row says the login was refused, '
        'and that it resumes once you log in.', (tester) async {
      await pumpApp(tester, backend: backend);

      backend.endsShort(
        ChatState.designPages.id,
        Interruption(cause: InterruptionCause.login, since: at(14, 30)),
      );
      await deliver(tester);

      expect(
        rowLine("Claude's login was refused · resumes once you log in"),
        findsOneWidget,
      );
    });

    testWidgets('when its turn ends short on Claude at capacity, '
        'and Ruddr has tried it for 6 hours since 8:30, '
        'then Needs you lists it, Claude was at capacity for 6 hours.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);

      backend.endsShort(
        ChatState.designPages.id,
        Interruption(
          cause: InterruptionCause.capacity,
          since: at(8, 30),
          attempt: 28,
          waitsForYouSince: at(14, 30),
        ),
      );
      await deliver(tester);

      expect(needOf('Claude was at capacity for 6 hours'), findsOneWidget);
    });

    testWidgets('when its turn ends short on Claude at capacity, '
        'Ruddr has tried it for 6 hours, its chat opens, '
        "and its stop's Resume is clicked, "
        'then Ruddr tries it again now.', (tester) async {
      await pumpApp(tester, backend: backend);
      backend.endsShort(
        ChatState.designPages.id,
        Interruption(
          cause: InterruptionCause.capacity,
          since: at(8, 30),
          attempt: 28,
          waitsForYouSince: at(14, 30),
        ),
      );
      await deliver(tester);
      await showChat(tester, ChatState.designPages.id);

      await tester.tap(
        find.descendant(
          of: find.byType(ThreadView),
          matching: find.byWidgetPredicate(
            (widget) => widget is Button && widget.label == 'Resume',
          ),
        ),
        kind: PointerDeviceKind.mouse,
      );
      await deliver(tester);

      expect(backend.resumedInterrupted, [ChatState.designPages.id]);
    });

    testWidgets('when its turn ends short on a lost connection, '
        'and its agent is paused, then its row reads its latest message, '
        'and the status bar counts no agent interrupted.', (tester) async {
      await pumpApp(tester, backend: backend);

      backend.endsShort(
        ChatState.designPages.id,
        Interruption(
          cause: InterruptionCause.connection,
          since: at(14, 20),
          nextTryAt: at(14, 40),
        ),
      );
      backend.chats = [
        for (final chat in backend.chats)
          chat.id == ChatState.designPages.id
              ? chat.copyWith(agentId: null, pausedAt: at(14, 30))
              : chat,
      ];
      await deliver(tester);

      expect(
        (
          latest: rowLine('Drawing the Projects view.').evaluate().length,
          interrupted: find.textContaining('interrupted').evaluate().length,
        ),
        (latest: 1, interrupted: 0),
      );
    });

    testWidgets(
      'when its turn ends short on a lost connection, its next try at 14:40, '
      "then its row's avatar wears the interrupted dot, its name not bold beside it.",
      (tester) async {
        await pumpApp(tester, backend: backend);

        backend.endsShort(
          ChatState.designPages.id,
          Interruption(
            cause: InterruptionCause.connection,
            since: at(14, 20),
            nextTryAt: at(14, 40),
          ),
        );
        await deliver(tester);

        expect(
          (mark: designPagesMark(tester), bold: designPagesBold(tester)),
          (mark: AvatarMark.interrupted, bold: false),
        );
      },
    );

    testWidgets(
      'when its turn ends short on a lost connection, its next try at 14:40, '
      'and its agent works again, '
      "then its row's avatar wears no dot.",
      (tester) async {
        await pumpApp(tester, backend: backend);
        backend.endsShort(
          ChatState.designPages.id,
          Interruption(
            cause: InterruptionCause.connection,
            since: at(14, 20),
            nextTryAt: at(14, 40),
          ),
        );
        await deliver(tester);

        worksAgain(backend, ChatState.designPages.id);
        await deliver(tester);

        expect(designPagesMark(tester), isNull);
      },
    );

    testWidgets('when its turn ends short on Claude at capacity, '
        'and Ruddr has tried it for 6 hours since 8:30, '
        "then its row's avatar wears the stop's dot.", (tester) async {
      await pumpApp(tester, backend: backend);

      backend.endsShort(
        ChatState.designPages.id,
        Interruption(
          cause: InterruptionCause.capacity,
          since: at(8, 30),
          attempt: 28,
          waitsForYouSince: at(14, 30),
        ),
      );
      await deliver(tester);

      expect(designPagesMark(tester), AvatarMark.stop);
    });

    testWidgets(
      'when its turn ends short on a lost connection, its next try at 14:40, '
      'and its agent answers a message of yours at 14:35, '
      "then its row's avatar wears the dot of what needs you.",
      (tester) async {
        await pumpApp(tester, backend: backend);
        backend.endsShort(
          ChatState.designPages.id,
          Interruption(
            cause: InterruptionCause.connection,
            since: at(14, 20),
            nextTryAt: at(14, 40),
          ),
        );
        await deliver(tester);

        backend.chats = [
          for (final chat in backend.chats)
            chat.id == ChatState.designPages.id
                ? chat.copyWith(answeredAt: at(14, 35))
                : chat,
        ];
        await deliver(tester);

        expect(designPagesMark(tester), AvatarMark.need);
      },
    );
  });

  testWidgets(
    "Given Design pages' turn that ended short on Claude at capacity, "
    'and its resume, '
    'when its chat opens, '
    "then its thread draws Claude's error, then Ruddr's resume, "
    'as a line of its run.',
    (tester) async {
      final backend = FakeBackend(
        chats: chats,
        threads: {
          ChatState.designPages.id: [
            YourMessage(
              id: 'ask',
              at: at(14, 10),
              text: 'Draw the Projects view.',
            ),
            AgentMessage(
              id: 'error',
              at: at(14, 20),
              text: 'API Error: Repeated 529 Overloaded errors',
            ),
            Notice(
              id: 'resume',
              at: at(14, 21),
              text: 'Continue where you stopped.',
            ),
          ],
        },
      );
      await pumpApp(tester, backend: backend);

      await showChat(tester, ChatState.designPages.id);

      expect(
        (
          error: inThread(
            'API Error: Repeated 529 Overloaded errors',
          ).evaluate().length,
          resume: find
              .descendant(
                of: find.byType(ThreadView),
                matching: find.text('Continue where you stopped.'),
              )
              .evaluate()
              .length,
        ),
        (error: 1, resume: 1),
      );
    },
  );

  group('Given Design pages at capacity, its next try at 14:36, '
      'and Search on a lost connection, its next try at 14:33,', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(chats: chats, projects: Projects.all)
        ..endsShort(
          ChatState.designPages.id,
          Interruption(
            cause: InterruptionCause.capacity,
            since: at(14, 30),
            nextTryAt: at(14, 36),
          ),
        )
        ..endsShort(
          ChatState.search.id,
          Interruption(
            cause: InterruptionCause.connection,
            since: at(14, 28),
            attempt: 1,
            nextTryAt: at(14, 33),
          ),
        );
    });

    testWidgets('when the window shows, '
        'then the status bar says 2 interrupted, next try 14:33.', (
      tester,
    ) async {
      setDesktopDrawingSize(tester);

      await pumpApp(tester, backend: backend);
      await deliver(tester);

      expect(barSays('2 interrupted · next try 14:33'), findsOneWidget);
    });

    testWidgets('when the bar\'s count is clicked, '
        "then Pause all's panel lists them by cause, "
        'a lost connection first, each with its next try.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await deliver(tester);

      await tester.tap(
        barSays('2 interrupted · next try 14:33'),
        kind: PointerDeviceKind.mouse,
      );
      await opens(tester);

      expect(sheetRows(tester), [
        'Search · Larch | trying again at 14:33 (2nd)',
        'Design pages · herdr | trying again at 14:36',
      ]);
    });

    testWidgets(
      "when the bar's count is clicked, "
      "then the panel's Resume all now stands on the ink with round ends, as Send.",
      (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await deliver(tester);

        await tester.tap(
          barSays('2 interrupted · next try 14:33'),
          kind: PointerDeviceKind.mouse,
        );
        await opens(tester);

        final now = panelButton('Resume all now');
        expect(faceOf(tester, now), inkFace(paletteOf(tester, now)));
      },
    );

    testWidgets('when the bar\'s count is clicked, '
        'and the panel\'s Resume all now, '
        'then Ruddr tries them all again now.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await deliver(tester);
      await tester.tap(
        barSays('2 interrupted · next try 14:33'),
        kind: PointerDeviceKind.mouse,
      );
      await opens(tester);

      await tester.tap(
        panelButton('Resume all now'),
        kind: PointerDeviceKind.mouse,
      );
      await deliver(tester);

      expect(backend.resumeAllsInterrupted, 1);
    });

    testWidgets('when Pause all is held its whole second, '
        'then Pause all is pulled, as it is with none interrupted.', (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await deliver(tester);

      await pullHold(tester, holdButton('Pause all'));

      expect(backend.pauseAlls, [false]);
    });
  });

  group("Given Design pages at capacity, its next try at 14:36, "
      "and Search's implementer on a lost connection, its next try at 14:33,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(chats: TeamState.atRest, projects: Projects.all)
        ..endsShort(
          ChatState.designPages.id,
          Interruption(
            cause: InterruptionCause.capacity,
            since: at(14, 30),
            nextTryAt: at(14, 36),
          ),
        )
        ..endsShort(
          TeamState.implementer.id,
          Interruption(
            cause: InterruptionCause.connection,
            since: at(14, 28),
            attempt: 1,
            nextTryAt: at(14, 33),
          ),
        );
    });

    testWidgets('when the bar\'s count is clicked, '
        'then the panel names the implementer by its name in its team, '
        'and Design pages by its title, each with its next try.', (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await deliver(tester);

      await tester.tap(
        barSays('2 interrupted · next try 14:33'),
        kind: PointerDeviceKind.mouse,
      );
      await opens(tester);

      expect(sheetRows(tester), [
        'implementer · Larch | trying again at 14:33 (2nd)',
        'Design pages · herdr | trying again at 14:36',
      ]);
    });

    testWidgets(
      "when the implementer's resume sets it to work again, its interruption kept while that turn runs, "
      'then the status bar says 1 interrupted, next try 14:36.',
      (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await deliver(tester);

        worksAgain(backend, TeamState.implementer.id);
        await deliver(tester);

        expect(barSays('1 interrupted · next try 14:36'), findsOneWidget);
      },
    );

    testWidgets(
      "when the bar's count is clicked, "
      "and the implementer's resume then sets it to work again, its interruption kept while that turn runs, "
      'then the panel lists Design pages alone, with its next try.',
      (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await deliver(tester);
        await tester.tap(
          barSays('2 interrupted · next try 14:33'),
          kind: PointerDeviceKind.mouse,
        );
        await opens(tester);

        worksAgain(backend, TeamState.implementer.id);
        await deliver(tester);

        expect(sheetRows(tester), [
          'Design pages · herdr | trying again at 14:36',
        ]);
      },
    );

    testWidgets(
      "when the implementer's background command runs on, its turn still ended short, "
      'then the status bar says 2 interrupted, next try 14:33.',
      (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await deliver(tester);

        runsInBackground(backend, TeamState.implementer.id);
        await deliver(tester);

        expect(barSays('2 interrupted · next try 14:33'), findsOneWidget);
      },
    );

    testWidgets("when the bar's count is clicked, "
        "and the implementer's background command then runs on, its turn still ended short, "
        'then the panel lists both, each with its next try.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await deliver(tester);
      await tester.tap(
        barSays('2 interrupted · next try 14:33'),
        kind: PointerDeviceKind.mouse,
      );
      await opens(tester);

      runsInBackground(backend, TeamState.implementer.id);
      await deliver(tester);

      expect(sheetRows(tester), [
        'implementer · Larch | trying again at 14:33 (2nd)',
        'Design pages · herdr | trying again at 14:36',
      ]);
    });
  });

  group(
    "Given Design pages and Search stopped by Claude's usage limit, its reset at 15:10, Ruddr having answered both questions at 14:30, their own tries at 15:15 and 15:16,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(chats: chats, projects: Projects.all)
          ..endsShort(
            ChatState.designPages.id,
            Interruption(
              cause: InterruptionCause.usageLimit,
              since: at(14, 30),
              resetsAt: at(15, 10),
              nextTryAt: at(15, 15),
              answeredAt: at(14, 30),
            ),
          )
          ..endsShort(
            ChatState.search.id,
            Interruption(
              cause: InterruptionCause.usageLimit,
              since: at(14, 30),
              resetsAt: at(15, 10),
              nextTryAt: at(15, 16),
              answeredAt: at(14, 30),
            ),
          );
      });

      testWidgets(
        "when the bar's count is clicked, "
        "then the panel's limit group says it was answered, wait, then go on, beside its cause.",
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(tester, backend: backend);
          await deliver(tester);

          await tester.tap(
            barSays('2 interrupted · next try 15:10'),
            kind: PointerDeviceKind.mouse,
          );
          await opens(tester);

          expect(
            find.descendant(
              of: pausingSheet,
              matching: find.text('answered: wait, then go on'),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets("when the bar's count is clicked, "
          'then each of its rows resumes at the reset, 15:10.', (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await deliver(tester);

        await tester.tap(
          barSays('2 interrupted · next try 15:10'),
          kind: PointerDeviceKind.mouse,
        );
        await opens(tester);

        expect(sheetRows(tester), [
          'Search · Larch | resumes 15:10',
          'Design pages · herdr | resumes 15:10',
        ]);
      });

      testWidgets(
        'when the bar shows at 14:31, and the clock passes the reset at 15:10 with nothing new from the fleet, '
        "then the bar's next try is Ruddr's own, at 15:15.",
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(tester, backend: backend);
          await deliver(tester);

          await tester.pump(const Duration(minutes: 40));

          expect(barSays('2 interrupted · next try 15:15'), findsOneWidget);
        },
      );
    },
  );
}

/// [chat]'s agent with a command it left running in the background, its
/// turn over: at rest as hc says, its interruption still waiting.
void runsInBackground(FakeBackend backend, ChatId chat) => backend.chats = [
  for (final each in backend.chats)
    each.id == chat ? each.copyWith(running: true) : each,
];

/// [chat]'s agent at work again, as the server's row reads on the turn a
/// resume started, its interruption still set until that turn ends.
void worksAgain(FakeBackend backend, ChatId chat) => backend.chats = [
  for (final each in backend.chats)
    each.id == chat
        ? each.copyWith(state: AgentState.working, word: 'working')
        : each,
];
