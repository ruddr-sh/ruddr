import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;

import '../shell/review_threads_stand_test.dart' show sentBackend;
import '../support/decision_read.dart' show paragraphs, readNearFoot, topsOf;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/thread_lines.dart';
import '../support/threads.dart';
import 'review_agent_notes_test.dart' show sheetThread;

// A long thread at a glance on the phone (threads.md, *A long thread, at a
// glance*; thread-lines/p1 A), as test/shell/thread_lines_test.dart holds it
// on the desktop: a note's thread and GitHub's in the sheet, and a chat's in
// Threads.

/// Opens the review on [backend] on the phone, and its thread on the picker's
/// lines 42 to 43, your note's or GitHub's, in its sheet, from the list's
/// Threads.
Future<void> openThreadOnPhone(WidgetTester tester, FakeBackend backend) async {
  await openReviewOnPhone(tester, backend);
  await tester.tap(threadsKey);
  await letPageSettle(tester);
  await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given a review on the phone, and your note on lines 42 to 43 with its agent's answer, then a question and its answer,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = sentBackend(
          noteSaying([
            you('Return before keeping it?'),
            them(long('Yes, a second pick keeps nothing.')),
            you('And when the model is null?'),
            them('It never is.'),
          ]),
        ),
      );

      testWidgets(
        'when its thread opens in its sheet, '
        'then your note, your question and its answer stand whole, and the message between them is a line.',
        (tester) async {
          await openThreadOnPhone(tester, backend);

          expect(standsIn(tester, sheetThread), [
            'Return before keeping it?',
            'line Yes, a second pick keeps nothing.',
            'And when the model is null?',
            'It never is.',
          ]);
        },
      );

      testWidgets('when its line is tapped, '
          'then its message opens.', (tester) async {
        await openThreadOnPhone(tester, backend);

        await tester.tap(
          earlierLine(sheetThread, 'Yes, a second pick keeps nothing.'),
        );
        await letPageSettle(tester);

        expect(
          standsIn(tester, sheetThread)[1],
          'opened Yes, a second pick keeps nothing.',
        );
      });
    },
  );

  testWidgets(
    "Given a review on the phone, and your note on lines 42 to 43 of twelve paragraphs, its agent's answer, then a question and its answer, at the foot of its sheet, "
    'when its line is tapped, '
    'then its first line stays where it stood, frame by frame.',
    (tester) async {
      final backend = sentBackend(
        noteSaying([
          you(paragraphs('Your note', 12)),
          them(long('Yes, a second pick keeps nothing.')),
          you('And when the model is null?'),
          them('It never is.'),
        ]),
      );
      await openThreadOnPhone(tester, backend);
      final first = firstWordsIn(
        sheetThread,
        'Yes, a second pick keeps nothing.',
      );
      await readNearFoot(tester, first, short: 0);
      final stood = tester.getTopLeft(first).dy;

      await tester.tap(first);
      final tops = await topsOf(tester, first);

      expect(
        (
          moved: tops.where((top) => (top - stood).abs() > .01).length,
          stands: standsIn(tester, sheetThread)[1],
        ),
        (moved: 0, stands: 'opened Yes, a second pick keeps nothing.'),
      );
    },
  );

  group(
    "Given PR #212's review on the phone, and tvaldez's thread on GitHub on lines 42 to 43, twelve paragraphs of theirs, your comment there, their answer, then yours again and theirs,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = gitHubSaying([
          them(paragraphs('A pick', 12)),
          you(long('So that it keeps nothing.')),
          them(long('Then it could come first.')),
          you('It does now. Better?'),
          them('Much better, thanks.'),
        ]),
      );

      testWidgets(
        'when it opens in its sheet, '
        'then its first comment, your last and its answer stand whole, and each between them is a line.',
        (tester) async {
          await openThreadOnPhone(tester, backend);

          expect(standsIn(tester, sheetThread), [
            paragraphs('A pick', 1),
            'line So that it keeps nothing.',
            'line Then it could come first.',
            'It does now. Better?',
            'Much better, thanks.',
          ]);
        },
      );

      testWidgets(
        'when it is read to its foot and a line of it tapped, '
        'then its comment opens, its first line where it stood, frame by frame.',
        (tester) async {
          await openThreadOnPhone(tester, backend);
          final first = firstWordsIn(sheetThread, 'Then it could come first.');
          await readNearFoot(tester, first, short: 0);
          final stood = tester.getTopLeft(first).dy;

          await tester.tap(first);
          final tops = await topsOf(tester, first);

          expect(
            (
              moved: tops.where((top) => (top - stood).abs() > .01).length,
              stands: standsIn(tester, sheetThread)[2],
            ),
            (moved: 0, stands: 'opened Then it could come first.'),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages' threads on the phone, one that waits on you with your question, its answer, then another and its answer, "
    'when its chat shows them, '
    'then the first message, your last question and its answer stand whole, and the one between is a line.',
    (tester) async {
      final said = [
        you(long('Does the picker keep the pick?')),
        them(long('Yes, once.')),
        you('And when the model is null?'),
        them('It never is.'),
      ];
      final thread = chatThreadSaying(said);
      await startThreadedPhone(tester, chatSaying(thread, said));

      await goThrough(tester, PanelKind.threads);
      await settle(tester);

      expect(standsIn(tester, cardOf(thread)), [
        'Does the picker keep the pick?',
        'line Yes, once.',
        'And when the model is null?',
        'It never is.',
      ]);
    },
  );

  testWidgets(
    "Given Design pages' threads on the phone, one that waits on you with your question, a short answer that its line holds whole, then another and its answer, "
    'when its chat shows them, '
    'then a screen reader hears a name for each thing it can press.',
    (tester) async {
      final said = [
        you(long('Does the picker keep the pick?')),
        them('Yes, once.'),
        you('And when the model is null?'),
        them('It never is.'),
      ];
      final thread = chatThreadSaying(said);
      await startThreadedPhone(tester, chatSaying(thread, said));

      await goThrough(tester, PanelKind.threads);
      await settle(tester);

      expect(
        (
          line: standsIn(tester, cardOf(thread))[1],
          unnamed: unnamedScreenControls(
            screenReaderNodes().map((node) => node.getSemanticsData()),
          ).length,
        ),
        (line: 'line Yes, once.', unnamed: 0),
      );
    },
  );

  testWidgets(
    "Given Design pages' threads on the phone, one that waits on you with your question, its answer, then another and its answer, "
    "when the first answer's line is tapped, "
    'then a screen reader hears a name for each thing it can press.',
    (tester) async {
      final said = [
        you(long('Does the picker keep the pick?')),
        them(long('Yes, once.')),
        you('And when the model is null?'),
        them('It never is.'),
      ];
      final thread = chatThreadSaying(said);
      await startThreadedPhone(tester, chatSaying(thread, said));
      await goThrough(tester, PanelKind.threads);
      await settle(tester);

      await tester.tap(earlierLine(cardOf(thread), 'Yes, once.'));
      await settle(tester);

      expect(
        (
          line: standsIn(tester, cardOf(thread))[1],
          unnamed: unnamedScreenControls(
            screenReaderNodes().map((node) => node.getSemanticsData()),
          ).length,
        ),
        (line: 'opened Yes, once.', unnamed: 0),
      );
    },
  );
}
