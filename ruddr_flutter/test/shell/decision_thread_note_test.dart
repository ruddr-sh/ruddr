import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/copy_button.dart';
import 'package:ruddr_flutter/src/shell/decision_field.dart' show PinChip;
import 'package:ruddr_flutter/src/shell/decision_thread.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadNote;
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/unread_dot.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/motion.dart';
import '../support/phone_decision.dart';
import '../support/semantics.dart';
import 'copy_test.dart' show click, copyShown;
import 'team_lines_test.dart' show clipboardOf;

// A decision's thread is drawn as every other thread is (small-r5/p2 A;
// design page 123, `#thread-a`): your words plain, under a line that says
// what they're on or what they answered, and when; the agent's under its
// face; Copy, and the dot of a reply you hadn't read, as in the others.

/// Your note [text] at 14:[minute] on version [version], pinned to [pin],
/// or on [element] of its page.
DecisionEntry noted(
  String id,
  int minute,
  String text, {
  required int version,
  String? pin,
  String? element,
}) => DecisionEntry(
  id: id,
  kind: DecisionEntryKind.note,
  at: DateTime(2026, 11, 6, 14, minute),
  version: version,
  pin: pin,
  path: element == null ? null : '#flags > button:nth-child(2)',
  element: element,
  text: text,
);

/// Your answer of [options] at 14:[minute], with [words] or none.
DecisionEntry answered(
  String id,
  int minute,
  List<String> options, {
  String? words,
}) => DecisionEntry(
  id: id,
  kind: DecisionEntryKind.answer,
  at: DateTime(2026, 11, 6, 14, minute),
  version: 1,
  options: options,
  text: words,
);

/// Its agent's reply [text] at 14:[minute].
DecisionEntry replied(String id, int minute, String text) => DecisionEntry(
  id: id,
  kind: DecisionEntryKind.reply,
  at: DateTime(2026, 11, 6, 14, minute),
  text: text,
);

/// P8 at v1, or at v2 once A was patched, with [thread].
FakeBackend p8With(List<DecisionEntry> thread, {bool replyUnseen = false}) {
  final patched = thread.any((each) => each.kind == DecisionEntryKind.patch);
  final version = patched ? 2 : 1;
  final view = patched ? DecisionsPage.p8Patched : DecisionsPage.p8View;
  return DecisionsPage.backend(
    decisions: DecisionsPage.decisionsWith(
      DecisionsPage.p8.copyWith(
        latestVersion: version,
        seenVersion: version,
        replyUnseen: replyUnseen,
      ),
    ),
    views: {DecisionsPage.p8.id: view.copyWith(thread: thread)},
  );
}

/// The words of P8's thread in the side panel, under its heading.
List<String> talkOf(WidgetTester tester) =>
    wordsIn(tester, inPanel(find.byType(DecisionThread))).skip(2).toList();

/// The note, the answer or the reply in the thread whose words hold [text].
Finder entryOf(String text) => find.ancestor(
  of: find.textContaining(text, findRichText: true),
  matching: find.byType(ThreadNote),
);

/// The words of the replies in the thread that a dot leads, in order.
List<String> dotted(WidgetTester tester) => [
  for (final note in tester.widgetList<ThreadNote>(
    find.ancestor(
      of: find.byType(UnreadDot),
      matching: find.descendant(
        of: find.byType(DecisionThread),
        matching: find.byType(ThreadNote),
      ),
    ),
  ))
    wordsIn(tester, find.byWidget(note)).last,
];

void main() {
  readsSemantics();

  testWidgets(
    'Given P8 in the side panel, your notes at v1 on the question, on A, on a capture of A and on Flags 2 of its page, A patched, and a note of yours on B since, '
    'when it shows, '
    'then over the words of each stands what it is on, and v1 where the patch came since, with when.',
    (tester) async {
      final backend = p8With([
        noted('n1', 30, 'Which screen is primary?', version: 1, pin: 'q'),
        noted('n2', 31, 'Pop out, or Expand?', version: 1, pin: 'A'),
        noted(
          'n3',
          32,
          'The panel is cut.',
          version: 1,
          pin: 'a.desktop.2560.light.png',
        ),
        noted('n4', 33, 'Is it ours?', version: 1, element: 'Flags 2'),
        DecisionsPage.p8Patch,
        noted('n5', 40, 'Beside the app?', version: 2, pin: 'B'),
      ]);

      await showDecision(tester, backend, DecisionsPage.p8.id);

      expect(talkOf(tester), [
        'at v1 · 14:30',
        'Which screen is primary?',
        'on A',
        'at v1 · 14:31',
        'Pop out, or Expand?',
        'on a.desktop.2560.light',
        'at v1 · 14:32',
        'The panel is cut.',
        'On “Flags 2”',
        'at v1 · 14:33',
        'Is it ours?',
        'v2',
        'Patched A',
        'on B',
        '14:40',
        'Beside the app?',
      ]);
    },
  );

  testWidgets(
    'Given P8 in the side panel, answered A with no words, then A again with As drawn., '
    'when it shows, '
    'then what each answered and when stand over its words, the first with none under them.',
    (tester) async {
      final backend = p8With([
        answered('n1', 41, ['A']),
        answered('n2', 44, ['A'], words: 'As drawn.'),
      ]);

      await showDecision(tester, backend, DecisionsPage.p8.id);

      expect(talkOf(tester), [
        'answered A',
        '14:41',
        'answered A',
        '14:44',
        'As drawn.',
      ]);
    },
  );

  testWidgets(
    'Given P3, of several choices, in the side panel, answered 1 and 3 at 14:41, '
    'when it shows, '
    'then the answer says 1, 3 over its words.',
    (tester) async {
      final backend = DecisionsPage.backend(
        views: {
          DecisionsPage.p3.id: DecisionsPage.p3View.copyWith(
            thread: [
              answered('n1', 41, ['1', '3'], words: 'The harness can wait.'),
            ],
          ),
        },
      );

      await showDecision(tester, backend, DecisionsPage.p3.id);

      expect(talkOf(tester), [
        'answered 1, 3',
        '14:41',
        'The harness can wait.',
      ]);
    },
  );

  group(
    "Given P8 in the side panel, your note on A, the patch it brought and Design pages' reply,",
    () {
      late FakeBackend backend;

      setUp(() => backend = p8With(DecisionsPage.p8Thread.thread));

      /// Shows P8, its thread in sight, and gives the pointer.
      Future<TestGesture> showThread(WidgetTester tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await tester.ensureVisible(
          inThread(find.text(DecisionsPage.p8Note.text!)),
        );
        await settle(tester);
        return mouseIn(tester);
      }

      testWidgets(
        'when it shows, '
        "then your words start where the line over them does, and where Design pages' face does, with no face of yours.",
        (tester) async {
          await showDecision(tester, backend, DecisionsPage.p8.id);

          final words = tester.getTopLeft(
            inThread(find.text(DecisionsPage.p8Note.text!)),
          );
          final line = tester.getTopLeft(inThread(find.byType(PinChip)));
          final face = tester.getTopLeft(inThread(find.byType(Avatar)));
          expect((line.dx, face.dx), (words.dx, words.dx));
          expect(line.dy, lessThan(words.dy));
          expect(inThread(find.byType(YouDisc)), findsNothing);
        },
      );

      testWidgets(
        "when the pointer rests on your note, "
        'then its Copy stands after the line over your words, clear of both.',
        (tester) async {
          final mouse = await showThread(tester);
          final itsCopy = find.descendant(
            of: entryOf(DecisionsPage.p8Note.text!),
            matching: find.byType(CopyButton),
          );

          await mouse.moveTo(
            tester.getCenter(inThread(find.text(DecisionsPage.p8Note.text!))),
          );
          await settle(tester);

          final copy = tester.getRect(itsCopy);
          final when = tester.getRect(inThread(find.text('at v1 · 14:36')));
          final words = tester.getRect(
            inThread(find.text(DecisionsPage.p8Note.text!)),
          );
          expect(copyShown(tester, itsCopy), 1);
          expect(copy.left, greaterThanOrEqualTo(when.right));
          expect(copy.center.dy, moreOrLessEquals(when.center.dy, epsilon: 1));
          expect(copy.overlaps(words), isFalse);
        },
      );

      testWidgets("when your note's Copy is clicked, "
          'then the clipboard holds your words alone.', (tester) async {
        final mouse = await showThread(tester);
        final copied = clipboardOf(tester);
        final note = entryOf(DecisionsPage.p8Note.text!);

        await mouse.moveTo(
          tester.getCenter(inThread(find.text(DecisionsPage.p8Note.text!))),
        );
        await settle(tester);
        await click(
          tester,
          mouse,
          find.descendant(of: note, matching: find.byType(CopyButton)),
        );
        await settle(tester);

        expect(copied, [DecisionsPage.p8Note.text]);
      });
    },
  );

  testWidgets(
    "Given P8 on the phone's screen of it, your note on A in its thread, "
    'when you tap your note, '
    'then its Copy shows after the line over your words, clear of them.',
    (tester) async {
      final backend = p8With(DecisionsPage.p8Thread.thread);
      await showPhoneDecision(tester, backend, DecisionsPage.p8.id);
      final note = entryOf(DecisionsPage.p8Note.text!);
      final words = find.descendant(
        of: note,
        matching: find.text(DecisionsPage.p8Note.text!),
      );
      final itsCopy = find.descendant(
        of: note,
        matching: find.byType(CopyButton),
      );
      await tester.ensureVisible(words);
      await settle(tester);

      await tester.tap(words);
      await settle(tester);

      final copy = tester.getRect(itsCopy);
      final when = tester.getRect(
        find.descendant(of: note, matching: find.text('at v1 · 14:36')),
      );
      expect(copyShown(tester, itsCopy), 1);
      expect(copy.left, greaterThanOrEqualTo(when.right));
      expect(copy.overlaps(tester.getRect(words)), isFalse);
    },
  );

  testWidgets('Given P8 in the side panel, answered A with no words, '
      'when the pointer rests on the answer, '
      'then no Copy shows, as it has no words to copy.', (tester) async {
    final backend = p8With([
      answered('n1', 41, ['A']),
    ]);
    await showDecision(tester, backend, DecisionsPage.p8.id);
    await tester.ensureVisible(inThread(find.text('answered A')));
    await settle(tester);
    final mouse = await mouseIn(tester);

    await mouse.moveTo(tester.getCenter(inThread(find.text('answered A'))));
    await settle(tester);

    expect(inThread(find.byType(CopyButton)), findsNothing);
  });

  group(
    "Given P8's thread, a reply, your note after it and two replies to that since, which you haven't seen,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = p8With([
          noted('n1', 30, 'Which screen is primary?', version: 1, pin: 'q'),
          replied('n2', 31, 'The left one.'),
          noted('n3', 32, 'And on a laptop?', version: 1, pin: 'q'),
          replied('n4', 40, 'Its own screen.'),
          replied('n5', 41, 'It moves as you dock it.'),
        ], replyUnseen: true),
      );

      testWidgets('when it shows in the side panel, '
          'then a dot leads each of the two, and none the first.', (
        tester,
      ) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        expect(dotted(tester), ['Its own screen.', 'It moves as you dock it.']);
      });

      testWidgets(
        'when it shows in the side panel, then closes and opens again, '
        'then no dot leads any.',
        (tester) async {
          await showDecision(tester, backend, DecisionsPage.p8.id);

          await closeSidePanel(tester);
          openDecision(tester, DecisionsPage.p8.id);
          await tester.pump();
          await settle(tester);

          expect(
            (
              dots: dotted(tester).length,
              replies: entryOf('Its own screen.').evaluate().length,
            ),
            (dots: 0, replies: 1),
          );
        },
      );

      testWidgets(
        'when it shows in the side panel and you note "And with none?" on it, '
        'then no dot leads any, as your words come after them.',
        (tester) async {
          await showDecision(tester, backend, DecisionsPage.p8.id);
          final before = dotted(tester);

          await backend.noteDecision(
            DecisionsPage.p8.id,
            version: 1,
            pin: 'q',
            text: 'And with none?',
          );
          await deliver(tester);
          await settle(tester);

          expect(before, hasLength(2));
          expect(entryOf('And with none?'), findsOneWidget);
          expect(dotted(tester), isEmpty);
        },
      );

      testWidgets(
        'when it shows in the side panel, you note "And with none?" on it and its agent replies to that, '
        'then a dot leads that reply alone.',
        (tester) async {
          await showDecision(tester, backend, DecisionsPage.p8.id);

          await backend.noteDecision(
            DecisionsPage.p8.id,
            version: 1,
            pin: 'q',
            text: 'And with none?',
          );
          await deliver(tester);
          backend.replyToDecision(DecisionsPage.p8.id, 'It waits for one.');
          await deliver(tester);
          await settle(tester);

          expect(dotted(tester), ['It waits for one.']);
        },
      );

      testWidgets('when it shows in the whole window and its thread is opened, '
          'then a dot leads each of the two.', (tester) async {
        await showDecision(
          tester,
          backend,
          DecisionsPage.p8.id,
          expanded: true,
        );

        await tester.tap(inPanel(find.text('Thread · 5')));
        await settle(tester);

        expect(dotted(tester), ['Its own screen.', 'It moves as you dock it.']);
      });

      testWidgets("when it shows on the phone's screen of it, "
          'then a dot leads each of the two, and none the first.', (
        tester,
      ) async {
        await showPhoneDecision(tester, backend, DecisionsPage.p8.id);

        expect(dotted(tester), ['Its own screen.', 'It moves as you dock it.']);
      });
    },
  );

  testWidgets('Given P8 in the side panel, your note on it, with no reply, '
      'when its agent replies while you read it, '
      'then a dot leads the reply.', (tester) async {
    final note = noted(
      'n1',
      30,
      'Which screen is primary?',
      version: 1,
      pin: 'q',
    );
    final backend = p8With([note]);
    await showDecision(tester, backend, DecisionsPage.p8.id);

    backend.replyToDecision(DecisionsPage.p8.id, 'The left one.');
    await deliver(tester);
    await settle(tester);

    expect(dotted(tester), ['The left one.']);
  });
}
