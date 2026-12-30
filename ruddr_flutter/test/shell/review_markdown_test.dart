import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/code_wrap.dart';
import 'package:ruddr_flutter/src/shell/page_edit.dart' show PageMode;
import 'package:ruddr_flutter/src/shell/page_reads.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart' show CodeBlock;
import 'package:ruddr_flutter/src/shell/review_pane.dart' show ReviewPane;
import 'package:ruddr_flutter/src/shell/side_widths.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show IconButtonGhost;

import '../support/app.dart' show FakeFrame;
import '../support/buttons.dart' show paletteOf;
import '../support/calls.dart' show containerOf;
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/descendant.dart';
import '../support/focus.dart' show chatRowOf;
import '../support/large_text.dart' show heedingOnly, unreadable;
import '../support/markdown_review.dart';
import '../support/motion.dart' show midMotion, settle;
import '../support/pages.dart';
import '../support/phone.dart' show largestText, setTextScale;
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/review_marks.dart' show wholesAsked;
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'code_wrap_test.dart' show pressAltZ;
import 'review_under_pointer_test.dart' show noteOn;

// A Markdown file in a review reads as its page (A705; review.md, *A Markdown
// file reads as its page*; design page 143): Read and Markdown in its head, its
// change in its prose, and the code's own marks, folds, steps and place.

/// docs/backups.md with a paragraph in it whose word changed.
const _hourly = (
  path: BackupsPage.path,
  from: null,
  was: '# Backups\n\nA copy is kept every night.\n\nIt stays here.\n',
  now: '# Backups\n\nA copy is kept every hour.\n\nIt stays here.\n',
);

/// The same, 200 paragraphs long, each fifth of ten changed: 20 changes, the
/// first at paragraph 5.
final _long = (
  path: BackupsPage.path,
  from: null,
  was: copiesText(200, stayed: {for (var n = 5; n <= 200; n += 10) n}),
  now: copiesText(200),
);

/// The same, 40 paragraphs of four lines in the file, the second of each
/// changed.
final _wrapped = (
  path: BackupsPage.path,
  from: null,
  was: wrappedText(40, goes: 'nightly'),
  now: wrappedText(40, goes: 'hourly'),
);

/// The same with a paragraph of twelve lines in the file, whose [first] says how
/// often a copy is made and whose [last] how long it's kept, five paragraphs,
/// and one of [end].
String _twelveLines({
  required String first,
  required String last,
  required String end,
}) => '$first\n$_tenBetween\n$last\n\n${copiesText(5)}\n$end\n';
final _tenBetween = [
  for (var line = 2; line <= 11; line++) 'Line $line stays as it was.',
].join('\n');

/// Its first and its last line changed, a change each, and its end, a third.
final _twiceChanged = (
  path: BackupsPage.path,
  from: null,
  was: _twelveLines(
    first: 'A copy is made nightly.',
    last: 'It is kept a week.',
    end: 'Ask us on Monday.',
  ),
  now: _twelveLines(
    first: 'A copy is made hourly.',
    last: 'It is kept a month.',
    end: 'Ask us on Friday.',
  ),
);

/// That paragraph as its page reads it.
final _twelveRead =
    'A copy is made hourly. ${_tenBetween.replaceAll('\n', ' ')} It is kept a month.';

/// Another of its paragraphs, whose last line alone changed.
final _ofEachCopy =
    'Of each copy: ${_tenBetween.replaceAll('\n', ' ')} It is kept a month.';

/// Read or Markdown, whichever isn't picked, in the head of a review too narrow
/// for the two.
final _otherReading = inReview(
  find.byWidgetPredicate(
    (widget) =>
        widget is IconButtonGhost &&
        (widget.tip == ReviewPageSwitch.showsMarkdown ||
            widget.tip == ReviewPageSwitch.showsPage),
  ),
);

/// Mark and go to the next, in the review's pill.
final _markAndGo = inReview(find.bySemanticsLabel('Mark and go to the next'));

void main() {
  readsSemantics();

  group(
    "Given kestrel's review given the window, docs/backups.md rewritten in part, its texts read,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = markdownReview((
          path: BackupsPage.path,
          from: null,
          was: BackupsPage.was,
          now: BackupsPage.now,
        ));
      });

      testWidgets('when it opens, '
          'then it reads as its page: what changed in place, what was rewritten the old over the new.', (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        expect(codeShown(tester), [
          'Backups',
          '± Kestrel keeps a copy of your data every [-night-] {+hour+}. Copies stay on the server that made them, so a lost server takes them with it.',
          'Restore a copy',
          '− To restore a copy, stop the server, put the copy in place of the database, and start the server again. Everything written since the copy was made is lost.',
          '+ Run kestrel restore and pick a copy. The server stops by itself, takes the copy and starts again. What was written since then is kept beside it, so you can still bring a note back.',
          '− 1. Stop the server.',
          '2. Copy the backup over kestrel.db.',
          '3. Start the server.',
          '± kestrel stop',
          'cp backups/2026-11-05.db kestrel.db',
          'kestrel start',
          'kestrel restore 2026-11-05',
          '+ A restore signs every device out. Each one signs in again with its own code.',
          'Devices that were offline send what they wrote once they reach the server again.',
          'Keep copies elsewhere',
          'Set a folder to send each copy to. It can be a mounted drive or a bucket.',
          "± A copy that couldn't be sent is tried again [-with the next one-] {+within the hour+}, and Kestrel says so on its status page.",
        ]);
      });

      testWidgets('when Markdown is clicked, '
          'then it reads as its lines.', (tester) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tester.tap(readsAsTab('Markdown'));
        await letPageSettle(tester);

        expect(codeShown(tester).take(4), [
          '1 # Backups',
          '2',
          '3 − Kestrel keeps a copy of your data every night. Copies stay on the server that made them, so a lost server takes them with it.',
          '3 + Kestrel keeps a copy of your data every hour. Copies stay on the server that made them, so a lost server takes them with it.',
        ]);
      });

      testWidgets("when its first change's box is clicked, "
          'then the change reads as the file does now, what went gone, and says show diff.', (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tester.tap(
          boxOnBlock(
            'Kestrel keeps a copy of your data every hour. Copies stay on the server that made them, so a lost server takes them with it.',
          ),
        );
        await letPageSettle(tester);

        expect(codeShown(tester).take(6), [
          'Backups',
          'Kestrel keeps a copy of your data every hour. Copies stay on the server that made them, so a lost server takes them with it. show diff',
          'Restore a copy',
          'Run kestrel restore and pick a copy. The server stops by itself, takes the copy and starts again. What was written since then is kept beside it, so you can still bring a note back.',
          'kestrel restore 2026-11-05',
          'A restore signs every device out. Each one signs in again with its own code.',
        ]);
      });

      testWidgets(
        "when its first change's box is clicked and its motion is midway, "
        'then a step of the list that went is folding away, less tall than it stood and not gone.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          final stood = blockTallNow(tester, 'Stop the server.');

          await tester.tap(
            boxOnBlock(
              'Kestrel keeps a copy of your data every hour. Copies stay on the server that made them, so a lost server takes them with it.',
            ),
          );
          await tester.pump();
          await tester.pump(midMotion);

          expect(
            blockTallNow(tester, 'Stop the server.'),
            inExclusiveRange(0, stood),
          );
        },
      );
    },
  );

  group(
    "Given kestrel's review given the window, docs/backups.md with a word of a paragraph changed, the change reviewed,",
    () {
      late FakeBackend backend;

      setUp(() => backend = markdownReview(_hourly, marked: {'m1'}));

      testWidgets('when it opens, '
          'then the paragraph reads as it does now, and says show diff.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        expect(codeShown(tester), [
          'Backups',
          'A copy is kept every hour. show diff',
          'It stays here.',
        ]);
      });

      testWidgets(
        'when show diff is clicked, '
        'then what went stands beside what came again, and hide diff at its end.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(inReviewCode(find.bySemanticsLabel('show diff')));
          await letPageSettle(tester);

          expect(codeShown(tester), [
            'Backups',
            '± A copy is kept every [-night-] {+hour+}. hide diff',
            'It stays here.',
          ]);
        },
      );

      testWidgets(
        'when its check is clicked, '
        'then its change is left to review again, its words as its diff has them.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(boxOnBlock('A copy is kept every hour.'));
          await letPageSettle(tester);

          expect(codeShown(tester), [
            'Backups',
            '± A copy is kept every [-night-] {+hour+}.',
            'It stays here.',
          ]);
        },
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, a word of one paragraph of docs/backups.md changed, its heading and its last paragraph around it as they were, "
    'when it opens, '
    'then the bar of the change in front of you runs beside that paragraph alone (design page 143).',
    (tester) async {
      await startWithReview(tester, markdownReview(_hourly), size: wideWindow);

      await openReviewExpanded(tester);

      expect(besideTheBar(tester), ['A copy is kept every hour.']);
    },
  );

  testWidgets(
    "Given kestrel's review given the window, a change of docs/backups.md that edits its first paragraph and rewrites the one under its second heading, its headings and its last paragraph as they were, "
    'when it opens, '
    'then the bar runs from the first paragraph to the rewritten one, the second heading between them too (design page 143).',
    (tester) async {
      await startWithReview(
        tester,
        markdownReview((
          path: BackupsPage.path,
          from: null,
          was:
              '# Backups\n\nA copy is kept every night.\n\n## Restore\n\nStop the server first.\n\nIt stays here.\n',
          now:
              '# Backups\n\nA copy is kept every hour.\n\n## Restore\n\nRun kestrel restore, which does it all.\n\nIt stays here.\n',
        )),
        size: wideWindow,
      );

      await openReviewExpanded(tester);

      expect(besideTheBar(tester), [
        'A copy is kept every hour.',
        'Restore',
        'Stop the server first.',
        'Run kestrel restore, which does it all.',
      ]);
    },
  );

  testWidgets(
    "Given kestrel's review given the window, two paragraphs of docs/backups.md changed in one change, an HTML comment between them, which a page can't draw, "
    'when it opens, '
    'then the bar runs beside the comment too, and beside nothing over the first or under the second (design page 143).',
    (tester) async {
      await startWithReview(
        tester,
        markdownReview((
          path: BackupsPage.path,
          from: null,
          was:
              '# Backups\n\nA copy is kept every night.\n\n<!-- Ask Ada. -->\n\nIt is kept a week.\n\nIt stays here.\n',
          now:
              '# Backups\n\nA copy is kept every hour.\n\n<!-- Ask Ada. -->\n\nIt is kept a month.\n\nIt stays here.\n',
        )),
        size: wideWindow,
      );

      await openReviewExpanded(tester);

      expect(besideTheBar(tester), [
        'A copy is kept every hour.',
        '<!-- Ask Ada. -->',
        'It is kept a month.',
      ]);
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/backups.md losing two paragraphs between its heading and its last, "
    "when their change's box is clicked, "
    'then they fold into one row that says how many lines went.',
    (tester) async {
      await startWithReview(
        tester,
        markdownReview((
          path: BackupsPage.path,
          from: null,
          was: '# Backups\n\nA copy is kept.\n\nIt stays here.\n\nAsk us.\n',
          now: '# Backups\n\nAsk us.\n',
        )),
      );
      await openReviewExpanded(tester);

      await tester.tap(boxOnBlock('A copy is kept.'));
      await letPageSettle(tester);

      expect(codeShown(tester), [
        'Backups',
        '4 removed lines, reviewed show diff',
        'Ask us.',
      ]);
    },
  );

  group(
    "Given kestrel's review given the window, docs/backups.md of 200 paragraphs, the fifth of each ten changed,",
    () {
      late FakeBackend backend;

      setUp(() => backend = markdownReview(_long));

      testWidgets(
        'when it opens, '
        'then what stands between two changes folds, as many lines as it hides.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          expect(codeShown(tester).take(6), [
            '3 lines',
            copyStays(4),
            '± Copy 5 [-stayed-] {+stays+} on server 5.',
            copyStays(6),
            '7 lines',
            copyStays(14),
          ]);
        },
      );

      testWidgets('when the fold between its first two changes is opened, '
          'then its seven paragraphs stand in its place.', (tester) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tester.tap(foldButtonsIn(foldHolding(tester, 20)).first);
        await letPageSettle(tester);

        expect(codeShown(tester).skip(3).take(9), [
          for (var n = 6; n <= 14; n++) copyStays(n),
        ]);
      });

      testWidgets('when ↓ is clicked, '
          "then the paragraph over the second change stands under the bar.", (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tester.tap(nextChange);
        await letPageSettle(tester);

        expect(
          tester.getTopLeft(pageBlock(copyStays(14))).dy,
          moreOrLessEquals(underTheBar(tester)),
        );
      });

      testWidgets(
        'when ↓ is clicked twice, then Markdown, '
        'then the line of the paragraph that stood under the bar stands there.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          await tester.tap(nextChange);
          await letPageSettle(tester);
          await tester.tap(nextChange);
          await letPageSettle(tester);
          final stood = tester.getTopLeft(pageBlock(copyStays(24))).dy;

          await tester.tap(readsAsTab('Markdown'));
          await letPageSettle(tester);

          expect(
            tester.getTopLeft(codeLine(copyStays(24))).dy,
            moreOrLessEquals(stood),
          );
        },
      );

      testWidgets(
        'when a line of its Markdown is put under the bar and Read is clicked, '
        "then the line's paragraph stands there.",
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          await tester.tap(readsAsTab('Markdown'));
          await letPageSettle(tester);
          await putUnderTheBar(tester, copyStays(24));
          final stood = tester.getTopLeft(codeLine(copyStays(24))).dy;

          await tester.tap(readsAsTab('Read'));
          await letPageSettle(tester);

          expect(
            tester.getTopLeft(pageBlock(copyStays(24))).dy,
            moreOrLessEquals(stood),
          );
        },
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/backups.md of 40 paragraphs of four lines each in the file, read as its lines, the third line of paragraph 20 under the bar, "
    'when Read is clicked, and Markdown after it, '
    'then that line stands where it stood.',
    (tester) async {
      await startWithReview(tester, markdownReview(_wrapped), size: wideWindow);
      await openReviewExpanded(tester);
      await tester.tap(readsAsTab('Markdown'));
      await letPageSettle(tester);
      await putUnderTheBar(tester, wrappedLine(20, 3));
      final stood = tester.getTopLeft(codeLine(wrappedLine(20, 3))).dy;

      await tester.tap(readsAsTab('Read'));
      await letPageSettle(tester);
      await tester.tap(readsAsTab('Markdown'));
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(codeLine(wrappedLine(20, 3))).dy,
        moreOrLessEquals(stood),
      );
    },
  );

  testWidgets(
    "Given kestrel's review docked beside its chat at the panel's narrowest, docs/backups.md of 40 paragraphs of four lines each in the file, read as its lines, the third line of paragraph 20 under the bar, "
    'when it is read as its page, another chat is opened, its own again, and it is read as its lines, '
    'then that line stands where it stood.',
    (tester) async {
      await startWithReview(
        tester,
        markdownReview(_wrapped),
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.panelLeast),
        ),
      );
      await openReviewDocked(tester);
      await tester.tap(_otherReading);
      await letPageSettle(tester);
      await putUnderTheBar(tester, wrappedLine(20, 3));
      final stood = tester.getTopLeft(codeLine(wrappedLine(20, 3))).dy;

      await tester.tap(_otherReading);
      await letPageSettle(tester);
      await tester.tap(chatRowOf(DecisionsPage.brief.name));
      await letPageSettle(tester);
      await tester.tap(chatRowOf(DecisionsPage.designPages.name));
      await settle(tester);
      await tester.tap(_otherReading);
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(codeLine(wrappedLine(20, 3))).dy,
        moreOrLessEquals(stood),
      );
    },
  );

  group(
    "Given kestrel's review given the window, docs/backups.md with a paragraph of twelve lines in the file, its first and its last each a change, and a third change at the file's end,",
    () {
      late FakeBackend backend;

      setUp(() => backend = markdownReview(_twiceChanged));

      testWidgets('when it opens, '
          'then the paragraph has one box, and the end its own.', (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        expect(blocksBoxed(tester), [_twelveRead, 'Ask us on Friday.']);
      });

      testWidgets("when the paragraph's box is clicked, "
          'then both its changes are marked reviewed.', (tester) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tester.tap(boxOnBlock(_twelveRead));
        await letPageSettle(tester);

        expect(wholesAsked(backend), ['m1 m2, 2']);
      });

      testWidgets('when Mark and go to the next is clicked, '
          'then both its changes are marked reviewed.', (tester) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tester.tap(_markAndGo);
        await letPageSettle(tester);

        expect(wholesAsked(backend), ['m1 m2, 2']);
      });

      testWidgets('when Mark and go to the next is clicked, '
          'then the change at the end is in front of you.', (tester) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tester.tap(_markAndGo);
        await letPageSettle(tester);

        expect(blocksInFront(tester), ['Ask us on Friday.']);
      });

      testWidgets('when ↓ is clicked, '
          'then the change at the end is in front of you.', (tester) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tester.tap(nextChange);
        await letPageSettle(tester);

        expect(blocksInFront(tester), ['Ask us on Friday.']);
      });
    },
  );

  group(
    "Given kestrel's review given the window, docs/backups.md with a paragraph of twelve lines in the file, its first and its last each a change, the first alone reviewed,",
    () {
      late FakeBackend backend;

      setUp(() => backend = markdownReview(_twiceChanged, marked: {'m1'}));

      testWidgets('when it opens, '
          'then the paragraph reads as its diff, both its changes in it.', (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        expect(
          codeShown(tester).first,
          '± A copy is made [-nightly-] {+hourly+}. ${_tenBetween.replaceAll('\n', ' ')} It is kept a [-week-] {+month+}.',
        );
      });

      testWidgets('when it opens, '
          "then the paragraph's box is left to mark, and in front of you.", (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        expect(
          (
            left: descendant(
              of: pageBlock(_twelveRead),
              matching: find.bySemanticsLabel('Mark reviewed'),
            ).evaluate().length,
            front: blocksInFront(tester).join(),
          ),
          (left: 1, front: _twelveRead),
        );
      });
    },
  );

  group(
    "Given kestrel's review given the window, docs/backups.md with a line changed over a paragraph of twelve lines in the file, the last of them changed too,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = markdownReview((
          path: BackupsPage.path,
          from: null,
          was:
              'Copies go out nightly.\n\nOf each copy:\n$_tenBetween\nIt is kept a week.\n',
          now:
              'Copies go out hourly.\n\nOf each copy:\n$_tenBetween\nIt is kept a month.\n',
        )),
      );

      testWidgets('when it opens, '
          'then each of the two has a box of its own.', (tester) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        expect(blocksBoxed(tester), ['Copies go out hourly.', _ofEachCopy]);
      });

      testWidgets(
        "when the paragraph's own box is clicked first, "
        'then the paragraph reads as it does now, and says show diff, the line over it left as its diff.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await tester.tap(boxOnBlock(_ofEachCopy));
          await letPageSettle(tester);

          expect(codeShown(tester), [
            '± Copies go out [-nightly-] {+hourly+}.',
            '$_ofEachCopy show diff',
          ]);
        },
      );

      testWidgets("when the line's box is clicked first, "
          'then the line alone reads as it does now, and says show diff.', (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tester.tap(boxOnBlock('Copies go out hourly.'));
        await letPageSettle(tester);

        expect(codeShown(tester), [
          'Copies go out hourly. show diff',
          '± Of each copy: ${_tenBetween.replaceAll('\n', ' ')} It is kept a [-week-] {+month+}.',
        ]);
      });
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/backups.md with a line joined to the paragraph of twelve lines in the file under it, the blank line between them gone, and the last of the twelve changed too, "
    'when their box is clicked, '
    'then the joined paragraph reads as it does now, all of its diff folded with what went.',
    (tester) async {
      await startWithReview(
        tester,
        markdownReview((
          path: BackupsPage.path,
          from: null,
          was:
              'Copies go out nightly.\n\nOf each copy:\n$_tenBetween\nIt is kept a week.\n',
          now:
              'Copies go out nightly.\nOf each copy:\n$_tenBetween\nIt is kept a month.\n',
        )),
        size: wideWindow,
      );
      await openReviewExpanded(tester);

      await tester.tap(boxOnBlock('Copies go out nightly.'));
      await letPageSettle(tester);

      expect(codeShown(tester), [
        'Copies go out nightly. $_ofEachCopy show diff',
      ]);
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/backups.md with a line changed over a paragraph of twelve lines in the file, its first and its last changed too, "
    "when the line's box is clicked, "
    'then the paragraph, which both changes changed, reads as it does now with it.',
    (tester) async {
      await startWithReview(
        tester,
        markdownReview((
          path: BackupsPage.path,
          from: null,
          was:
              'Copies go out nightly.\n\nOf each old copy:\n$_tenBetween\nIt is kept a week.\n',
          now:
              'Copies go out hourly.\n\nOf each new copy:\n$_tenBetween\nIt is kept a month.\n',
        )),
        size: wideWindow,
      );
      await openReviewExpanded(tester);

      await tester.tap(boxOnBlock('Copies go out hourly.'));
      await letPageSettle(tester);

      expect(codeShown(tester), [
        'Copies go out hourly. show diff',
        'Of each new copy: ${_tenBetween.replaceAll('\n', ' ')} It is kept a month.',
      ]);
    },
  );

  testWidgets(
    "Given kestrel's review docked beside its chat, docs/backups.md of 200 paragraphs, the fifth of each ten changed, scrolled to its second change, "
    'when another chat is opened, and its own again, '
    'then the paragraph you read stands where it stood.',
    (tester) async {
      await startWithReview(tester, markdownReview(_long));
      await openReviewDocked(tester);
      await tester.tap(nextChange);
      await letPageSettle(tester);
      final stood = tester.getTopLeft(pageBlock(copyStays(14))).dy;

      await tester.tap(chatRowOf(DecisionsPage.brief.name));
      await letPageSettle(tester);
      await tester.tap(chatRowOf(DecisionsPage.designPages.name));
      await settle(tester);

      expect(
        tester.getTopLeft(pageBlock(copyStays(14))).dy,
        moreOrLessEquals(stood),
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/backups.md of 5,000 lines, its paragraph 5 changed, "
    'when Whole file is clicked, '
    'then its 2,500 paragraphs stand, unfolded, those near the view alone measured.',
    (tester) async {
      await startWithReview(
        tester,
        markdownReview((
          path: BackupsPage.path,
          from: null,
          was: copiesText(2500, stayed: {5}),
          now: copiesText(2500),
        )),
      );
      await openReviewExpanded(tester);

      await tester.tap(wholeFileButton);
      await letPageSettle(tester);

      final layout = codeLayoutIn(tester, reviewCode);
      expect(
        (
          paragraphs: layout.rows.whereType<CodeBlock>().length,
          folds: foldsStanding.evaluate().length,
          few: layout.linesMeasured < 500,
        ),
        (paragraphs: 2500, folds: 0, few: true),
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/backups.md with one paragraph between those around its two changes, "
    'when it opens, '
    'then that paragraph stands, no fold hiding it alone.',
    (tester) async {
      await startWithReview(
        tester,
        markdownReview((
          path: BackupsPage.path,
          from: null,
          was: copiesText(9, stayed: {2, 6}),
          now: copiesText(9),
        )),
      );

      await openReviewExpanded(tester);

      expect(codeShown(tester), [
        copyStays(1),
        '± Copy 2 [-stayed-] {+stays+} on server 2.',
        copyStays(3),
        copyStays(4),
        copyStays(5),
        '± Copy 6 [-stayed-] {+stays+} on server 6.',
        copyStays(7),
        '2 lines',
      ]);
    },
  );

  group(
    "Given kestrel's review given the window, docs/backups.md with one of GitHub's tips, a word of it changed,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = markdownReview((
          path: BackupsPage.path,
          from: null,
          was:
              '# Backups\n\n> [!TIP]\n> A copy is kept every night.\n\nAsk us.\n',
          now:
              '# Backups\n\n> [!TIP]\n> A copy is kept every hour.\n\nAsk us.\n',
        )),
      );

      testWidgets('when it opens, '
          'then Tip stands over its words, once, and its marker nowhere.', (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        expect(codeShown(tester), [
          'Backups',
          '± Tip A copy is kept every [-night-] {+hour+}.',
          'Ask us.',
        ]);
      });

      testWidgets('when it opens, '
          "then its bar is a tip's, in green.", (tester) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        expect(
          barOfBlock(tester, 'A copy is kept every hour.'),
          paletteOf(tester, pageBlock('A copy is kept every hour.')).positive,
        );
      });

      testWidgets("when a note is begun on it by a click with Ctrl held, "
          "then it's on its words' line, not its marker's.", (tester) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await ctrlClickBlock(tester, 'A copy is kept every hour.');

        expect(noteOn('backups.md 4'), isTrue);
      });
    },
  );

  testWidgets(
    "Given kestrel's review given the window, one of GitHub's notes in docs/backups.md made a warning, its words as they were, "
    'when it opens, '
    'then the note stands over the warning, one gone and one come.',
    (tester) async {
      await startWithReview(
        tester,
        markdownReview((
          path: BackupsPage.path,
          from: null,
          was: '# Backups\n\n> [!NOTE]\n> A copy is kept every hour.\n',
          now: '# Backups\n\n> [!WARNING]\n> A copy is kept every hour.\n',
        )),
        size: wideWindow,
      );

      await openReviewExpanded(tester);

      expect(codeShown(tester), [
        'Backups',
        '− Note A copy is kept every hour.',
        '+ Warning A copy is kept every hour.',
      ]);
    },
  );

  testWidgets(
    "Given kestrel's review given the window, the text at twice its size, docs/backups.md with one of GitHub's alerts over a paragraph and a list, "
    'when it opens, '
    'then its name, its words and both its steps stand, each whole in its block.',
    (tester) async {
      setTextScale(tester, largestText);
      await heedingOnly<ReviewPane>(
        () => startWithReview(
          tester,
          markdownReview((
            path: BackupsPage.path,
            from: null,
            was: '# Backups\n',
            now:
                '# Backups\n\n> [!CAUTION]\n> A restore signs every device out, each of which signs in again with its own code.\n>\n> - Stop the server.\n> - Start it again.\n\nAsk us.\n',
          )),
        ),
      );

      await heedingOnly<ReviewPane>(() => openReviewExpanded(tester));

      expect(
        (
          reads: codeShown(tester).join('\n'),
          cut: blocksCut(tester).join('\n'),
        ),
        (
          reads: [
            'Backups',
            '+ Caution A restore signs every device out, each of which signs in again with its own code.',
            'Stop the server.',
            'Start it again.',
            '+ Ask us.',
          ].join('\n'),
          cut: '',
        ),
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/backups.md with front matter over a paragraph, "
    'when a line of its front matter alone changed, '
    'then its front matter stands as its lines, that one gone and come, over the paragraph.',
    (tester) async {
      await startWithReview(
        tester,
        markdownReview((
          path: BackupsPage.path,
          from: null,
          was: '---\ntitle: Backups\norder: 1\n---\n\nA copy is kept.\n',
          now: '---\ntitle: Backups\norder: 2\n---\n\nA copy is kept.\n',
        )),
      );

      await openReviewExpanded(tester);

      expect(codeShown(tester), [
        '1 ---',
        '2 title: Backups',
        '3 − order: 1',
        '3 + order: 2',
        '4 ---',
        'A copy is kept.',
      ]);
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/backups.md with a line of front matter wider than the code, Wrap off, "
    'when it opens, '
    'then that line wraps, all of it in the code, as a page always does.',
    (tester) async {
      final long =
          'title: ${[for (var n = 1; n <= 60; n++) 'copy$n'].join(' ')}';
      await startWithReview(
        tester,
        markdownReview((
          path: BackupsPage.path,
          from: null,
          was: '---\norder: 1\n---\n\nA copy is kept.\n',
          now: '---\n$long\n---\n\nA copy is kept.\n',
        )),
        overrides: [codeWrapsAtStartProvider.overrideWithValue(false)],
      );

      await openReviewExpanded(tester);

      expect(
        codeRowsIn(tester, reviewCode, codeLine(long)).length,
        greaterThan(1),
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/backups.md written new, "
    'when it opens, '
    'then its page stands, every block of it new.',
    (tester) async {
      await startWithReview(
        tester,
        markdownReview((
          path: BackupsPage.path,
          from: null,
          was: null,
          now: '# Backups\n\nA copy is kept.\n',
        )),
      );

      await openReviewExpanded(tester);

      expect(codeShown(tester), ['+ Backups', '+ A copy is kept.']);
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/backups.md taken out, "
    'when it opens, '
    'then its page stands, every block of it gone.',
    (tester) async {
      await startWithReview(
        tester,
        markdownReview((
          path: BackupsPage.path,
          from: null,
          was: '# Backups\n\nA copy is kept.\n',
          now: null,
        )),
      );

      await openReviewExpanded(tester);

      expect(codeShown(tester), ['− Backups', '− A copy is kept.']);
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/copies.md renamed docs/backups.md with a word changed, "
    'when it opens, '
    'then it reads as its page, the word changed in place.',
    (tester) async {
      await startWithReview(
        tester,
        markdownReview((
          path: BackupsPage.path,
          from: 'docs/copies.md',
          was: 'A copy is kept every night.\n',
          now: 'A copy is kept every hour.\n',
        )),
      );

      await openReviewExpanded(tester);

      expect(codeShown(tester), ['± A copy is kept every [-night-] {+hour+}.']);
    },
  );

  testWidgets(
    "Given kestrel's review on a server slow to read a file's texts, docs/backups.md with a word changed, "
    'when it opens and its texts come, '
    'then nothing of it shows before them, neither its lines nor its page, and its page once they came.',
    (tester) async {
      final texts = Completer<void>();
      final backend = markdownReview(_hourly)..reviewTextsHeld = texts.future;
      await startWithReview(tester, backend);

      await openReviewExpanded(tester);
      final before = codeShown(tester);
      texts.complete();
      await letPageSettle(tester);

      expect(
        (before: before.join('\n'), after: codeShown(tester).join('\n')),
        (
          before: '',
          after: [
            'Backups',
            '± A copy is kept every [-night-] {+hour+}.',
            'It stays here.',
          ].join('\n'),
        ),
      );
    },
  );

  testWidgets(
    "Given kestrel's review on a server that can't read a file's texts, docs/backups.md with a word changed, "
    'when it opens, '
    'then it reads as its lines, with no Read and Markdown in its head.',
    (tester) async {
      final backend = markdownReview(_hourly)..reviewTextsFail = true;
      await startWithReview(tester, backend, size: wideWindow);

      await openReviewExpanded(tester);

      expect(
        (
          lines: codeShown(tester).join('\n'),
          switches: readsAs.evaluate().length,
        ),
        (
          lines: [
            '1 # Backups',
            '2',
            '3 − A copy is kept every night.',
            '3 + A copy is kept every hour.',
            '4',
            '5 It stays here.',
          ].join('\n'),
          switches: 0,
        ),
      );
    },
  );

  group(
    "Given kestrel's review given the window, docs/backups.md and docs/restore.md each with a word changed,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = markdownReview(
          _hourly,
          others: [
            (
              path: 'docs/restore.md',
              from: null,
              was: 'Pick a copy.\n',
              now: 'Pick one copy.\n',
            ),
          ],
        );
      });

      testWidgets(
        'when Markdown is clicked on the first and the second is opened, '
        'then the second reads as its lines too.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewOnFile(tester, 'backups.md');

          await tester.tap(readsAsTab('Markdown'));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('restore.md')).first);
          await letPageSettle(tester);

          expect(codeShown(tester), ['1 − Pick a copy.', '1 + Pick one copy.']);
        },
      );
    },
  );

  group(
    "Given kestrel's review given the window, docs/backups.md open as its page,",
    () {
      late FakeBackend backend;

      setUp(() => backend = markdownReview(_hourly));

      testWidgets(
        'when its head is read, '
        'then Wrap stands in its place with nothing to do, saying that a page always wraps.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          final wrap = tester.widget<IconButtonGhost>(reviewWrap);

          expect(
            (does: wrap.onPressed != null, tip: wrap.tip),
            (does: false, tip: 'A page always wraps'),
          );
        },
      );

      testWidgets('when Alt+Z is pressed, '
          'then the code of the other files wraps as it did.', (tester) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await pressAltZ(tester);

        expect(containerOf(tester).read(codeWrapsProvider), isTrue);
      });
    },
  );

  testWidgets(
    "Given kestrel's review docked beside its chat at the panel's narrowest, docs/backups.md with a word changed, "
    'when the button in its head is clicked, '
    'then it reads as its lines, the button in the place of Read and Markdown.',
    (tester) async {
      await startWithReview(
        tester,
        markdownReview(_hourly),
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.panelLeast),
        ),
      );
      await openReviewDocked(tester);
      final words = readsAs.evaluate().length;

      await tester.tap(_otherReading);
      await letPageSettle(tester);

      expect(
        (
          words: words,
          first: codeShown(tester).first,
          overflow: tester.takeException(),
        ),
        (words: 0, first: '1 # Backups', overflow: null),
      );
    },
  );

  testWidgets(
    "Given kestrel's review docked beside its chat at the panel's narrowest, the text at twice its size, "
    'when docs/backups.md opens, a heading, a paragraph, a list and a table in it, '
    'then every word of its page can be read, each block as tall as its words.',
    (tester) async {
      setTextScale(tester, largestText);
      await heedingOnly<ReviewPane>(
        () => startWithReview(
          tester,
          markdownReview((
            path: BackupsPage.path,
            from: null,
            was: null,
            now:
                '# Backups\n\nA copy is kept every hour on the server that made it.\n\n'
                '- Stop it.\n- Start it again once the copy is in its place.\n\n'
                '| Copy | Kept |\n|---|---|\n| Daily | a week |\n',
          )),
          frame: FakeFrame(
            sideWidths: const SideWidths(panel: SideWidths.panelLeast),
          ),
        ),
      );

      await heedingOnly<ReviewPane>(() => openReviewDocked(tester));

      expect([
        ...unreadable(tester, within: reviewCode),
        ...blocksCut(tester),
      ], isEmpty);
    },
  );

  testWidgets(
    "Given History given the window, the review's second commit writing docs/backups.md new, a heading over a paragraph, "
    "when the file is clicked in its files and the button to its Markdown on its row, "
    'then it reads as its lines.',
    (tester) async {
      await openHistoryExpanded(
        tester,
        historyOfBackups('# Backups\n\nA copy is kept.\n'),
      );
      await tester.tap(historyFileRow(BackupsPage.path));
      await letPageSettle(tester);

      await tester.tap(
        inHistory(
          find.byWidgetPredicate(
            (widget) =>
                widget is IconButtonGhost &&
                widget.tip == ReviewPageSwitch.showsMarkdown,
          ),
        ),
      );
      await letPageSettle(tester);

      expect(historyCodeShown(tester), [
        '1 + # Backups',
        '2 +',
        '3 + A copy is kept.',
      ]);
    },
  );

  testWidgets(
    "Given History given the window, the review's second commit changing a word of docs/backups.md, git reading its texts there, "
    'when the file is clicked in its files, '
    'then it reads as its page, the word changed in place.',
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          commitDiffs: [
            ReviewCommitDiff(
              key: ReviewPage.second,
              sha: ReviewPage.second,
              parent: ReviewPage.first,
              files: [
                ReviewFile(
                  path: BackupsPage.path,
                  oldBlob: 'nightly',
                  newBlob: 'hourly',
                  changes: markdownFile(
                    was: _hourly.was,
                    now: _hourly.now,
                  ).changes,
                ),
              ],
            ),
          ],
          commitTexts: {
            (ReviewPage.second, 'nightly'): _hourly.was,
            (ReviewPage.second, 'hourly'): _hourly.now,
          },
        ),
      );

      await tester.tap(historyFileRow(BackupsPage.path));
      await letPageSettle(tester);

      expect(historyCodeShown(tester), [
        'Backups',
        '± A copy is kept every [-night-] {+hour+}.',
        'It stays here.',
      ]);
    },
  );

  group(
    'Given a folder this device keeps how its reviews read a Markdown file in,',
    () {
      late Directory folder;
      late ReviewPagesFile kept;

      setUp(() {
        folder = Directory.systemTemp.createTempSync('review_pages.');
        kept = ReviewPagesFile(File('${folder.path}/review_pages.json'));
      });

      tearDown(() {
        folder.deleteSync(recursive: true);
      });

      test('when nothing was kept yet, '
          'then the next window reads one as its page.', () async {
        expect(await kept.read(), PageMode.read);
      });

      test('when Markdown is picked, '
          'then the device keeps it for the next window.', () async {
        final container = ProviderContainer(
          overrides: [reviewPagesFileProvider.overrideWithValue(kept)],
        );
        addTearDown(container.dispose);

        container.read(reviewPagesProvider.notifier).choose(PageMode.markdown);
        await kept.written;

        expect(await kept.read(), PageMode.markdown);
      });
    },
  );
}
