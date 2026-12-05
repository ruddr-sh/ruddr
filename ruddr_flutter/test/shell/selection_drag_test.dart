import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'copy_test.dart'
    show aMouse, answerOpens, openFormatted, pressCopy, questionOpens;
import 'team_lines_test.dart' show clipboardOf;

/// Search's agent's answers through the morning, a minute apart from 12:01,
/// each under its time.
final sixAnswers = <ThreadItem>[
  for (final (n, text) in const [
    'The results list is in.',
    'Filters are in: kind and date, under the field.',
    'The date filter takes a range now.',
    'The last search stays until you clear it.',
    'Rows are 8 px apart now, as the chat list rows are.',
    'Committed on search-filters.',
  ].indexed)
    AgentMessage(
      id: 'answer-${n + 1}',
      at: DateTime(2026, 11, 6, 12, n + 1),
      messageId: 'answer-${n + 1}',
      text: text,
    ),
];

/// Where the words of the message that holds [text] start, in the open
/// chat's thread.
Offset startOf(WidgetTester tester, String text) =>
    tester
        .getRect(
          find.descendant(
            of: find.byType(ThreadView),
            matching: find.textContaining(text),
          ),
        )
        .centerLeft +
    const Offset(1, 0);

/// Opens Search on [thread], at its end, on the desktop's drawing.
Future<void> openOnDesktop(WidgetTester tester, List<ThreadItem> thread) =>
    openFormatted(
      tester,
      FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: thread},
      ),
    );

/// A mouse pressed at [at], having come to rest over it first, as a mouse
/// does before it presses.
Future<TestGesture> pressMouseAt(WidgetTester tester, Offset at) async {
  final mouse = await aMouse(tester);
  await mouse.moveTo(at);
  await tester.pump();
  await mouse.down(at);
  await tester.pump();
  return mouse;
}

/// The thread's scroll, which a scrollbar's drag moves: its own, around
/// any a message holds, as a wide table's.
ScrollPosition threadScroll(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byType(ThreadView),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

final desktop = TargetPlatformVariant.only(TargetPlatform.windows);

void main() {
  group('Given Search open at the end of six answers on the desktop,', () {
    testWidgets(
      'when you drag from the start of the sixth\'s words to the fourth\'s in one move and copy, '
      'then the clipboard holds the fourth\'s words, the fifth under its time and the sixth\'s time.',
      (tester) async {
        await openOnDesktop(tester, sixAnswers);
        final copied = clipboardOf(tester);

        final mouse = await pressMouseAt(
          tester,
          startOf(tester, 'Committed on'),
        );
        await mouse.moveTo(startOf(tester, 'The last search'));
        await tester.pump();
        await mouse.up();
        await pressCopy(tester);

        expect(copied, [
          'The last search stays until you clear it.\n'
              '12:05\n'
              'Rows are 8 px apart now, as the chat list rows are.\n'
              '12:06',
        ]);
      },
      variant: desktop,
    );

    testWidgets(
      'when you click the start of the sixth\'s words, Shift+click the start of the fourth\'s and copy, '
      'then the clipboard holds the fourth\'s words, the fifth under its time and the sixth\'s time.',
      (tester) async {
        await openOnDesktop(tester, sixAnswers);
        final copied = clipboardOf(tester);

        final mouse = await pressMouseAt(
          tester,
          startOf(tester, 'Committed on'),
        );
        await mouse.up();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        final fourth = startOf(tester, 'The last search');
        await mouse.moveTo(fourth);
        await mouse.down(fourth);
        await mouse.up();
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();
        await pressCopy(tester);

        expect(copied, [
          'The last search stays until you clear it.\n'
              '12:05\n'
              'Rows are 8 px apart now, as the chat list rows are.\n'
              '12:06',
        ]);
      },
      variant: desktop,
    );

    testWidgets(
      'when you press at the start of the sixth\'s words, an answer arrives, and as it opens in you drag to the start of the fourth\'s in one move and copy, '
      'then the clipboard holds the fourth\'s words, the fifth under its time and the sixth\'s time.',
      (tester) async {
        final backend = FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: sixAnswers},
        );
        await openFormatted(tester, backend);
        final copied = clipboardOf(tester);

        final mouse = await pressMouseAt(
          tester,
          startOf(tester, 'Committed on'),
        );
        backend.write(ChatState.search.id, [
          AgentMessage(
            id: 'answer-7',
            at: DateTime(2026, 11, 6, 12, 7),
            messageId: 'answer-7',
            text: 'The empty state is next.',
          ),
        ]);
        await deliver(tester);
        await tester.pump(midMotion);
        await mouse.moveTo(startOf(tester, 'The last search'));
        await tester.pump();
        await mouse.up();
        await settle(tester);
        await pressCopy(tester);

        expect(copied, [
          'The last search stays until you clear it.\n'
              '12:05\n'
              'Rows are 8 px apart now, as the chat list rows are.\n'
              '12:06',
        ]);
      },
      variant: desktop,
    );
  });

  testWidgets(
    'Given Search scrolled up to the start of its long thread on the desktop, '
    'when you drag from the start of its second answer\'s words to its first\'s in one move and copy, '
    'then the clipboard holds the first answer\'s words, your message under its time and the second\'s time.',
    (tester) async {
      await openOnDesktop(tester, ChatState.searchLongThread);
      final scroll = threadScroll(tester);
      scroll.jumpTo(scroll.maxScrollExtent);
      await settle(tester);
      final copied = clipboardOf(tester);

      final mouse = await pressMouseAt(
        tester,
        startOf(tester, 'Filters are in'),
      );
      await mouse.moveTo(startOf(tester, 'The results list is in'));
      await tester.pump();
      await mouse.up();
      await pressCopy(tester);

      expect(copied, [
        'The results list is in. The filters and the empty state are next.\n'
            '09:10\n'
            'Filters first.\n'
            '09:14',
      ]);
    },
    variant: desktop,
  );

  group('Given Search open on its formatted thread on the desktop,', () {
    testWidgets(
      'when you drag from the start of the agent\'s answer to the start of your question in one move and copy, '
      'then the clipboard holds your question whole, its code too, and the answer\'s time.',
      (tester) async {
        await openOnDesktop(tester, FormattedState.thread);
        final copied = clipboardOf(tester);

        final mouse = await pressMouseAt(tester, startOf(tester, answerOpens));
        await mouse.moveTo(startOf(tester, questionOpens));
        await tester.pump();
        await mouse.up();
        await pressCopy(tester);

        expect(copied, [
          'Can B keep the field under the thumb with no history? '
              'Use the no-history fixture.\n'
              '14:41',
        ]);
      },
      variant: desktop,
    );

    testWidgets(
      'when you drag from the start of its table\'s last row straight up to the foot of its list\'s last line, on up through that line to the start of the answer, and copy, '
      'then the clipboard holds the answer down to that row, the list\'s code too.',
      (tester) async {
        await openOnDesktop(tester, FormattedState.thread);
        final copied = clipboardOf(tester);
        final lastRow = startOf(tester, 'Desktop');
        final listsLastLine = tester.getRect(
          find.textContaining('Field: it stays above the keyboard'),
        );

        final mouse = await pressMouseAt(tester, lastRow);
        await mouse.moveTo(Offset(lastRow.dx, listsLastLine.bottom));
        await tester.pump();
        await mouse.moveTo(Offset(lastRow.dx, listsLastLine.center.dy));
        await tester.pump();
        await mouse.moveTo(startOf(tester, answerOpens));
        await tester.pump();
        await mouse.up();
        await pressCopy(tester);

        expect(copied, [
          'It does, at both widths. What changed in B:\n'
              'Empty state: three suggestions stand in for recent searches.\n'
              'Field: it stays above the keyboard, where SearchBar.bottom puts it.\n'
              'flutter test test/search/empty_state_test.dart '
              '--plain-name \'no history\'\n'
              'Taps to search A B\n'
              'Phone 2 1',
        ]);
      },
      variant: desktop,
    );
  });
}
