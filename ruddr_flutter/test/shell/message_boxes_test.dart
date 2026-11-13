import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/quiet_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';
import '../phone/sideways_test.dart' show setSideways;
import 'page_margin_test.dart' show n1Card, n4Card, twoNotesBackend, webWith;
import 'page_pane_test.dart' show ruleClicked;

// One message box everywhere (A70; the owner, 2026-11-12: "All message
// boxes in this app should use the same component and have the same
// possibilities"): the chat's composer, a reply on a page's card, a new
// note, a decision's field and a question on a block of the state, each
// growing a line at a time as you write, its free edge gliding, the line
// you write whole at its foot, keeping what you wrote, and taking Enter and
// Shift+Enter as the chat's does.

/// The message box around [field].
Finder boxOf(Finder field) =>
    find.ancestor(of: field, matching: find.byType(MessageBox)).first;

/// The chat's composer's field, n4's box's in the page's margin, the open
/// new note's, and the state's question's.
final chatField = find.descendant(
  of: find.byType(Composer),
  matching: find.byType(EditableText),
);
Finder get n4Field =>
    find.descendant(of: n4Card, matching: find.byType(EditableText));
Finder get newNoteField => inPage(find.byType(EditableText));
Finder get askField => inState(find.byType(EditableText));

/// What [field] holds.
String heldIn(WidgetTester tester, Finder field) =>
    tester.widget<EditableText>(field).controller.text;

/// Where the last line [field] holds is drawn, on the screen.
Rect lastLineOf(WidgetTester tester, Finder field) {
  final editable = tester.state<EditableTextState>(field).renderEditable;
  final text = heldIn(tester, field);
  final boxes = editable.getBoxesForSelection(
    TextSelection(
      baseOffset: text.lastIndexOf('\n') + 1,
      extentOffset: text.length,
    ),
  );
  return MatrixUtils.transformRect(
    editable.getTransformTo(null),
    boxes.map((box) => box.toRect()).reduce((a, b) => a.expandToInclude(b)),
  );
}

/// What the field the platform shows [field] as holds after Enter: what it
/// held, and a new line, as the platform adds one to a key the app leaves
/// to it.
void platformAddsNewLine(WidgetTester tester, Finder field) {
  final text = '${heldIn(tester, field)}\n';
  tester.testTextInput.updateEditingValue(
    TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    ),
  );
}

/// Twelve lines, six more than a thread's box shows at the most.
final twelveLines = [
  for (var line = 1; line <= 12; line++) 'Line $line, gjpqy',
];

/// Starts the app on Round 2 in a desktop window, opens its state and
/// unfolds S25, whose question box shows.
Future<void> showS25(WidgetTester tester, FakeBackend backend) async {
  await showRound2(tester, backend);
  await openState(tester);
  await tapAndLetEnd(tester, inState(find.text('S25 · Projects and notes')));
}

void main() {
  testWidgets(
    "Given Search open in a desktop window, 'One line' in its composer, "
    'when a second line is written, '
    "then its box grows up a line, its top on its way midway and there by motion.md's limit, its foot still.",
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );
      await showChat(tester, ChatState.search.id);
      await tester.enterText(chatField, 'One line');
      await settle(tester);
      final from = tester.getRect(boxOf(chatField));

      await tester.enterText(chatField, 'One line\nTwo lines');
      await tester.pump();
      await tester.pump(midMotion);
      final midway = tester.getRect(boxOf(chatField));
      await tester.pump(motionLimit - midMotion);
      final atLimit = tester.getRect(boxOf(chatField));
      await settle(tester);
      final rest = tester.getRect(boxOf(chatField));

      expect(midway.top, inExclusiveRange(rest.top, from.top));
      expect(atLimit.top, rest.top);
      // Midway within a pixel, as the composer stands on a whole one.
      expect(
        [midway.bottom, rest.bottom],
        [moreOrLessEquals(from.bottom, epsilon: 1), from.bottom],
      );
    },
  );

  testWidgets(
    "Given reduced motion and Search open in a desktop window, 'One line' in its composer, "
    'when a second line is written, '
    'then one frame takes its box to its new height, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );
      await showChat(tester, ChatState.search.id);
      await tester.enterText(chatField, 'One line');
      await settle(tester);
      final from = tester.getRect(boxOf(chatField));

      await tester.enterText(chatField, 'One line\nTwo lines');
      await tester.pump();

      expect(tester.getRect(boxOf(chatField)).height, greaterThan(from.height));
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  group(
    "Given v1 given the window, your notes n4 and n1 open, n4's card whole in the margin with its box,",
    () {
      late FakePageWeb web;

      setUp(() => web = webWith());

      Future<void> show(WidgetTester tester) async {
        await startWithPage(tester, twoNotesBackend(), web);
        await openPageExpanded(tester, shows: const PageNoteShows('n4'));
      }

      testWidgets('when it shows, '
          "then n4's box has no clip, as a reply takes no image yet.", (
        tester,
      ) async {
        await show(tester);

        expect(
          find.descendant(of: boxOf(n4Field), matching: findGlyph(Glyphs.clip)),
          findsNothing,
        );
      });

      testWidgets(
        "when 'One line' and then a second line are written in n4's box, "
        "then it grows down a line, its foot on its way midway and there by motion.md's limit, its top still.",
        (tester) async {
          await show(tester);
          await tester.enterText(n4Field, 'One line');
          await letPageSettle(tester);
          final from = tester.getRect(boxOf(n4Field));

          await tester.enterText(n4Field, 'One line\nTwo lines');
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getRect(boxOf(n4Field));
          await tester.pump(motionLimit - midMotion);
          final atLimit = tester.getRect(boxOf(n4Field));
          await letPageSettle(tester);
          final rest = tester.getRect(boxOf(n4Field));

          expect(midway.bottom, inExclusiveRange(from.bottom, rest.bottom));
          expect(atLimit.bottom, rest.bottom);
          expect([midway.top, rest.top], [from.top, from.top]);
        },
      );

      testWidgets(
        "when 'One line' and a second line are written at once in n4's empty box, "
        "then it grows down, its foot on its way midway and there by motion.md's limit.",
        (tester) async {
          await show(tester);
          final from = tester.getRect(boxOf(n4Field));

          await tester.enterText(n4Field, 'One line\nTwo lines');
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getRect(boxOf(n4Field));
          await tester.pump(motionLimit - midMotion);
          final atLimit = tester.getRect(boxOf(n4Field));
          await letPageSettle(tester);
          final rest = tester.getRect(boxOf(n4Field));

          expect(midway.bottom, inExclusiveRange(from.bottom, rest.bottom));
          expect(atLimit.bottom, rest.bottom);
        },
      );

      testWidgets("when twelve lines are written in n4's box, "
          'then the twelfth shows whole at its foot.', (tester) async {
        await show(tester);

        await tester.enterText(n4Field, twelveLines.join('\n'));
        await letPageSettle(tester);

        final field = tester.getRect(n4Field);
        final last = lastLineOf(tester, n4Field);
        expect(last.top, greaterThanOrEqualTo(field.top));
        expect(last.bottom, lessThanOrEqualTo(field.bottom));
        expect(
          field.bottom,
          lessThanOrEqualTo(tester.getRect(boxOf(n4Field)).bottom),
        );
      });

      testWidgets(
        "when 'Half a reply' is written in n4's box, n1's card clicked and then n4's again, "
        "then n4's box holds 'Half a reply' again.",
        (tester) async {
          await show(tester);
          await tester.enterText(n4Field, 'Half a reply');
          await tester.pump();

          await tester.tap(n1Card);
          await letPageSettle(tester);
          await tester.tap(n4Card);
          await letPageSettle(tester);

          expect(heldIn(tester, n4Field), 'Half a reply');
        },
      );
    },
  );

  group(
    "Given the decisions page docked, a new note's card open on its rule with 'Half a note' written,",
    () {
      late FakePageWeb web;

      setUp(() => web = FakePageWeb());

      testWidgets(
        'when it shows, '
        "then the new note's box has no clip, as a note takes no image yet.",
        (tester) async {
          await startWithPage(tester, PagesPage.backend(), web);
          await openPageIn(tester);
          web.shown.tell(ruleClicked());
          await letPageSettle(tester);
          await tester.enterText(newNoteField, 'Half a note');
          await tester.pump();

          expect(
            find.descendant(
              of: boxOf(newNoteField),
              matching: findGlyph(Glyphs.clip),
            ),
            findsNothing,
          );
        },
      );

      testWidgets('when Escape closes it and the rule is clicked again, '
          "then the new note's box holds 'Half a note'.", (tester) async {
        await startWithPage(tester, PagesPage.backend(), web);
        await openPageIn(tester);
        web.shown.tell(ruleClicked());
        await letPageSettle(tester);
        await tester.enterText(newNoteField, 'Half a note');
        await tester.pump();

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);
        web.shown.tell(ruleClicked());
        await letPageSettle(tester);

        expect(heldIn(tester, newNoteField), 'Half a note');
      });
    },
  );

  group('Given P8 in the side panel of a desktop window, nothing written,', () {
    late FakeBackend backend;

    setUp(() => backend = DecisionsPage.backend());

    testWidgets('when it shows, '
        "then its box has no clip, as a decision's note takes no image yet.", (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      expect(
        find.descendant(
          of: boxOf(decisionWords),
          matching: findGlyph(Glyphs.clip),
        ),
        findsNothing,
      );
    });

    testWidgets(
      "when 'One line' and then a second line are written in its box, "
      "then it grows up a line, its top on its way midway and there by motion.md's limit, its foot still.",
      (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await writeInDecision(tester, 'One line');
        await settle(tester);
        final from = tester.getRect(boxOf(decisionWords));

        await tester.enterText(decisionWords, 'One line\nTwo lines');
        await tester.pump();
        await tester.pump(midMotion);
        final midway = tester.getRect(boxOf(decisionWords));
        await tester.pump(motionLimit - midMotion);
        final atLimit = tester.getRect(boxOf(decisionWords));
        await settle(tester);
        final rest = tester.getRect(boxOf(decisionWords));

        expect(midway.top, inExclusiveRange(rest.top, from.top));
        expect(atLimit.top, rest.top);
        expect([midway.bottom, rest.bottom], [from.bottom, from.bottom]);
      },
    );

    testWidgets(
      "when 'One line' and then a second line are written in its box, "
      'then the second line stands where the first stood, midway and at rest.',
      (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await writeInDecision(tester, 'One line');
        await settle(tester);
        final first = lastLineOf(tester, decisionWords);

        await tester.enterText(decisionWords, 'One line\nTwo lines');
        await tester.pump();
        await tester.pump(midMotion);
        final midway = lastLineOf(tester, decisionWords);
        await settle(tester);
        final rest = lastLineOf(tester, decisionWords);

        expect([midway.bottom, rest.bottom], [first.bottom, first.bottom]);
      },
    );

    testWidgets('when twelve lines are written in its box, '
        'then the twelfth shows whole at its foot.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await writeInDecision(tester, twelveLines.join('\n'));
      await settle(tester);

      final field = tester.getRect(decisionWords);
      final last = lastLineOf(tester, decisionWords);
      expect(last.top, greaterThanOrEqualTo(field.top));
      expect(last.bottom, lessThanOrEqualTo(field.bottom));
      expect(
        field.bottom,
        lessThanOrEqualTo(tester.getRect(boxOf(decisionWords)).bottom),
      );
    });
  });

  testWidgets(
    "Given P8 in the side panel on a phone turned sideways, 'Which screen' written in its box, "
    'when Enter is pressed and the platform adds its new line, '
    'then the box keeps the new line, giving nothing.',
    (tester) async {
      setSideways(tester);
      final backend = DecisionsPage.backend();
      await pumpApp(tester, backend: backend);
      await readDecisions(tester);
      openDecision(tester, DecisionsPage.p8.id);
      await tester.pump();
      await settle(tester);
      await writeInDecision(tester, 'Which screen');

      final handled = await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      platformAddsNewLine(tester, decisionWords);
      await deliver(tester);

      expect(handled, isFalse);
      expect(heldIn(tester, decisionWords), 'Which screen\n');
      expect(backend.decided, isEmpty);
    },
  );

  group("Given Round 2's state open in a desktop window, S25 unfolded,", () {
    late FakeBackend backend;

    setUp(() => backend = QuietPage.backend(chats: QuietPage.chatsAtRest));

    testWidgets('when it shows, '
        'then its box has no clip, as a question takes no image yet.', (
      tester,
    ) async {
      await showS25(tester, backend);

      expect(
        find.descendant(of: boxOf(askField), matching: findGlyph(Glyphs.clip)),
        findsNothing,
      );
    });

    testWidgets(
      "when 'Why not first?' is written in its box and Enter pressed, "
      'then the server takes your question on S25.',
      (tester) async {
        await showS25(tester, backend);

        await tester.enterText(askField, 'Why not first?');
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await deliver(tester);

        final (chat, block, entry) = backend.questions.single;
        expect(
          (chat, block, entry.text),
          (QuietPage.round2.id, 's25', 'Why not first?'),
        );
      },
    );

    testWidgets(
      "when Shift+Enter is pressed after 'Why not first?' and the platform adds its new line, "
      'then the box keeps the new line, sending nothing.',
      (tester) async {
        await showS25(tester, backend);
        await tester.enterText(askField, 'Why not first?');

        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        platformAddsNewLine(tester, askField);
        await deliver(tester);

        expect(heldIn(tester, askField), 'Why not first?\n');
        expect(backend.questions, isEmpty);
      },
    );

    testWidgets(
      "when 'One line' and then a second line are written in its box, "
      "then it grows down a line, its foot on its way midway and there by motion.md's limit, its top still.",
      (tester) async {
        await showS25(tester, backend);
        await tester.enterText(askField, 'One line');
        await letMotionEnd(tester);
        final from = tester.getRect(boxOf(askField));

        await tester.enterText(askField, 'One line\nTwo lines');
        await tester.pump();
        await tester.pump(midMotion);
        final midway = tester.getRect(boxOf(askField));
        await tester.pump(motionLimit - midMotion);
        final atLimit = tester.getRect(boxOf(askField));
        await letMotionEnd(tester);
        final rest = tester.getRect(boxOf(askField));

        expect(midway.bottom, inExclusiveRange(from.bottom, rest.bottom));
        expect(atLimit.bottom, rest.bottom);
        expect([midway.top, rest.top], [from.top, from.top]);
      },
    );

    testWidgets(
      "when 'One line' and a second line are written at once in its empty box, "
      "then it grows down, its foot on its way midway and there by motion.md's limit.",
      (tester) async {
        await showS25(tester, backend);
        final from = tester.getRect(boxOf(askField));

        await tester.enterText(askField, 'One line\nTwo lines');
        await tester.pump();
        await tester.pump(midMotion);
        final midway = tester.getRect(boxOf(askField));
        await tester.pump(motionLimit - midMotion);
        final atLimit = tester.getRect(boxOf(askField));
        await letMotionEnd(tester);
        final rest = tester.getRect(boxOf(askField));

        expect(midway.bottom, inExclusiveRange(from.bottom, rest.bottom));
        expect(atLimit.bottom, rest.bottom);
      },
    );

    testWidgets(
      "when 'Why not' is written in its box, the state closed and opened again and S25 unfolded, "
      "then its box holds 'Why not'.",
      (tester) async {
        await showS25(tester, backend);
        await tester.enterText(askField, 'Why not');
        await tester.pump();

        await openState(tester);
        await openState(tester);
        await tapAndLetEnd(
          tester,
          inState(find.text('S25 · Projects and notes')),
        );

        expect(heldIn(tester, askField), 'Why not');
      },
    );
  });
}
