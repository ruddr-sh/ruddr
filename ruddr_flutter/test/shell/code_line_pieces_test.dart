import 'dart:ui' show Size;

import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter/widgets.dart' show Element, Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/code_layout.dart' show CodeRowsSliver;
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show ReviewLineRow, ReviewPhoneLine;
import 'package:ruddr_flutter/src/widgets/popover.dart' show SheetGrab;

import '../phone/note_lines_in_sight_test.dart' show lineReading;
import '../support/app.dart' show deliver;
import '../support/builds.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_note_in_sight_test.dart' show noteOnLine, reviewOfLines;

// A604: a line of code is a few widgets, what never moves apart drawn as one
// piece, on the desktop and the phone alike, so that a file of hundreds of
// lines comes without a hitch; and going to a thread builds its own lines,
// none of the others.

/// How many widgets each line [lines] finds is, from the code's list down to
/// its words, all that stands in it counted, by the line's text.
Map<String, int> widgetsIn(Finder lines) => {
  for (final line in lines.evaluate())
    switch (line.widget) {
      ReviewLineRow(:final row) || ReviewPhoneLine(:final row) => row.line.text,
      _ => throw StateError('no line'),
    }: _widgetsOf(
      line,
    ),
};

int _widgetsOf(Element line) {
  var row = line;
  line.visitAncestorElements((above) {
    if (above.widget is CodeRowsSliver) return false;
    row = above;
    return true;
  });
  return 1 + collectAllElementsFrom(row, skipOffstage: false).length;
}

/// What the ends of the lines [code] finds say of the same change, in order.
List<String> sameChangesIn(Finder code) => [
  for (final words
      in find
          .descendant(of: code, matching: find.textContaining('same change ×'))
          .evaluate())
    (words.widget as Text).data!,
];

void main() {
  readsSemantics();

  group("Given the picker's review, a change of its in two places,", () {
    late FakeBackend backend;

    setUp(
      () => backend = ReviewPage.backend(
        review: ReviewPage.withSame({'c1', 'c2'}),
      ),
    );

    testWidgets(
      'when a third place of it comes with its code open on the desktop, '
      'then the ends of its lines say same change ×3 (A604).',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');

        backend.tellReview(ReviewPage.withSame({'c1', 'c2', 'c3'}));
        await deliver(tester);
        await letPageSettle(tester);

        expect(sameChangesIn(reviewCode), ['same change ×3', 'same change ×3']);
      },
    );

    testWidgets(
      'when a third place of it comes with its code open on the phone, '
      'then the ends of its lines say same change ×3 (A604).',
      (tester) async {
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'picker.dart');

        backend.tellReview(ReviewPage.withSame({'c1', 'c2', 'c3'}));
        await deliver(tester);
        await letPageSettle(tester);

        expect(sameChangesIn(phoneCode), ['same change ×3', 'same change ×3']);
      },
    );
  });

  testWidgets("Given the picker's review with its code open on the desktop, "
      'when a screen reader reads a changed line, '
      'then the line is a button it can press (A604, A606).', (tester) async {
    await startWithReview(tester, ReviewPage.backend());
    await openReviewOnFile(tester, 'picker.dart');
    final changed = inReviewCode(
      find.byWidgetPredicate(
        (widget) => widget is ReviewLineRow && widget.row.change != null,
      ),
    ).first;

    final read = tester.getSemantics(changed).getSemanticsData();

    expect(
      (
        button: read.flagsCollection.isButton,
        press: read.hasAction(SemanticsAction.tap),
      ),
      (button: true, press: true),
    );
  });

  testWidgets(
    'Given the review of helpers.dart on the phone, three thousand lines long, its first line in sight, '
    'when its code is scrolled to its foot and back, '
    "then its first line isn't kept from before, but drawn anew (A604).",
    (tester) async {
      await openReviewOnPhone(tester, reviewOfLines(3000));
      await openOnPhone(tester, 'helpers.dart');
      final before = tester.widget(phoneLine('line1'));

      await readCodeInToFoot(tester, phoneCode);
      final atFoot = phoneLine('line3000').evaluate().length;
      codeScrollIn(tester, phoneCode).jumpTo(0);
      await letPageSettle(tester);

      expect(
        (
          lastLines: atFoot,
          same: identical(tester.widget(phoneLine('line1')), before),
        ),
        (lastLines: 1, same: false),
      );
    },
  );

  group(
    'Given the review of helpers.dart, two hundred lines long, your note on its eighth line,',
    () {
      late FakeBackend backend;

      setUp(() => backend = reviewOfLines(200, notes: [noteOnLine(8)]));

      testWidgets(
        'when its code opens on the desktop, '
        'then each line but the first, which has the box, is fewer than ten widgets (A604).',
        (tester) async {
          await startWithReview(tester, backend, size: const Size(2560, 1392));

          await openReviewOnFile(tester, 'helpers.dart');

          final widgets = widgetsIn(inReviewCode(find.byType(ReviewLineRow)))
            ..remove('line1');
          expect(
            (
              some: widgets.isNotEmpty,
              tenOrMore: widgets.values.where((count) => count >= 10).length,
            ),
            (some: true, tenOrMore: 0),
          );
        },
      );

      testWidgets(
        'when its code opens on the phone, '
        'then each line but the first, which has the box, is fewer than ten widgets (A604).',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await openOnPhone(tester, 'helpers.dart');

          final widgets = widgetsIn(inPhoneCode(find.byType(ReviewPhoneLine)))
            ..remove('line1');
          expect(
            (
              some: widgets.isNotEmpty,
              tenOrMore: widgets.values.where((count) => count >= 10).length,
            ),
            (some: true, tenOrMore: 0),
          );
        },
      );

      testWidgets(
        'when a tap on that line on the phone opens its thread, '
        'then no other line of the code builds, in the first frame or as the sheet comes up (A604).',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'helpers.dart');

          final built = await builtOf<ReviewPhoneLine>(() async {
            await tester.tap(lineReading('line8'));
            await letPageSettle(tester);
          });

          expect(
            (
              others: built
                  .where((line) => line.row.line.text != 'line8')
                  .length,
              open: inReviewSheet(find.byType(SheetGrab)).evaluate().length,
            ),
            (others: 0, open: 1),
          );
        },
      );
    },
  );
}
