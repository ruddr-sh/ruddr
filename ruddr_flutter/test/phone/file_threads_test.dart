import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/margin.dart' show CardGround;
import 'package:ruddr_flutter/src/shell/thread_row.dart' show ThreadRow;

import '../shell/files_markdown_test.dart' show threadsDoc;
import '../shell/files_test.dart' show socketPathRows;
import '../support/app.dart' show deliver;
import '../support/decision_panel.dart' show wordsIn;
import '../support/files_fixtures.dart';
import '../support/kept_not_sent.dart' show keptMessage;
import '../support/keys.dart' show findTip;
import '../support/motion.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/reviews.dart' show lineTextReading;
import '../support/same_threads.dart';
import '../support/semantics.dart' show readsSemantics;
import '../support/threads.dart';
import '../support/work_fixtures.dart';
import 'files_markdown_test.dart' show docBackend;
import 'files_test.dart' show inFileScreen, inFileSheet, showFilesOnPhone;

// Threads in the phone's file bar lists the file's notes in the sheet a
// page's stand in (A498), each a row, and a tap on one opens it whole, Back
// going back to the list (A118; L393: the list threw on its unkeyed cards
// since 2026-11-26). A list longer than the sheet scrolls in it, and with no
// note, the sheet says how to start one.

/// Your second note on socket_path.dart, on lines 20–22, after
/// [CodeFiles.macNote].
final secondNote = ChatThread(
  id: const ChatThreadId(52),
  chat: CodeWork.designPages.id,
  number: 4,
  topic: 'Name the socket after the session',
  openedAt: DateTime(2026, 11, 19, 15, 44),
  lastAt: DateTime(2026, 11, 19, 15, 44),
  yoursIn: true,
  lines: (
    folder: CodeFiles.kestrel,
    path: CodeFiles.socketPath,
    first: 20,
    last: 22,
  ),
);

/// [thread]'s row in the sheet's list.
Finder rowOf(ChatThread thread) => fileThreadRow(thread.topic);

/// How many of [CodeFiles.macNote] and [secondNote] the sheet lists, and how
/// many it shows whole.
({int rows, int whole}) inTheSheet() => (
  rows:
      rowOf(CodeFiles.macNote).evaluate().length +
      rowOf(secondNote).evaluate().length,
  whole:
      inFileScreen(cardOf(CodeFiles.macNote)).evaluate().length +
      inFileScreen(cardOf(secondNote)).evaluate().length,
);

/// The rows of the sheet's list that stand whole in sight, between the
/// sheet's sides and over the screen's foot, by their words, as it scrolls
/// from its top to its end a view at a time.
Future<Set<String>> reachedByScrolling(WidgetTester tester) async {
  final list = find.descendant(of: anySheet, matching: find.byType(Scrollable));
  final position = tester.state<ScrollableState>(list.first).position;
  final seen = <String>{};
  for (var to = 0.0; ; to += position.viewportDimension / 2) {
    position.jumpTo(math.min(to, position.maxScrollExtent));
    await tester.pump();
    final view = tester
        .getRect(list.first)
        .intersect(Offset.zero & tester.view.physicalSize);
    for (final element in find.byType(ThreadRow).evaluate()) {
      final row = tester.getRect(
        find.byElementPredicate((each) => each == element),
      );
      if (row.top >= view.top - 1 && row.bottom <= view.bottom + 1) {
        seen.add((element.widget as ThreadRow).text);
      }
    }
    if (to >= position.maxScrollExtent) return seen;
  }
}

/// Opens socket_path.dart in kestrel's Files on the phone, on [backend], and
/// taps Threads in its bar.
Future<void> openFileThreads(WidgetTester tester, FakeBackend backend) async {
  await showFilesOnPhone(tester, backend);
  await openInTree(tester, socketPathRows);
  await tapThenSettle(tester, inFileScreen(findTip('Threads')));
}

void main() {
  readsSemantics();

  group(
    "Given socket_path.dart open in kestrel's Files on the phone, with your two notes on it, on lines 7–13 and 20–22,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
          notes: [CodeFiles.macNote, secondNote],
          said: {
            CodeFiles.macNote.id: <ThreadItem>[CodeFiles.macNoteWords],
            secondNote.id: <ThreadItem>[
              YourMessage(
                id: 'thread:52:y1',
                at: DateTime(2026, 11, 19, 15, 44),
                text: 'Name the socket after the session.',
              ),
            ],
          },
        ),
      );

      testWidgets('when Threads in the file bar is tapped, '
          'then the sheet lists both notes, neither whole.', (tester) async {
        await openFileThreads(tester, backend);

        expect(inTheSheet(), (rows: 2, whole: 0));
      });

      testWidgets(
        'when Threads in the file bar is tapped, and your last words in the first are left Not sent, as its agent ended, '
        'then its row says so in the place of its replies.',
        (tester) async {
          await openFileThreads(tester, backend);
          backend.writeToThread(CodeFiles.macNote.id, [
            keptMessage('And the name on Linux?', notSent: 'its agent ended'),
          ]);
          await deliver(tester);

          expect(
            find.descendant(
              of: rowOf(CodeFiles.macNote),
              matching: find.text('Not sent'),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets("when the first note's row is tapped in Threads' list, "
          'then it opens whole, alone in the sheet.', (tester) async {
        await openFileThreads(tester, backend);

        await tapThenSettle(tester, rowOf(CodeFiles.macNote));

        expect(inTheSheet(), (rows: 0, whole: 1));
      });

      testWidgets(
        "when the first note's row is tapped in Threads' list, "
        'then it stands on the sheet itself, in no box of its own (decisions.md: "Too many borders").',
        (tester) async {
          await openFileThreads(tester, backend);

          await tapThenSettle(tester, rowOf(CodeFiles.macNote));

          expect(
            find.descendant(of: anySheet, matching: find.byType(CardGround)),
            findsNothing,
          );
        },
      );

      testWidgets(
        'when the first note is opened from Threads and Back is pressed, '
        'then the sheet lists both notes again.',
        (tester) async {
          await openFileThreads(tester, backend);
          await tapThenSettle(tester, rowOf(CodeFiles.macNote));

          await tester.binding.handlePopRoute();
          await settle(tester);

          expect(inTheSheet(), (rows: 2, whole: 0));
        },
      );

      testWidgets(
        'when the first note is opened from Threads and ‹ Threads tapped, '
        'then the sheet lists both notes again.',
        (tester) async {
          await openFileThreads(tester, backend);
          await tapThenSettle(tester, rowOf(CodeFiles.macNote));

          await tapThenSettle(
            tester,
            inFileSheet(find.bySemanticsLabel('Back to the threads')),
          );

          expect(inTheSheet(), (rows: 2, whole: 0));
        },
      );

      testWidgets('when the first note is opened from Threads and › tapped, '
          'then the second stands whole, 2 of 2.', (tester) async {
        await openFileThreads(tester, backend);
        await tapThenSettle(tester, rowOf(CodeFiles.macNote));

        await tapThenSettle(tester, inFileSheet(findTip('The thread after')));

        expect(
          (
            second: inFileSheet(cardOf(secondNote)).evaluate().length,
            which: inFileSheet(find.text('2 of 2')).evaluate().length,
          ),
          (second: 1, which: 1),
        );
      });
    },
  );

  testWidgets(
    "Given socket_path.dart open in kestrel's Files on the phone, with thirty notes on it, "
    "when its Threads is opened and the sheet's list scrolled from its top to its end, "
    'then each of the thirty comes into sight in it.',
    (tester) async {
      final thirty = [
        for (var at = 1; at <= 30; at++)
          (words: 'Note $at of thirty.', stands: Stands.answered),
      ];
      await openFileThreads(tester, fileWith(thirty));

      final reached = await reachedByScrolling(tester);

      expect(reached, {for (final note in thirty) note.words});
    },
  );

  testWidgets(
    "Given socket_path.dart open in kestrel's Files on the phone, with no note on it, "
    'when its Threads is opened, '
    'then the sheet says there are none, and how to start one on a line.',
    (tester) async {
      await openFileThreads(tester, fileWith(const []));

      expect(
        wordsIn(tester, anySheet).join(' / '),
        'Threads  0 / Open / Resolved / All / THREADS / 0 / Long-press a line to pin a note to it.',
      );
    },
  );

  group(
    "Given a note on socket_path.dart in kestrel's Files on the phone, which the server holds,",
    () {
      late FakeBackend backend;
      late Completer<void> held;

      setUp(() {
        backend = fileWith(const [
          (words: 'Round the corners.', stands: Stands.answered),
        ]);
      });

      /// Holds the files' notes on their way, made in the test's own zone,
      /// where its frames run, and opens the file's Threads.
      Future<void> openHeld(WidgetTester tester) async {
        held = Completer<void>();
        addTearDown(() => held.isCompleted ? null : held.complete());
        backend.filesNotesHeld = held.future;
        await openFileThreads(tester, backend);
      }

      /// Has the read fail, and waits out the sheet growing to say so.
      Future<void> failRead(WidgetTester tester) async {
        held.completeError(StateError('gone'));
        await settle(tester);
      }

      testWidgets(
        'when its Threads is opened and 600 ms pass, '
        "then the sheet says it's reading them, with no count and no words for none.",
        (tester) async {
          await openHeld(tester);

          await tester.pump(const Duration(milliseconds: 600));

          expect(
            wordsIn(tester, anySheet).join(' / '),
            'Threads / Open / Resolved / All / Reading the threads…',
          );
        },
      );

      testWidgets('when its Threads is opened, 600 ms pass and its notes come, '
          'then the sheet counts it and lists it.', (tester) async {
        await openHeld(tester);
        await tester.pump(const Duration(milliseconds: 600));

        held.complete();
        await letPageSettle(tester);

        expect(
          (
            title: wordsIn(tester, anySheet).first,
            rows: rowsSaid(tester).join(' / '),
          ),
          (title: 'Threads  1', rows: 'Round the corners.'),
        );
      });

      testWidgets(
        "when its Threads is opened and the notes' read fails, "
        "then the sheet says it couldn't read them, with Try again, no count and no words for none.",
        (tester) async {
          await openHeld(tester);

          await failRead(tester);

          expect(
            (
              says: wordsIn(tester, anySheet).join(' / '),
              again: inFileSheet(findTip('Try again')).evaluate().length,
            ),
            (
              says:
                  "Threads / Open / Resolved / All / Couldn't read the threads",
              again: 1,
            ),
          );
        },
      );

      testWidgets(
        "when its Threads is opened, the notes' read fails and Try again is tapped, the server answering, "
        'then the sheet counts it and lists it.',
        (tester) async {
          await openHeld(tester);
          await failRead(tester);
          backend.filesNotesHeld = null;

          await tester.tap(inFileSheet(findTip('Try again')));
          await settle(tester);

          expect(
            (
              title: wordsIn(tester, anySheet).first,
              rows: rowsSaid(tester).join(' / '),
            ),
            (title: 'Threads  1', rows: 'Round the corners.'),
          );
        },
      );
    },
  );

  testWidgets(
    "Given threads.md open in kestrel's Files on the phone, drawn as its page, with no note on it, "
    'when its Threads is opened, '
    'then the sheet says to press anything on the page, as a page does.',
    (tester) async {
      await showFilesOnPhone(tester, docBackend([threadsDoc]));
      await openInTree(tester, ['docs', 'features', 'threads.md']);

      await tapThenSettle(tester, inFileScreen(findTip('Threads')));

      expect(
        wordsIn(tester, anySheet).last,
        'Long-press anything on the page to pin a note to it.',
      );
    },
  );

  testWidgets(
    "Given socket_path.dart open in kestrel's Files on the phone, its chat archived on the server, "
    'when a note on its line 4 is written and sent, '
    'then the sheet says why it was not sent, the words back in its box.',
    (tester) async {
      final backend = fileWith(const [])
        ..threadRefusal = 'the chat is archived';
      await showFilesOnPhone(tester, backend);
      await openInTree(tester, socketPathRows);
      await tester.longPress(
        inFileScreen(
          lineTextReading(
            'String hcSocketPath(Map<String, String> environment) {',
          ),
        ),
      );
      await settle(tester);
      final box = find
          .descendant(of: anySheet, matching: find.byType(EditableText))
          .last;

      await tester.enterText(box, 'Name the session here too.');
      await tester.pump();
      await tester.tap(inFileSheet(find.bySemanticsLabel('Send')));
      await settle(tester);

      expect(
        (
          said: find
              .descendant(
                of: anySheet,
                matching: find.text('Not sent · the chat is archived'),
              )
              .evaluate()
              .length,
          words: tester.widget<EditableText>(box).controller.text,
        ),
        (said: 1, words: 'Name the session here too.'),
      );
    },
  );
}
