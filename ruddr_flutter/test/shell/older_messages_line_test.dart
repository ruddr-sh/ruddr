import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/history_wait.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_screen.dart';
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
  matching: find.byType(HistoryOnItsWay),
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
  group('Given Search\'s thread of 30 short questions and answers, read two '
      'a page, each page beginning outside a turn of yours, as the server '
      'says, and each page before the newest held on its way until it is let '
      'come,', () {
    late HeldOlderPages backend;

    setUp(() {
      backend = HeldOlderPages(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: shortTalk(30)},
        pageSize: 2,
        lead: const PageLead(yours: false, turnEnded: true),
      );
    });

    testWidgets('when the chat opens and half a second passes, '
        'then a line stands where its history will.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await tester.pump(halfASecond);
      await tester.pump(motionLimit);

      expect(historyLine, findsOneWidget);
    });

    testWidgets(
      'when the chat opens, half a second passes, and the page before the '
      'newest comes, '
      'then the line stands whole as the page before that is asked for.',
      (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await tester.pump(halfASecond);
        await tester.pump(motionLimit);
        final whole = heightOf(tester, historyLine);
        final asked = backend.asked;

        backend.letOlderCome();
        await untilAskedPast(tester, backend, asked);
        await tester.pump();
        await tester.pump(motionLimit);

        expect(backend.asked, asked + 1);
        expect(historyLine, findsOneWidget);
        expect(heightOf(tester, historyLine), whole);
      },
    );

    testWidgets(
      'when the chat opens, half a second passes, and every page comes, '
      'then the line goes, the newest answer where it stood.',
      (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await tester.pump(halfASecond);
        await tester.pump(motionLimit);
        final newest = rectOf(tester, 'A29.');

        backend.letAllCome();
        await settle(tester);

        expect(historyLine, findsNothing);
        expect(rectOf(tester, 'A29.'), newest);
      },
    );

    testWidgets('when the chat opens on the phone and half a second passes, '
        'then a line stands where its history will.', (tester) async {
      setWindowSize(tester, phoneScreen);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await tester.pump(halfASecond);
      await tester.pump(motionLimit);

      expect(historyLine, findsOneWidget);
    });

    testWidgets(
      'when the chat opens on the phone, half a second passes, and the page '
      'before the newest comes, '
      'then the line stands whole as the page before that is asked for.',
      (tester) async {
        setWindowSize(tester, phoneScreen);
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await tester.pump(halfASecond);
        await tester.pump(motionLimit);
        final whole = heightOf(tester, historyLine);
        final asked = backend.asked;

        backend.letOlderCome();
        await untilAskedPast(tester, backend, asked);
        await tester.pump();
        await tester.pump(motionLimit);

        expect(backend.asked, asked + 1);
        expect(historyLine, findsOneWidget);
        expect(heightOf(tester, historyLine), whole);
      },
    );
  });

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
        'then a line stands where its history will.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await scrollToTop(tester);
      await untilAskedPast(tester, backend, 0);
      await tester.pump(halfASecond);
      await tester.pump(motionLimit);

      expect(historyLine, findsOneWidget);
    });

    testWidgets(
      'when you scroll up to its top, half a second passes, and the page '
      'comes, '
      'then the line goes, the oldest question it showed where it stood.',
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

        expect(historyLine, findsNothing);
        expect(rectOf(tester, question(200)), oldest);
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
      backend = ThreadedBackend(pageSize: 2)..holdOlderPages();
    });

    /// The line at the top of A context with no window's card while its
    /// messages are on their way.
    final cardLine = find.descendant(
      of: cardOf(Threaded.context),
      matching: find.byType(HistoryOnItsWay),
    );

    testWidgets('when its card opens and half a second passes, '
        'then a line stands at the top of its messages.', (tester) async {
      await startThreaded(tester, backend);
      await settle(tester);

      await tester.tap(pillOf(Threaded.context));
      await tester.pump();
      await tester.pump(halfASecond);
      await tester.pump(motionLimit);

      expect(cardLine, findsOneWidget);
      expect(
        tester.getRect(cardLine).bottom,
        lessThanOrEqualTo(
          tester
              .getRect(
                find.descendant(
                  of: cardOf(Threaded.context),
                  matching: find.text(
                    'Good. And the phone?',
                    findRichText: true,
                  ),
                ),
              )
              .top,
        ),
      );
    });

    testWidgets(
      'when its card opens, half a second passes, and its pages come, '
      'then the line goes, your question it started from shown.',
      (tester) async {
        await startThreaded(tester, backend);
        await settle(tester);
        await tester.tap(pillOf(Threaded.context));
        await tester.pump();
        await tester.pump(halfASecond);
        await tester.pump(motionLimit);

        backend.letOlderPagesCome();
        await settle(tester);

        expect(cardLine, findsNothing);
        expect(
          find.descendant(
            of: cardOf(Threaded.context),
            matching: find.textContaining('Before L67', findRichText: true),
          ),
          findsOneWidget,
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
      await startThreaded(tester, ThreadedBackend(pageSize: 2));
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
