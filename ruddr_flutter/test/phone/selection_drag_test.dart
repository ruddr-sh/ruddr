import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../shell/copy_test.dart' show pressCopy;
import '../shell/selection_drag_test.dart'
    show sixAnswers, startOf, threadScroll;
import '../shell/team_lines_test.dart' show clipboardOf;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';

/// Search's agent's forty steps through the morning, a minute apart from
/// 10:01, each under its time: a thread that scrolls far.
final fortySteps = <ThreadItem>[
  for (var n = 1; n <= 40; n++)
    AgentMessage(
      id: 'step-$n',
      at: DateTime(2026, 11, 6, 10, n),
      messageId: 'step-$n',
      text: 'Step $n of 40 is done.',
    ),
];

/// Opens Search on [thread], at its end, on the phone.
Future<void> openOnPhone(WidgetTester tester, List<ThreadItem> thread) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: thread},
    ),
  );
  await showChat(tester, ChatState.search.id);
}

/// A touch held on [at] until it selects the word there, with frames drawn
/// while it's held, as a screen draws them.
Future<TestGesture> longPressAt(WidgetTester tester, Offset at) async {
  final touch = await tester.startGesture(at);
  await tester.pump(kPressTimeout);
  await tester.pump(kLongPressTimeout);
  return touch;
}

/// Where the selection's start handle takes a touch: the handle further
/// left, of the two a touch can drag.
Offset startHandleOf(WidgetTester tester) {
  final handles = find.byWidgetPredicate(
    (widget) =>
        widget is RawGestureDetector &&
        widget.gestures.containsKey(PanGestureRecognizer),
  );
  return [
    for (final handle in handles.evaluate())
      tester.getRect(find.byWidget(handle.widget)),
  ].reduce((one, other) => one.left <= other.left ? one : other).center;
}

void main() {
  group('Given Search open at the end of six answers on the phone,', () {
    testWidgets(
      'when you long-press the sixth\'s first word, drag on to the start of the fourth\'s words in one move before lifting, and copy, '
      'then the clipboard holds the fourth\'s words, the fifth under its time and the sixth\'s time and first word.',
      (tester) async {
        await openOnPhone(tester, sixAnswers);
        final copied = clipboardOf(tester);

        final touch = await longPressAt(
          tester,
          startOf(tester, 'Committed on') + const Offset(8, 0),
        );
        await touch.moveTo(startOf(tester, 'The last search'));
        await tester.pump();
        await touch.up();
        await tester.pump();
        await pressCopy(tester);

        expect(copied, [
          'The last search stays until you clear it.\n'
              '12:05\n'
              'Rows are 8 px apart now, as the chat list rows are.\n'
              '12:06\n'
              'Committed',
        ]);
      },
    );

    testWidgets(
      'when you long-press the sixth\'s first word, drag its start handle to the start of the fourth\'s words in one move, and copy, '
      'then the clipboard holds the fourth\'s words, the fifth under its time and the sixth\'s time and first word.',
      (tester) async {
        await openOnPhone(tester, sixAnswers);
        final copied = clipboardOf(tester);

        final press = await longPressAt(
          tester,
          startOf(tester, 'Committed on') + const Offset(8, 0),
        );
        await press.up();
        await settle(tester);
        final touch = await tester.startGesture(startHandleOf(tester));
        await touch.moveTo(startOf(tester, 'The last search'));
        await tester.pump();
        await touch.up();
        await tester.pump();
        await pressCopy(tester);

        expect(copied, [
          'The last search stays until you clear it.\n'
              '12:05\n'
              'Rows are 8 px apart now, as the chat list rows are.\n'
              '12:06\n'
              'Committed',
        ]);
      },
    );
  });

  testWidgets(
    'Given Search scrolled up to the start of forty steps on the phone, '
    'when you long-press the eighth\'s first word, drag on to the start of the sixth\'s words in one move before lifting, and copy, '
    'then the clipboard holds the sixth\'s words, the seventh under its time and the eighth\'s time and first word.',
    (tester) async {
      await openOnPhone(tester, fortySteps);
      final scroll = threadScroll(tester);
      scroll.jumpTo(scroll.maxScrollExtent);
      await settle(tester);
      final copied = clipboardOf(tester);

      final touch = await longPressAt(
        tester,
        startOf(tester, 'Step 8 of') + const Offset(8, 0),
      );
      await touch.moveTo(startOf(tester, 'Step 6 of'));
      await tester.pump();
      await touch.up();
      await tester.pump();
      await pressCopy(tester);

      expect(copied, [
        'Step 6 of 40 is done.\n'
            '10:07\n'
            'Step 7 of 40 is done.\n'
            '10:08\n'
            'Step',
      ]);
    },
  );
}
