import 'dart:ui' show Size;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show YourMessage;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NoteCard;
import 'package:ruddr_flutter/src/shell/rail.dart' show Rail;
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show ReviewLineRow, ReviewPhoneLine, ReviewThreadInline;
import 'package:ruddr_flutter/src/shell/review_list.dart' show ReviewFileRow;
import 'package:ruddr_flutter/src/shell/thread_view.dart' show BubbleView;

import '../support/app.dart' show showChat;
import '../support/big_review.dart';
import '../support/builds.dart';
import '../support/go_to.dart';
import '../support/keys.dart' show pressKey;
import '../support/long_lists.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_note_in_sight_test.dart' show noteOnLine, reviewOfLines;

// A601: a review opens on what's in sight, however many files it has and
// however long its code: the frame that first shows it builds those rows and
// lines, and no other; those it keeps ready past them come in the frames
// after (long_lists_test.dart, glide_list_large_test.dart).

/// A file's row in the review's list, built out of sight too.
Finder get fileRows =>
    inReviewList(find.byType(ReviewFileRow, skipOffstage: false));

/// A line of the review's code, built out of sight too.
Finder get codeLines =>
    inReviewCode(find.byType(ReviewLineRow, skipOffstage: false));

/// A line of the review's code on the phone, built out of sight too.
Finder get phoneLines =>
    inPhoneCode(find.byType(ReviewPhoneLine, skipOffstage: false));

/// Opens the review from its chat, in the side panel, given the window when
/// [expanded], with no frame drawn yet.
void openIt(WidgetTester tester, {required bool expanded}) {
  final panel =
      ProviderScope.containerOf(tester.element(find.byType(RuddrApp))).read(
        sidePanelProvider.notifier,
      )..openPage(ReviewPage.id, shows: const PageList());
  if (expanded) panel.expand();
}

/// Draws frames until [rows] stand, and leaves the first that has them.
Future<void> drawUntil(WidgetTester tester, Finder rows) async {
  for (var frame = 0; frame < 60 && rows.evaluate().isEmpty; frame++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  readsSemantics();

  testWidgets(
    "Given a review of 5,052 files on the desktop, its chat open, "
    'when it opens given the window, '
    "then the frame that first shows its list builds each file's row in sight once, and no other (A601).",
    (tester) async {
      await startWithReview(tester, BigReview.backend());

      openIt(tester, expanded: true);
      final rows = await buildsOf<ReviewFileRow>(
        () => drawUntil(tester, fileRows),
      );

      final (:built, :outOfSight) = builtInSight(
        tester,
        scroll: reviewList,
        rows: fileRows,
      );
      expect(
        (some: built > 0, outOfSight: outOfSight, onceEach: rows == built),
        (some: true, outOfSight: 0, onceEach: true),
      );
    },
  );

  testWidgets(
    'Given a review of 5,052 files on the phone, its chat open, '
    'when it opens, '
    "then the frame that first shows its list builds each file's row in sight once, and no other (A601).",
    (tester) async {
      await startPhoneWithPage(tester, BigReview.backend(), FakePageWeb());
      await showChat(tester, ReviewPage.chat.id);

      openIt(tester, expanded: false);
      final rows = await buildsOf<ReviewFileRow>(
        () => drawUntil(tester, fileRows),
      );

      final (:built, :outOfSight) = builtInSight(
        tester,
        scroll: reviewList,
        rows: fileRows,
      );
      expect(
        (some: built > 0, outOfSight: outOfSight, onceEach: rows == built),
        (some: true, outOfSight: 0, onceEach: true),
      );
    },
  );

  testWidgets(
    'Given a review of 5,052 files on the desktop, its chat open beside the rail with two messages in it, '
    'when it opens docked and comes to rest, '
    "then neither the rail nor the chat's messages are built again (A601).",
    (tester) async {
      await startWithReview(
        tester,
        BigReview.backend(
          lines: [
            for (final (at, text) in [
              'Open the review, please.',
              'And say which files changed most.',
            ].indexed)
              YourMessage(
                id: 'ask-$at',
                at: DateTime(2026, 11, 6, 14, at),
                text: text,
              ),
          ],
        ),
      );
      final messages = find.byType(BubbleView).evaluate().length;

      openIt(tester, expanded: false);
      var rail = 0;
      final chat = await buildsUnder<BubbleView>(
        () async => rail = await buildsUnder<Rail>(() => letPageSettle(tester)),
      );

      expect(
        (messages: messages, open: theReview.evaluate().length),
        (messages: 2, open: 1),
      );
      expect((rail: rail, chat: chat), (rail: 0, chat: 0));
    },
  );

  testWidgets(
    "Given a review of 5,052 files given the window, its list at its top, "
    'when Ctrl K is pressed, picker_test typed and Enter pressed, '
    "then the code shows the picker's test, whose row the list hasn't built (A601).",
    (tester) async {
      await startWithReview(tester, BigReview.backend());
      await openReviewExpanded(tester);

      await pressCtrlK(tester);
      await typeInGoTo(tester, 'picker_test');
      await pressKey(tester, LogicalKeyboardKey.enter);
      await letPageSettle(tester);

      expect(
        (
          shown: {
            for (final line in tester.widgetList<ReviewLineRow>(codeLines))
              line.row.file.path,
          }.join(', '),
          rows: treeRowAt(ReviewPage.pickerTest).evaluate().length,
        ),
        (shown: ReviewPage.pickerTest, rows: 0),
      );
    },
  );

  group(
    'Given the review of helpers.dart, two hundred lines long, your notes on its first six lines,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = reviewOfLines(
          200,
          notes: [
            for (var line = 1; line <= 6; line++)
              noteOnLine(line, id: 'n$line'),
          ],
        ),
      );

      testWidgets(
        'when it opens docked beside its chat, '
        'then the frame that first shows its code builds each line in sight once, and no other (A601).',
        (tester) async {
          await startWithReview(tester, backend, size: const Size(2560, 1392));

          openIt(tester, expanded: false);
          final lines = await buildsOf<ReviewLineRow>(
            () => drawUntil(tester, codeLines),
          );

          final (:built, :outOfSight) = builtInSight(
            tester,
            scroll: reviewCode,
            rows: codeLines,
          );
          expect(
            (some: built > 0, outOfSight: outOfSight, onceEach: lines == built),
            (some: true, outOfSight: 0, onceEach: true),
          );
        },
      );

      testWidgets(
        'when its file opens on the phone from the list, '
        'then the frame that first shows its code builds each line in sight once, and no other (A601).',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await tester.tap(inReviewList(find.text('helpers.dart')).first);
          final lines = await buildsOf<ReviewPhoneLine>(
            () => drawUntil(tester, phoneLines),
          );

          final (:built, :outOfSight) = builtInSight(
            tester,
            scroll: phoneCode,
            rows: phoneLines,
          );
          expect(
            (
              some: built > 0,
              outOfSight: outOfSight,
              onceEach: lines == built,
              toFoot:
                  tester.getRect(phoneLines.last).bottom >=
                  tester.getRect(phoneCode).bottom,
            ),
            (some: true, outOfSight: 0, onceEach: true, toFoot: true),
          );
        },
      );

      testWidgets(
        "when a tap on the phone's first line opens its thread in the sheet, "
        "then the thread's card is built once, as it first shows (A601).",
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'helpers.dart');

          await tester.tap(phoneText('line1'));
          final cards = await buildsOf<NoteCard>(() => letPageSettle(tester));

          expect(
            (
              cards: cards,
              open: inReviewSheet(find.byType(NoteCard)).evaluate().length,
            ),
            (cards: 1, open: 1),
          );
        },
      );

      testWidgets(
        'when it opens given the window, '
        'then the frame that first shows its code builds each line in sight once, and no other (A601).',
        (tester) async {
          await startWithReview(tester, backend, size: const Size(2560, 1392));

          openIt(tester, expanded: true);
          final lines = await buildsOf<ReviewLineRow>(
            () => drawUntil(tester, codeLines),
          );

          final (:built, :outOfSight) = builtInSight(
            tester,
            scroll: reviewCode,
            rows: codeLines,
          );
          expect(
            (some: built > 0, outOfSight: outOfSight, onceEach: lines == built),
            (some: true, outOfSight: 0, onceEach: true),
          );
        },
      );

      testWidgets(
        'when it opens given the window, '
        'then the frame that first shows its code shows the six threads and its lines on to its foot (A601).',
        (tester) async {
          await startWithReview(tester, backend, size: const Size(2560, 1392));

          openIt(tester, expanded: true);
          await drawUntil(tester, codeLines);

          final foot = tester.getRect(reviewCode).bottom;
          expect(
            (
              threads: inReviewCode(find.byType(NoteCard)).evaluate().length,
              toFoot: tester.getRect(codeLines.last).bottom >= foot,
            ),
            (threads: 6, toFoot: true),
          );
        },
      );

      testWidgets('when it opens given the window and comes to rest, '
          'then each thread is built once, as it first shows (A601).', (
        tester,
      ) async {
        await startWithReview(tester, backend, size: const Size(2560, 1392));

        openIt(tester, expanded: true);
        final threads = await buildsOf<ReviewThreadInline>(
          () => letPageSettle(tester),
        );

        expect(threads, 6);
      });
    },
  );
}
