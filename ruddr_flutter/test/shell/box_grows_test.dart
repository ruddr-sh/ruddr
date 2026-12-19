import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows;
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/pages.dart';
import 'composer_images_test.dart' show openSearch;
import 'message_boxes_test.dart'
    show boxOf, chatField, heldIn, lastLineOf, n4Field;
import 'page_margin_test.dart' show twoNotesBackend, webWith;

// The box grows to half its place while you type in it (design page 40,
// the polish page's 4; polish.md, *4*; A176): with the caret, the chat's
// box grows past its 10 lines to half the chat under its header, a page's
// thread box past its 6 to half the margin, and a decision's to half the
// decision, then what you write scrolls inside it; as the caret leaves, it
// goes back to its lines at rest, keeping what you wrote and the line you
// were on in sight.

/// Twenty lines, more than half a desktop drawing's chat holds.
final twentyLines = [
  for (var line = 1; line <= 20; line++) 'Line $line, gjpqy',
].join('\n');

/// How tall [field]'s lines are, as it draws them.
double lineOf(WidgetTester tester, Finder field) =>
    tester.state<EditableTextState>(field).renderEditable.preferredLineHeight;

/// How many lines [field] shows.
double linesShownIn(WidgetTester tester, Finder field) =>
    tester.getSize(field).height / lineOf(tester, field);

/// Where [field] draws its first line, on the screen.
Rect firstLineOf(WidgetTester tester, Finder field) {
  final editable = tester.state<EditableTextState>(field).renderEditable;
  final boxes = editable.getBoxesForSelection(
    const TextSelection(baseOffset: 0, extentOffset: 1),
  );
  return MatrixUtils.transformRect(
    editable.getTransformTo(null),
    boxes.first.toRect(),
  );
}

/// The chat under its header: the box's place.
final chatBody = find.byType(ChatBody);

/// The margin of the page open: the place of its threads' boxes.
final margin = find.bySemanticsLabel("The page's margin");

/// Opens Search on [backend] in a desktop drawing's window.
Future<void> showSearch(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend, frame: FakeFrame());
  await showChat(tester, ChatState.search.id);
}

/// Clicks [finder] with the mouse, which takes the caret out of a box
/// elsewhere, as on the desktop, and lets what it moves end.
Future<void> clickOn(WidgetTester tester, Finder finder) async {
  await tester.tap(finder, kind: PointerDeviceKind.mouse);
  await settle(tester);
}

void main() {
  readsSemantics();

  group('Given Search open in a desktop window 1280 by 800,', () {
    testWidgets('when twenty lines are written in its composer, '
        'then its box grows past its 10 lines.', (tester) async {
      await showSearch(tester, FakeBackend(chats: ChatState.atRest));

      await tester.enterText(chatField, twentyLines);
      await settle(tester);

      expect(linesShownIn(tester, chatField), greaterThan(10));
    });

    testWidgets(
      'when twenty lines are written in its composer, '
      "then its box stands within half the chat's height under its header, short of it by less than a line.",
      (tester) async {
        await showSearch(tester, FakeBackend(chats: ChatState.atRest));

        await tester.enterText(chatField, twentyLines);
        await settle(tester);

        final half = tester.getSize(chatBody).height / 2;
        final line = lineOf(tester, chatField);
        expect(
          tester.getSize(boxOf(chatField)).height,
          inInclusiveRange(half - line, half),
        );
      },
    );

    testWidgets(
      'when twenty lines are written in its composer, '
      'then its first line has scrolled out of sight inside it, its twentieth whole at its foot.',
      (tester) async {
        await showSearch(tester, FakeBackend(chats: ChatState.atRest));

        await tester.enterText(chatField, twentyLines);
        await settle(tester);

        final field = tester.getRect(chatField);
        final last = lastLineOf(tester, chatField);
        expect(
          [
            firstLineOf(tester, chatField).top < field.top,
            last.top >= field.top && last.bottom <= field.bottom,
          ],
          [true, true],
        );
      },
    );
  });

  group(
    'Given Search open in a desktop window 1280 by 800, twenty lines written in its composer,',
    () {
      testWidgets('when its thread is clicked, '
          'then its box shows its 10 lines.', (tester) async {
        await showSearch(tester, FakeBackend(chats: ChatState.atRest));
        await tester.enterText(chatField, twentyLines);
        await settle(tester);

        await clickOn(tester, find.byType(ThreadView));

        expect(
          linesShownIn(tester, chatField),
          moreOrLessEquals(10, epsilon: .01),
        );
      });

      testWidgets('when its thread is clicked, '
          'then its twentieth line shows whole at its foot.', (tester) async {
        await showSearch(tester, FakeBackend(chats: ChatState.atRest));
        await tester.enterText(chatField, twentyLines);
        await settle(tester);

        await clickOn(tester, find.byType(ThreadView));

        final field = tester.getRect(chatField);
        final last = lastLineOf(tester, chatField);
        expect(
          [last.top >= field.top, last.bottom <= field.bottom],
          [true, true],
        );
      });

      testWidgets(
        'when its thread is clicked, '
        'then its box holds the twenty lines still, its caret where it was, after the twentieth.',
        (tester) async {
          await showSearch(tester, FakeBackend(chats: ChatState.atRest));
          await tester.enterText(chatField, twentyLines);
          await settle(tester);

          await clickOn(tester, find.byType(ThreadView));

          expect(
            [
              heldIn(tester, chatField),
              tester.widget<EditableText>(chatField).controller.selection,
            ],
            [twentyLines, TextSelection.collapsed(offset: twentyLines.length)],
          );
        },
      );

      testWidgets(
        'when its thread is clicked, '
        "then its top glides down to its 10 lines, on its way midway and there by motion.md's limit, its foot still.",
        (tester) async {
          await showSearch(tester, FakeBackend(chats: ChatState.atRest));
          await tester.enterText(chatField, twentyLines);
          await settle(tester);
          final from = tester.getRect(boxOf(chatField));

          await tester.tap(
            find.byType(ThreadView),
            kind: PointerDeviceKind.mouse,
          );
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getRect(boxOf(chatField));
          await tester.pump(motionLimit - midMotion);
          final atLimit = tester.getRect(boxOf(chatField));
          await settle(tester);
          final rest = tester.getRect(boxOf(chatField));

          expect(midway.top, inExclusiveRange(from.top, rest.top));
          expect(atLimit.top, rest.top);
          // Midway within a pixel, as the composer stands on a whole one.
          expect(
            [midway.bottom, rest.bottom],
            [moreOrLessEquals(from.bottom, epsilon: 1), from.bottom],
          );
        },
      );

      testWidgets('when its thread is clicked and then its box, '
          'then its box grows past its 10 lines again.', (tester) async {
        await showSearch(tester, FakeBackend(chats: ChatState.atRest));
        await tester.enterText(chatField, twentyLines);
        await settle(tester);

        await clickOn(tester, find.byType(ThreadView));
        await clickOn(tester, chatField);

        expect(linesShownIn(tester, chatField), greaterThan(10));
      });
    },
  );

  group(
    "Given v1 given the window, your notes n4 and n1 open, n4's card whole in the margin with its box,",
    () {
      testWidgets('when twenty lines are written in its box, '
          'then it grows past its 6 lines.', (tester) async {
        await startWithPage(tester, twoNotesBackend(), webWith());
        await openPageExpanded(tester, shows: const PageNoteShows('n4'));

        await tester.enterText(n4Field, twentyLines);
        await letPageSettle(tester);

        expect(linesShownIn(tester, n4Field), greaterThan(6));
      });

      testWidgets(
        'when twenty lines are written in its box, '
        "then it stands within half the margin's height, short of it by less than a line.",
        (tester) async {
          await startWithPage(tester, twoNotesBackend(), webWith());
          await openPageExpanded(tester, shows: const PageNoteShows('n4'));

          await tester.enterText(n4Field, twentyLines);
          await letPageSettle(tester);

          final half = tester.getSize(margin).height / 2;
          final line = lineOf(tester, n4Field);
          expect(
            tester.getSize(boxOf(n4Field)).height,
            inInclusiveRange(half - line, half),
          );
        },
      );

      testWidgets(
        "when twenty lines are written in its box and the margin's head is clicked, "
        'then it shows its 6 lines.',
        (tester) async {
          await startWithPage(tester, twoNotesBackend(), webWith());
          await openPageExpanded(tester, shows: const PageNoteShows('n4'));
          await tester.enterText(n4Field, twentyLines);
          await letPageSettle(tester);

          await tester.tap(
            find.descendant(of: margin, matching: find.text('Threads')),
            kind: PointerDeviceKind.mouse,
          );
          await letPageSettle(tester);

          expect(
            linesShownIn(tester, n4Field),
            moreOrLessEquals(6, epsilon: .01),
          );
        },
      );
    },
  );

  group('Given P8 in the side panel of a desktop window,', () {
    late FakeBackend backend;

    setUp(() => backend = DecisionsPage.backend());

    testWidgets('when twenty lines are written in its box, '
        'then it grows past its 6 lines.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await writeInDecision(tester, twentyLines);
      await settle(tester);

      expect(linesShownIn(tester, decisionWords), greaterThan(6));
    });

    testWidgets(
      'when twenty lines are written in its box, '
      "then it stands within half the decision's height, short of it by less than a line.",
      (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await writeInDecision(tester, twentyLines);
        await settle(tester);

        final half = tester.getSize(find.byType(DecisionPane)).height / 2;
        expect(
          tester.getSize(boxOf(decisionWords)).height,
          inInclusiveRange(half - lineOf(tester, decisionWords), half),
        );
      },
    );
  });

  testWidgets(
    'Given Search open in a desktop window 1280 by 800, its thread longer than its view, '
    'when twenty lines are written in its composer, '
    "then its thread's last message stays whole in view above its box.",
    (tester) async {
      await showSearch(
        tester,
        FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchLongThread},
        ),
      );

      await tester.enterText(chatField, twentyLines);
      await settle(tester);

      final last = tester.getRect(messageOf(ChatState.searchReply));
      expect(
        [
          last.bottom <= tester.getRect(boxOf(chatField)).top,
          last.top >= tester.getRect(chatBody).top,
        ],
        [true, true],
      );
    },
  );

  testWidgets(
    'Given Search open in a desktop window 1280 by 800, twenty lines written in its composer, and a screenshot on the clipboard, '
    'when the screenshot is pasted, '
    "then its box, the screenshot's chip in it, stands within half the chat's height under its header, short of it by less than a line.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await openSearch(
        tester,
        FakeBackend(chats: ChatState.atRest),
        GivenImages(clipboard: searchScreen()),
        at: DateTime(2026, 11, 6, 14, 32),
      );
      await tester.enterText(chatField, twentyLines);
      await settle(tester);

      await pasteWithCtrlV(tester);
      await settle(tester);

      final half = tester.getSize(chatBody).height / 2;
      expect(
        [
          chipOf('pasted-1432.png').evaluate().length,
          tester.getSize(boxOf(chatField)).height,
        ],
        [1, inInclusiveRange(half - lineOf(tester, chatField), half)],
      );
    },
  );

  testWidgets(
    'Given Search open in a desktop window 1280 by 1000, twenty lines written in its composer, '
    "when the system's text grows to 110%, "
    "then its box stands within half the chat's height under its header, short of it by less than a line.",
    (tester) async {
      await showSearch(tester, FakeBackend(chats: ChatState.atRest));
      tester.view.physicalSize = const Size(1280, 1000);
      await tester.enterText(chatField, twentyLines);
      await settle(tester);

      tester.platformDispatcher.textScaleFactorTestValue = 1.1;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await settle(tester);

      final half = tester.getSize(chatBody).height / 2;
      expect(
        tester.getSize(boxOf(chatField)).height,
        inInclusiveRange(half - lineOf(tester, chatField), half),
      );
    },
  );

  testWidgets(
    'Given reduced motion, Search open in a desktop window 1280 by 800, twenty lines written in its composer, '
    'when the window grows to 950 tall, '
    "then in the next frame its box stands within half the chat's new height, short of it by less than a line.",
    (tester) async {
      setReducedMotion(tester);
      await showSearch(tester, FakeBackend(chats: ChatState.atRest));
      await tester.enterText(chatField, twentyLines);
      await settle(tester);

      tester.view.physicalSize = const Size(1280, 950);
      await tester.pump();

      final half = tester.getSize(chatBody).height / 2;
      expect(
        tester.getSize(boxOf(chatField)).height,
        inInclusiveRange(half - lineOf(tester, chatField), half),
      );
    },
  );
}
