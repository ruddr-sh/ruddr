import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart'
    show FaceLeaves, OnItsWayFace, OnItsWayLine;
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/thread_fixtures.dart';
import '../support/thread_pages.dart';
import '../support/threads.dart';
import 'thread_list_test.dart' show questionsAndAnswers, question;

// A loading line while older messages come (the owner, 2026-11-15, L145:
// "Still lacking a loading indicator while past chat messages appear when
// the JSONL is being crawled back"): while a thread waits for older
// messages from its record, the line where its history will stand (L100)
// stands at its top, through every page it reads back, and goes as they
// come in.

/// How long a cause of the history's wait holds before its line says it.
const halfASecond = Duration(milliseconds: 500);

/// Search's thread of [count] short messages, your questions and the
/// agent's answers in turn, a minute apart.
List<ThreadItem> shortTalk(int count) => [
  for (var n = 0; n < count; n++)
    if (n.isEven)
      YourMessage(id: 'm$n', at: DateTime(2026, 11, 6, 0, n), text: 'Q$n?')
    else
      AgentMessage(id: 'm$n', at: DateTime(2026, 11, 6, 0, n), text: 'A$n.'),
];

/// The line where the open chat's history will stand while it is on its
/// way.
final historyLine = find.descendant(
  of: find.byType(ThreadView),
  matching: find.byType(OnItsWayLine),
);

/// How tall [line] stands, folding or not; 0 once it's gone.
double heightOf(WidgetTester tester, Finder line) {
  final folds = find.ancestor(
    of: line,
    matching: find.bySubtype<SizeTransition>(),
  );
  if (folds.evaluate().isEmpty) return 0;
  return tester.getSize(folds.first).height;
}

/// Where the open chat's thread draws [text].
Rect rectOf(WidgetTester tester, String text) => tester.getRect(
  find.descendant(
    of: find.byType(ThreadView),
    matching: find.text(text, findRichText: true),
  ),
);

/// Pumps frames until [backend] was asked for more than [asked] pages
/// before the newest, at most two seconds of them.
Future<void> untilAskedPast(
  WidgetTester tester,
  HeldOlderPages backend,
  int asked,
) async {
  for (var frame = 0; frame < 40 && backend.asked <= asked; frame++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  group('Given Search\'s thread of 240 questions and answers, read 40 a '
      'page, each page before the newest held on its way until it is let '
      'come, open,', () {
    late HeldOlderPages backend;

    setUp(() {
      backend = HeldOlderPages(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: questionsAndAnswers(240)},
        pageSize: 40,
      );
    });

    Future<void> scrollToTop(WidgetTester tester) async {
      final position = tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byType(ThreadView),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      position.jumpTo(position.maxScrollExtent);
      await deliver(tester);
    }

    testWidgets('when you scroll up to its top and half a second passes, '
        "then its agent's face stands where its history will, and no line.", (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await scrollToTop(tester);
      await untilAskedPast(tester, backend, 0);
      await tester.pump(halfASecond);
      await tester.pump(motionLimit);

      expect(
        (
          face: historyFaceAtTop.evaluate().length,
          line: historyLine.evaluate().length,
        ),
        (face: 1, line: 0),
      );
    });

    testWidgets(
      'when you scroll up to its top, half a second passes, and the page '
      'comes, '
      'then the face goes, the oldest question it showed where it stood.',
      (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await scrollToTop(tester);
        await untilAskedPast(tester, backend, 0);
        await tester.pump(halfASecond);
        await tester.pump(motionLimit);
        final oldest = rectOf(tester, question(200));

        backend.letOlderCome();
        await settle(tester);

        expect(
          (
            faces: find
                .descendant(
                  of: find.byType(ThreadView),
                  matching: find.byType(OnItsWayFace),
                )
                .evaluate()
                .length,
            oldest: rectOf(tester, question(200)),
          ),
          (faces: 0, oldest: oldest),
        );
      },
    );
    testWidgets(
      'when you scroll up to its top, half a second passes, the page comes and half the rise passes, '
      'then its face has risen from where it stood, fading, as the answer above the oldest question it showed rises in under it, part shown, and that question stays where it stood.',
      (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await scrollToTop(tester);
        await untilAskedPast(tester, backend, 0);
        await tester.pump(halfASecond);
        await tester.pump(motionLimit);
        final stood = tester.getCenter(historyFaceAtTop);
        final oldest = rectOf(tester, question(200));

        backend.letOlderCome();
        await deliver(tester);
        await deliver(tester);
        await tester.pump(Motion.full.long ~/ 2);
        final leaving = find.descendant(
          of: find.byType(FaceLeaves),
          matching: find.byType(OnItsWayFace),
        );
        final answer = find
            .descendant(
              of: find.byType(ThreadView),
              matching: find.textContaining('Answer 199.', findRichText: true),
            )
            .first;

        expect(
          (
            risen: tester.getCenter(leaving).dy < stood.dy,
            fading:
                opacityOf(tester, leaving) > 0 &&
                opacityOf(tester, leaving) < 1,
            answerFading:
                opacityOf(tester, answer) > 0 && opacityOf(tester, answer) < 1,
            oldest: rectOf(tester, question(200)),
          ),
          (risen: true, fading: true, answerFading: true, oldest: oldest),
        );
      },
    );
  });

  testWidgets(
    'Given Search\'s thread of 30 short questions and answers, all on its '
    'newest page, '
    'when the chat opens, you drag it down to its top and half a second '
    'passes, '
    'then no line stands where its history would.',
    (tester) async {
      await pumpApp(
        tester,
        backend: HeldOlderPages(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: shortTalk(30)},
          pageSize: 40,
        ),
      );
      await showChat(tester, ChatState.search.id);

      await tester.drag(find.byType(ThreadView), const Offset(0, 300));
      await tester.pump(halfASecond);
      await tester.pump(motionLimit);

      expect(historyLine, findsNothing);
    },
  );

  group('Given Design pages\' thread A context with no window, read two '
      'messages a page, each page before its newest held on its way,', () {
    late ThreadedBackend backend;

    setUp(() {
      backend = ThreadedBackend(threadPageSize: 2)..holdOlderPages();
    });

    /// The face at the top of A context with no window's card while its
    /// messages are on their way, and as it leaves.
    final cardFace = find.descendant(
      of: cardOf(Threaded.context),
      matching: find.byType(OnItsWayFace),
    );

    /// What A context with no window's card draws of [text].
    Finder inCard(String text) => find.descendant(
      of: cardOf(Threaded.context),
      matching: find.textContaining(text, findRichText: true),
    );

    testWidgets(
      'when its card opens and half a second passes, '
      'then its agent\'s face stands at the top of its messages over "Reading the history…", above your question on its newest page.',
      (tester) async {
        await startThreaded(tester, backend);
        await settle(tester);

        await tester.tap(pillOf(Threaded.context));
        await tester.pump();
        await tester.pump(halfASecond);
        await tester.pump(motionLimit);

        expect(
          (
            says: find
                .descendant(
                  of: cardFace,
                  matching: find.text('Reading the history…'),
                )
                .evaluate()
                .length,
            above:
                tester.getRect(cardFace).bottom <=
                tester.getRect(inCard('Good. And the phone?')).top,
            line: find
                .descendant(
                  of: cardOf(Threaded.context),
                  matching: find.byType(OnItsWayLine),
                )
                .evaluate()
                .length,
          ),
          (says: 1, above: true, line: 0),
        );
      },
    );

    testWidgets(
      'when its card opens, half a second passes, its pages come and half the rise passes, '
      'then its face has risen from where it stood, fading, as your question it started from rises in under it, part shown.',
      (tester) async {
        await startThreaded(tester, backend);
        await settle(tester);
        await tester.tap(pillOf(Threaded.context));
        await tester.pump();
        await tester.pump(halfASecond);
        await tester.pump(motionLimit);
        final stood = tester.getCenter(cardFace);

        backend.letOlderPagesCome();
        await deliver(tester);
        await deliver(tester);
        await deliver(tester);
        await tester.pump(Motion.full.long ~/ 2);
        final leaving = find.descendant(
          of: find.byType(FaceLeaves),
          matching: cardFace,
        );
        final question = opacityOf(tester, inCard('Before L67'));

        expect(
          (
            risen: tester.getCenter(leaving).dy < stood.dy,
            fading:
                opacityOf(tester, leaving) > 0 &&
                opacityOf(tester, leaving) < 1,
            question: question > 0 && question < 1,
          ),
          (risen: true, fading: true, question: true),
        );
      },
    );

    testWidgets(
      'when its card opens, half a second passes, its pages come and the rise ends, '
      'then your question it started from shows whole, and no face stands in its card.',
      (tester) async {
        await startThreaded(tester, backend);
        await settle(tester);
        await tester.tap(pillOf(Threaded.context));
        await tester.pump();
        await tester.pump(halfASecond);
        await tester.pump(motionLimit);

        backend.letOlderPagesCome();
        await settle(tester);

        expect(
          (
            question: opacityOf(tester, inCard('Before L67')),
            face: cardFace.evaluate().length,
          ),
          (question: 1.0, face: 0),
        );
      },
    );
  });

  testWidgets(
    'Given Design pages\' thread A context with no window, read two messages '
    'a page, three pages long, '
    'when its card opens, '
    'then it shows your question it started from.',
    (tester) async {
      await startThreaded(tester, ThreadedBackend(threadPageSize: 2));
      await settle(tester);

      await tapThenSettle(tester, pillOf(Threaded.context));

      expect(
        find.descendant(
          of: cardOf(Threaded.context),
          matching: find.text(Threaded.askContext.text, findRichText: true),
        ),
        findsOneWidget,
      );
    },
  );
}
