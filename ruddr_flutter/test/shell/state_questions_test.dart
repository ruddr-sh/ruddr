import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadNote;
import 'package:ruddr_flutter/src/widgets/pending_dim.dart';

import '../support/app.dart' show deliver;
import '../support/decision_panel.dart' show wordsIn;
import '../support/images.dart';
import '../support/motion.dart';
import '../support/quiet_fixtures.dart';
import '../support/semantics.dart';
import '../support/state_strip.dart';
import 'answer_lost_test.dart' show askAboutIt, askedIn;
import 'copy_test.dart' show aMouse, click, copyOf, copyShown;
import 'decision_images_test.dart' show screen;
import 'message_boxes_test.dart' show askField, showS25;
import 'page_notes_test.dart' show drawnAt;
import 'team_lines_test.dart' show clipboardOf;

// A question on a state's block is a message like any other (A502;
// quiet.md, *Questions on a block*): it stands under the block as you send
// it, dimmed until the server has it, then whole where it stood, once; one
// the server refuses goes, its words back in the box with why. It reads as
// your note does anywhere, and its answer as an agent's, with its name, its
// time and its Copy, on both devices. An answer shows as it comes, with the
// item open.

/// Round 2 working alone, S25 of its state asked Why does S25 wait for S24?
/// and answered at 16:43.
FakeBackend round2Alone() =>
    QuietPage.backend(chats: QuietPage.alone(QuietPage.chatsAtRest));

/// Your question [words] in the state, as its thread draws it.
Finder question(String words) => inState(
  find.descendant(
    of: find.byType(ThreadNote),
    matching: find.text(words, findRichText: true),
  ),
);

/// The answer S25 has, by the words it opens with.
Finder get itsAnswer => inState(
  find.textContaining('Its migration rebuilds chat', findRichText: true),
);

/// What the state's open item's thread draws, message after message.
List<String> threadWords(WidgetTester tester) =>
    wordsIn(tester, inState(find.byType(ThreadNote)));

/// The server telling Round 2's agent's answer [words] to the question [to]
/// on S25, written at [hour]:[minute], unless it's not [told], as while the
/// connection is dropped.
void answers(
  FakeBackend backend,
  String words, {
  required String to,
  required int hour,
  required int minute,
  bool told = true,
}) {
  final state = backend.stateOf(QuietPage.round2.id);
  final write = told ? backend.tellState : backend.writeState;
  write(
    QuietPage.round2.id,
    state.copyWith(
      blocks: [
        for (final block in state.blocks)
          block.id == 's25'
              ? block.copyWith(
                  thread: [
                    ...block.thread,
                    StateEntry(
                      id: 'q${block.thread.length + 1}',
                      kind: StateEntryKind.answer,
                      question: to,
                      text: words,
                      at: QuietPage.at(hour, minute),
                    ),
                  ],
                )
              : block,
      ],
    ),
  );
}

/// Opens Round 2's state on the phone and unfolds S25.
Future<void> showS25OnPhone(WidgetTester tester, FakeBackend backend) async {
  await showRound2OnPhone(tester, backend);
  await openState(tester);
  await tapAndLetEnd(tester, inState(find.text('S25 · Projects and notes')));
}

/// Taps Send in the open item's box on the phone, after writing [words].
Future<void> askOnPhone(WidgetTester tester, String words) async {
  await tester.enterText(askField, words);
  await tester.pump();
  await tester.tap(inState(find.bySemanticsLabel('Send')));
  await deliver(tester);
}

void main() {
  readsSemantics();

  group(
    'Given Round 2 working alone, its state open on S25, whose question was answered, and the server slow to take the next,',
    () {
      late FakeBackend backend;
      late Completer<void> takes;

      setUp(() {
        takes = Completer.sync();
        backend = round2Alone()..questionsAfter = takes.future;
      });

      testWidgets('when you ask Why not first?, '
          'then it stands under the answer, dimmed.', (tester) async {
        await showS25(tester, backend);

        await askAboutIt(tester, 'Why not first?');
        await letMotionEnd(tester);

        expect(drawnAt(tester, question('Why not first?')), PendingDim.dim);
        expect(
          tester.getTopLeft(question('Why not first?')).dy,
          greaterThan(tester.getBottomLeft(itsAnswer).dy),
        );
      });

      testWidgets('when you ask Why not first? and the server takes it, '
          'then it is drawn once, whole, where it stood.', (tester) async {
        await showS25(tester, backend);
        await askAboutIt(tester, 'Why not first?');
        await letMotionEnd(tester);
        final stood = tester.getRect(question('Why not first?'));

        takes.complete();
        await deliver(tester);
        await settle(tester);

        expect(drawnAt(tester, question('Why not first?')), 1);
        expect(
          tester.getRect(question('Why not first?')),
          rectMoreOrLessEquals(stood),
        );
      });

      testWidgets('when you ask Why not first? and then And A25?, '
          'then both stand dimmed, in that order.', (tester) async {
        await showS25(tester, backend);

        await askAboutIt(tester, 'Why not first?');
        await askAboutIt(tester, 'And A25?');
        await letMotionEnd(tester);

        expect(
          (
            first: drawnAt(tester, question('Why not first?')),
            second: drawnAt(tester, question('And A25?')),
          ),
          (first: PendingDim.dim, second: PendingDim.dim),
        );
        expect(
          tester.getTopLeft(question('And A25?')).dy,
          greaterThan(tester.getBottomLeft(question('Why not first?')).dy),
        );
      });

      testWidgets('when you ask Why not first?, fold S25 and unfold it, '
          'then your question stands in it, dimmed.', (tester) async {
        await showS25(tester, backend);
        await askAboutIt(tester, 'Why not first?');
        await letMotionEnd(tester);

        await tapAndLetEnd(
          tester,
          inState(find.text('S25 · Projects and notes')),
        );
        await tapAndLetEnd(
          tester,
          inState(find.text('S25 · Projects and notes')),
        );

        expect(drawnAt(tester, question('Why not first?')), PendingDim.dim);
      });

      testWidgets('when you ask Why not first? with a screenshot, '
          'then the screenshot stands with your words, on its way.', (
        tester,
      ) async {
        await showS25(
          tester,
          backend,
          overrides: [GivenImages(clipboard: screen).override],
        );

        await tester.enterText(askField, 'Why not first?');
        await tester.pump();
        await pasteWithCtrlV(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await deliver(tester);
        await settle(tester);

        final note = inState(
          find.ancestor(
            of: find.textContaining('Why not first?', findRichText: true),
            matching: find.byType(ThreadNote),
          ),
        );
        final screenshot = find.descendant(of: note, matching: imageOf(screen));
        expect(drawnAt(tester, screenshot), PendingDim.dim);
      });
    },
  );

  testWidgets(
    'Given Round 2 working alone, its state open on S25, whose question was answered, and the server refusing questions as its agent is gone, '
    'when you ask Why not first?, '
    'then it leaves the thread, its words back in the box.',
    (tester) async {
      final backend = round2Alone()
        ..questionRefusals[QuietPage.round2.id] = 'the agent is gone';
      await showS25(tester, backend);

      await askAboutIt(tester, 'Why not first?');
      await letMotionEnd(tester);

      expect(question('Why not first?'), findsNothing);
      expect(askedIn(tester), 'Why not first?');
    },
  );

  testWidgets(
    'Given Round 2 working alone, its state open on A25, which no question was asked on, and the server slow to take one, '
    'when you ask Why wait?, '
    'then midway it is opening in under its lines.',
    (tester) async {
      final backend = round2Alone()..questionsAfter = Completer<void>().future;
      await showRound2(tester, backend);
      await openState(tester);
      await tapAndLetEnd(tester, inState(find.text('A25 · Projects view')));

      await askAboutIt(tester, 'Why wait?');
      await tester.pump(midMotion);

      expect(openedOf(tester, question('Why wait?')), inExclusiveRange(0, 1));
    },
  );

  testWidgets(
    'Given Round 2 working alone, its state open on S25, and a server from before a question carried the id it was sent with, '
    'when you ask Why not first? and it takes it, '
    'then your question is drawn once, whole.',
    (tester) async {
      final backend = round2Alone()..sendIdsBack = false;
      await showS25(tester, backend);

      await askAboutIt(tester, 'Why not first?');
      await letMotionEnd(tester);

      expect(drawnAt(tester, question('Why not first?')), 1);
    },
  );

  group('Given Round 2 working alone, its state open on S25,', () {
    late FakeBackend backend;

    setUp(() => backend = round2Alone());

    testWidgets(
      'when you ask Why not first? and Round 2 answers at 17:05, S25 staying open, '
      'then the answer shows under your question, with its name and its time.',
      (tester) async {
        await showS25(tester, backend);
        await askAboutIt(tester, 'Why not first?');

        answers(
          backend,
          'S24 was further along.',
          to: 'q3',
          hour: 17,
          minute: 5,
        );
        await deliver(tester);
        await letMotionEnd(tester);

        expect(threadWords(tester).skip(3), [
          'Why not first?',
          'Round 2 · 17:05',
          'S24 was further along.',
        ]);
      },
    );

    testWidgets(
      'when Round 2 answers once more while the connection is dropped, and it comes back, '
      'then the new answer shows.',
      (tester) async {
        await showS25(tester, backend);

        answers(
          backend,
          'S24 lands tonight.',
          to: 'q1',
          hour: 17,
          minute: 5,
          told: false,
        );
        await backend.dropModels();
        await deliver(tester);
        await letMotionEnd(tester);

        expect(threadWords(tester).last, contains('S24 lands tonight.'));
      },
    );

    testWidgets('when the mouse rests on your question, '
        'then its Copy shows, and a click on it copies your words.', (
      tester,
    ) async {
      await showS25(tester, backend);
      final copied = clipboardOf(tester);
      final mouse = await aMouse(tester);

      await mouse.moveTo(
        tester.getCenter(question('Why does S25 wait for S24?')),
      );
      await settle(tester);
      final shown = copyShown(tester, copyOf('Why does S25 wait for S24?'));
      await click(tester, mouse, copyOf('Why does S25 wait for S24?'));
      await settle(tester);

      expect(
        (shown: shown, copied: copied.join()),
        (shown: 1, copied: 'Why does S25 wait for S24?'),
      );
    });

    testWidgets('when the mouse rests on its answer and clicks its Copy, '
        "then the answer's words are copied.", (tester) async {
      await showS25(tester, backend);
      final copied = clipboardOf(tester);
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(itsAnswer));
      await settle(tester);
      await click(tester, mouse, copyOf('Its migration rebuilds chat'));
      await settle(tester);

      expect(copied, [
        "Its migration rebuilds chat with S24's new columns, so it has to "
            'land second.',
      ]);
    });
  });

  group(
    "Given Round 2's state with S25's question and its answer of 16:43,",
    () {
      late FakeBackend backend;

      setUp(() => backend = round2Alone());

      /// Your question, then who answered it, when, and the answer.
      const asked = [
        'Why does S25 wait for S24?',
        'Round 2 · 16:43',
        "Its migration rebuilds chat with S24's new columns, so it has to land "
            'second.',
      ];

      testWidgets('when you open S25 on the desktop, '
          'then its thread reads them.', (tester) async {
        await showS25(tester, backend);

        expect(threadWords(tester), asked);
      });

      testWidgets('when you open S25 on the phone, '
          'then its thread reads the same words.', (tester) async {
        await showS25OnPhone(tester, backend);

        expect(threadWords(tester), asked);
      });

      testWidgets(
        'when you ask Why not first? on the phone, the server slow to take it, '
        'then it stands under the answer, dimmed.',
        (tester) async {
          backend.questionsAfter = Completer<void>().future;
          await showS25OnPhone(tester, backend);

          await askOnPhone(tester, 'Why not first?');
          await letMotionEnd(tester);

          expect(drawnAt(tester, question('Why not first?')), PendingDim.dim);
          expect(
            tester.getTopLeft(question('Why not first?')).dy,
            greaterThan(tester.getBottomLeft(itsAnswer).dy),
          );
        },
      );
    },
  );
}
