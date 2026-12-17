import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/quiet_fixtures.dart';
import '../support/state_strip.dart' show inState;
import 'message_boxes_test.dart' show askField, showS25;

// A decision's own box takes images, as every box does (S192; AGENTS.md,
// Code: what one place can do, the same piece in another can do too): what
// you paste in it goes with your note or your answer, the server keeps it
// with the decision's chat's, which types its path into its agent after the
// line (S84), and the decision's thread draws it under your words, as your
// bubble does. A block's question box takes them too, its thread drawing
// them under your question.

/// A screenshot of Search's empty state, on the clipboard.
final screen = searchScreen();

/// The name a paste gives the clipboard's image at the decisions page's
/// time, 14:31.
const pastedOnP8 = 'pasted-1431.png';

/// The name a paste gives the clipboard's image at Round 2's time, 17:04.
const pastedOnS25 = 'pasted-1704.png';

/// Your [words], written in the decision's field, with the clipboard's
/// image pasted after them by Ctrl+V.
Future<void> writeWithPasted(WidgetTester tester, String words) async {
  await writeInDecision(tester, words);
  await pasteWithCtrlV(tester);
}

void main() {
  group(
    'Given P8 in the side panel of a desktop window, a screenshot on the clipboard,',
    () {
      late FakeBackend backend;

      setUp(() => backend = DecisionsPage.backend());

      testWidgets(
        'when Which screen is primary? is written, the screenshot pasted after it and Enter pressed, '
        'then the server keeps your note on the question with the screenshot, by its name, its marker a token where it stood, the space after it kept.',
        (tester) async {
          await showDecision(
            tester,
            backend,
            DecisionsPage.p8.id,
            frame: FakeFrame(),
            overrides: [GivenImages(clipboard: screen).override],
          );

          await writeWithPasted(tester, 'Which screen is primary?');
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await deliver(tester);

          final (decision, note) = backend.decided.single;
          expect(
            (decision, note.kind, note.pin, note.text),
            (
              DecisionsPage.p8.id,
              DecisionEntryKind.note,
              'q',
              'Which screen is primary? [image 1] ',
            ),
          );
          expect(backend.sentImages, [
            (
              DecisionsPage.designPages.id,
              YourImage(name: pastedOnP8, bytes: screen),
            ),
          ]);
        },
      );

      testWidgets(
        'when Which screen is primary? is written, the screenshot pasted after it and Enter pressed, '
        "then P8's thread shows the screenshot under your words.",
        (tester) async {
          await showDecision(
            tester,
            backend,
            DecisionsPage.p8.id,
            frame: FakeFrame(),
            overrides: [GivenImages(clipboard: screen).override],
          );

          await writeWithPasted(tester, 'Which screen is primary?');
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await deliver(tester);
          await settle(tester);

          expect(inThread(imageOf(screen)), findsOneWidget);
        },
      );

      testWidgets(
        'when A is clicked, Expand is enough. written, the screenshot pasted after it and Answer A clicked, '
        'then the server keeps your answer of A with your words and the screenshot, by its name, the space after its token kept.',
        (tester) async {
          await showDecision(
            tester,
            backend,
            DecisionsPage.p8.id,
            frame: FakeFrame(),
            overrides: [GivenImages(clipboard: screen).override],
          );

          await tester.tap(inPanel(find.text('Docked, with Pop out')));
          await settle(tester);
          await writeWithPasted(tester, 'Expand is enough.');
          await clickFoot(tester, 'Answer A');

          final (_, answer) = backend.decided.single;
          expect(
            (answer.kind, answer.options.single, answer.text),
            (DecisionEntryKind.answer, 'A', 'Expand is enough. [image 1] '),
          );
          expect(backend.sentImages, [
            (
              DecisionsPage.designPages.id,
              YourImage(name: pastedOnP8, bytes: screen),
            ),
          ]);
        },
      );

      testWidgets(
        'when A is clicked, Expand is enough. written, the screenshot pasted after it, Answer A clicked and P8 opened again, '
        "then P8's thread shows the screenshot under your answer's words.",
        (tester) async {
          await showDecision(
            tester,
            backend,
            DecisionsPage.p8.id,
            frame: FakeFrame(),
            overrides: [GivenImages(clipboard: screen).override],
          );

          await tester.tap(inPanel(find.text('Docked, with Pop out')));
          await settle(tester);
          await writeWithPasted(tester, 'Expand is enough.');
          await clickFoot(tester, 'Answer A');
          // Your answer passes the panel on to the next decision on you.
          openDecision(tester, DecisionsPage.p8.id);
          await settle(tester);

          expect(inThread(imageOf(screen)), findsOneWidget);
        },
      );

      testWidgets('when Which screen is primary? is written and Enter pressed, '
          'then the server keeps your note with no image, as before images.', (
        tester,
      ) async {
        await showDecision(
          tester,
          backend,
          DecisionsPage.p8.id,
          frame: FakeFrame(),
          overrides: [GivenImages(clipboard: screen).override],
        );

        await writeInDecision(tester, 'Which screen is primary?');
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await deliver(tester);

        final (_, note) = backend.decided.single;
        expect(
          (note.text, note.images.length, backend.sentImages.length),
          ('Which screen is primary?', 0, 0),
        );
      });

      testWidgets(
        'when the server refuses what P8 is given, Which screen is primary? is written, the screenshot pasted after it and Enter pressed, '
        "then the field holds your words again, the screenshot's marker after them and its chip over them.",
        (tester) async {
          backend.refusals[DecisionsPage.p8.id] = 'P8 is settled';
          await showDecision(
            tester,
            backend,
            DecisionsPage.p8.id,
            frame: FakeFrame(),
            overrides: [GivenImages(clipboard: screen).override],
          );

          await writeWithPasted(tester, 'Which screen is primary?');
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await deliver(tester);

          expect(
            (
              words: drawnInField(tester, decisionWords),
              chip: inFoot(imageOf(screen)).evaluate().length,
            ),
            (words: 'Which screen is primary? <1> ', chip: 1),
          );
        },
      );
    },
  );

  group(
    "Given Round 2 working alone, its state open in a desktop window, S25 unfolded, a screenshot on the clipboard,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = QuietPage.backend(
          chats: QuietPage.alone(QuietPage.chatsAtRest),
        ),
      );

      testWidgets(
        'when Why not first? is written in its box, the screenshot pasted after it and Enter pressed, '
        'then the server takes your question on S25 with the screenshot, by its name, its marker a token where it stood, the space after it kept.',
        (tester) async {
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

          final (chat, block, entry) = backend.questions.single;
          expect(
            (chat, block, entry.text),
            (QuietPage.round2.id, 's25', 'Why not first? [image 1] '),
          );
          expect(backend.sentImages, [
            (QuietPage.round2.id, YourImage(name: pastedOnS25, bytes: screen)),
          ]);
        },
      );

      testWidgets(
        'when Why not first? is written in its box, the screenshot pasted after it and Enter pressed, '
        "then S25's thread shows the screenshot under your question.",
        (tester) async {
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

          expect(inState(imageOf(screen)), findsOneWidget);
        },
      );
    },
  );
}
