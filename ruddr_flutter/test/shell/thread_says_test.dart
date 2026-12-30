import 'package:clock/clock.dart' show Clock;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ChatThreadLine;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show SheetNav;

import '../phone/files_test.dart' show inFileScreen, showFilesOnPhone;
import '../support/app.dart';
import '../support/files_fixtures.dart';
import '../support/keys.dart' show findTip;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/same_threads.dart';
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'files_test.dart' show socketPathRows;
import 'margin_rules_test.dart' show panelTab;
import 'page_margin_test.dart' show n1Card;
import 'page_one_margin_test.dart' show marginWeb, resolvedBackend, resolvedTab;
import 'threads_list_test.dart' show asked, askedWords, countIn;

// What a thread says of itself is the same in every list of threads (L718): a
// resolved one, opened, says who resolved it and when, in words that read
// right on any day (threads.md); one with no reply yet says nothing of
// replies; and its time follows the clock.

/// Design pages' threads, A context with no window, its first, resolved by you
/// on 12 November at 15:40.
ThreadedBackend resolvedByYou() => Threaded.backend()
  ..tellThread(
    ChatThread(
      id: Threaded.context.id,
      chat: Threaded.chat.id,
      number: Threaded.context.number,
      topic: Threaded.context.topic,
      openedAt: Threaded.context.openedAt,
      replies: Threaded.context.replies,
      lastAt: Threaded.context.lastAt,
      yoursIn: true,
      resolvedAt: Threaded.at(15, 40),
      resolvedByAgent: false,
    ),
  );

/// How many times [backend]'s A context with no window says [words] under its
/// title in the panel's Threads, shown under All at [clock]'s time.
Future<int> saysAt(
  WidgetTester tester,
  FakeBackend backend,
  String words, {
  required Clock clock,
}) async {
  await showThreads(tester, backend, clock: clock);
  await tapThenSettle(tester, panelTab('All'));
  return countIn(Threaded.context, find.text(words));
}

/// One thread on a page or on a file, answered and resolved by you.
const resolvedOne = <Same>[
  (words: 'Round the corners.', stands: Stands.resolved),
];

/// The phone's sheet's head over a thread, saying [words].
Finder sheetHeadSaying(String words) =>
    find.descendant(of: find.byType(SheetNav), matching: find.text(words));

/// Opens the one resolved thread from the phone's sheet's list, under
/// Resolved.
Future<void> openResolved(WidgetTester tester) async {
  await tester.tap(
    find.descendant(of: anySheet, matching: find.text('Resolved')),
  );
  await letPageSettle(tester);
  await tester.tap(
    find.descendant(of: anySheet, matching: find.text(resolvedOne[0].words)),
  );
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given a thread of Design pages' you resolved on 12 November at 15:40, "
    'when its Threads show All at 15:46 that day, '
    'then it reads Resolved by you at 15:40.',
    (tester) async {
      final says = await saysAt(
        tester,
        resolvedByYou(),
        'Resolved by you at 15:40',
        clock: drawingClock(DateTime(2026, 11, 12, 15, 46)),
      );

      expect(says, 1);
    },
  );

  testWidgets(
    "Given a thread of Design pages' you resolved on 12 November at 15:40, "
    'when its Threads show All the next morning, '
    'then it reads Resolved by you yesterday.',
    (tester) async {
      final says = await saysAt(
        tester,
        resolvedByYou(),
        'Resolved by you yesterday',
        clock: drawingClock(DateTime(2026, 11, 13, 9)),
      );

      expect(says, 1);
    },
  );

  testWidgets(
    "Given a thread of Design pages' you resolved on 12 November at 15:40, "
    'when its Threads show All three weeks later, '
    'then it reads Resolved by you on Nov 12.',
    (tester) async {
      final says = await saysAt(
        tester,
        resolvedByYou(),
        'Resolved by you on Nov 12',
        clock: drawingClock(DateTime(2026, 12, 3, 9)),
      );

      expect(says, 1);
    },
  );

  testWidgets(
    "Given Design pages' Threads in the panel at 23:55 on 12 November, Pause beside the name's last words from 14:40, "
    'when midnight passes, '
    'then its card says Yesterday in the place of its time.',
    (tester) async {
      await showThreads(
        tester,
        Threaded.backend(),
        clock: drawingClock(DateTime(2026, 11, 12, 23, 55)),
      );
      final before = countIn(Threaded.pause, find.textContaining('Yesterday'));

      await tester.pump(const Duration(minutes: 6));
      await tester.pump();

      expect(
        (
          before: before,
          after: countIn(Threaded.pause, find.textContaining('Yesterday')),
        ),
        (before: 0, after: 1),
      );
    },
  );

  testWidgets(
    'Given a thread you started in Design pages at 15:30, with no reply yet, '
    'when its Threads show in the panel, '
    'then its card and its line in the chat say its time, and nothing of replies.',
    (tester) async {
      final backend = Threaded.backend()
        ..write(Threaded.chat.id, [Threaded.lineOf(asked)])
        ..tellThread(asked)
        ..writeToThread(asked.id, [askedWords]);

      await showThreads(tester, backend);

      final replies = find.textContaining(RegExp(r'\d+ repl(y|ies)'));
      expect(
        (
          time: countIn(asked, find.text('15:30')),
          card: countIn(asked, replies),
          line: find
              .descendant(
                of: find.byWidgetPredicate(
                  (widget) =>
                      widget is ChatThreadLine &&
                      widget.line.thread == asked.id,
                ),
                matching: replies,
              )
              .evaluate()
              .length,
          drawn: lineOf(asked).evaluate().length,
        ),
        (time: 1, card: 0, line: 0, drawn: 1),
      );
    },
  );

  testWidgets("Given a page's note its agent resolved at 14:16, "
      "when its card is opened from the margin's Resolved, "
      'then it reads Resolved by Design pages at 14:16.', (tester) async {
    await startWithPage(tester, resolvedBackend(), marginWeb());
    await openPageExpanded(tester);
    await openThreads(tester);
    await tester.tap(resolvedTab);
    await letPageSettle(tester);

    await tester.tap(n1Card);
    await letPageSettle(tester);

    expect(
      find.descendant(
        of: n1Card,
        matching: find.textContaining(
          'Resolved by Design pages at 14:16',
          findRichText: true,
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets("Given a page's note you resolved at 14:50, "
      "when it's opened whole in the phone's sheet, "
      "then the sheet's head reads Resolved by you at 14:50.", (tester) async {
    await startPhoneWithPage(
      tester,
      pageWith(resolvedOne),
      pageWebWith(resolvedOne),
    );
    await showChat(tester, PagesPage.chat.id);
    await tester.tap(find.text('Open page'));
    await letPageSettle(tester);
    await openThreads(tester);

    await openResolved(tester);

    expect(sheetHeadSaying('Resolved by you at 14:50'), findsOneWidget);
  });

  testWidgets("Given a note on a file's lines you resolved at 15:42, "
      "when it's opened whole in the phone's sheet, "
      "then the sheet's head reads Resolved by you at 15:42.", (tester) async {
    await showFilesOnPhone(tester, fileWith(resolvedOne));
    await openInTree(tester, socketPathRows);
    await tester.tap(inFileScreen(findTip('Threads')));
    await letPageSettle(tester);

    await openResolved(tester);

    expect(sheetHeadSaying('Resolved by you at 15:42'), findsOneWidget);
  });
}
