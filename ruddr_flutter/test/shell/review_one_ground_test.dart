import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart' show acceptedBand;
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/app.dart' show mouseIn;
import '../support/markdown_review.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/row_grounds.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'box_list_still_test.dart' show windowAt;
import 'review_folded_test.dart' show benchReview, linesOf;

// What changed together stands on one ground, with no line between its rows, in
// a page and in code, at any scale of the screen and wherever you've scrolled
// (A802; review.md, *A Markdown file reads as its page*): the screen's pixels,
// read straight down where nothing but the rows' ground stands.

/// docs/backups.md, new: a list, and a paragraph after it, thirty times over.
final _listsText = [
  '# Backups',
  for (var at = 1; at <= 30; at++) ...[
    '',
    '- Copy $at',
    '- Its log',
    '',
    'Kept for $at days.',
  ],
].join('\n');

/// The same, holding a code block and a table.
const _cardsText = '''
# Backups

```sh
tar czf day.tgz data
scp day.tgz box:
rm day.tgz
```

| Kept | For |
| --- | --- |
| Hourly | A day |
| Daily | A month |
''';

/// kestrel's review of docs/backups.md, new, reading [text].
FakeBackend _newPage(String text) =>
    markdownReview((path: 'docs/backups.md', from: null, was: null, now: text));

/// The branch bench's review of lib/keep.dart: thirty lines gone, and thirty
/// come in their place.
FakeBackend _rewritten({Set<String> marked = const {}}) => benchReview([
  ReviewFile(
    path: 'lib/keep.dart',
    changes: [
      ReviewChange(
        id: 'k1',
        oldStart: 1,
        oldCount: 30,
        newStart: 1,
        newCount: 30,
        commits: const [ReviewPage.second],
        lines: [
          ...linesOf(ReviewLineKind.removed, [
            for (var at = 1; at <= 30; at++) 'keep($at);',
          ]),
          ...linesOf(ReviewLineKind.added, [
            for (var at = 1; at <= 30; at++) 'hold($at);',
          ]),
        ],
      ),
    ],
  ),
], marked: marked);

/// Opens [backend]'s review given the window, in [theme], on a screen at [scale].
Future<void> _open(
  WidgetTester tester,
  FakeBackend backend, {
  required Brightness theme,
  required double scale,
}) async {
  setSystemBrightness(tester, theme);
  await startWithReview(tester, backend);
  await openReviewExpanded(tester);
  windowAt(tester, scale);
  await letPageSettle(tester);
}

/// Scrolls the code to each of [stops] in turn, and reads the colours down it
/// there, near its right edge, past every row's words.
Future<Set<Color>> _scrolledTo(WidgetTester tester, List<double> stops) async {
  final view = tester.getRect(reviewCodeView);
  final colours = <Color>{};
  for (final stop in stops) {
    codeScrollOf(tester).jumpTo(stop);
    await tester.pump();
    colours.addAll(
      await groundsDown(
        tester,
        x: view.right - 60,
        from: view.top + 100,
        to: view.bottom - 100,
      ),
    );
  }
  return colours;
}

void main() {
  readsSemantics();

  group('Given a Markdown file new to a review, read as its page,', () {
    late FakeBackend backend;

    setUp(() => backend = _newPage(_listsText));

    testWidgets(
      'when its blocks scroll to between two pixels of a screen at 100 %, '
      'then they stand on the one green of what came, with no line across it.',
      (tester) async {
        await _open(tester, backend, theme: Brightness.light, scale: 1);

        final colours = await _scrolledTo(tester, [300.2, 341.5, 382.7]);

        expect(colours, {CodeInks.light.added});
      },
    );

    testWidgets(
      'when its blocks scroll to between two pixels of a screen at 110 %, '
      'then they stand on the one green of what came, with no line across it.',
      (tester) async {
        await _open(tester, backend, theme: Brightness.light, scale: 1.1);

        final colours = await _scrolledTo(tester, [300.2, 341.5, 382.7]);

        expect(colours, {CodeInks.light.added});
      },
    );

    testWidgets(
      'when its blocks scroll to between two pixels of a screen at 125 %, '
      'then they stand on the one green of what came, with no line across it.',
      (tester) async {
        await _open(tester, backend, theme: Brightness.light, scale: 1.25);

        final colours = await _scrolledTo(tester, [300.2, 341.5, 382.7]);

        expect(colours, {CodeInks.light.added});
      },
    );

    testWidgets(
      'when its blocks scroll to between two pixels in the dark theme, '
      'then they stand on the one green of what came, with no line across it.',
      (tester) async {
        await _open(tester, backend, theme: Brightness.dark, scale: 1.25);

        final colours = await _scrolledTo(tester, [300.2, 341.5, 382.7]);

        expect(colours, {CodeInks.dark.added});
      },
    );
  });

  group('Given thirty lines of code gone and thirty come in their place,', () {
    late FakeBackend backend;

    setUp(() => backend = _rewritten());

    testWidgets(
      'when they scroll to between two pixels of a screen at 100 %, '
      'then they stand on one red and one green, with no line across either nor between them.',
      (tester) async {
        await _open(tester, backend, theme: Brightness.light, scale: 1);

        final colours = await _scrolledTo(tester, [300.2, 321.5, 342.7]);

        expect(colours, {CodeInks.light.removed, CodeInks.light.added});
      },
    );

    testWidgets(
      'when they scroll to between two pixels of a screen at 110 %, '
      'then they stand on one red and one green, with no line across either nor between them.',
      (tester) async {
        await _open(tester, backend, theme: Brightness.light, scale: 1.1);

        final colours = await _scrolledTo(tester, [300.2, 321.5, 342.7]);

        expect(colours, {CodeInks.light.removed, CodeInks.light.added});
      },
    );

    testWidgets(
      'when they scroll to between two pixels of a screen at 125 %, '
      'then they stand on one red and one green, with no line across either nor between them.',
      (tester) async {
        await _open(tester, backend, theme: Brightness.light, scale: 1.25);

        final colours = await _scrolledTo(tester, [300.2, 321.5, 342.7]);

        expect(colours, {CodeInks.light.removed, CodeInks.light.added});
      },
    );

    testWidgets(
      'when they scroll to between two pixels in the dark theme, '
      'then they stand on one red and one green, with no line across either nor between them.',
      (tester) async {
        await _open(tester, backend, theme: Brightness.dark, scale: 1.25);

        final colours = await _scrolledTo(tester, [300.2, 321.5, 342.7]);

        expect(colours, {CodeInks.dark.removed, CodeInks.dark.added});
      },
    );

    testWidgets('when their change is marked reviewed, '
        'then those that came stand on one band, and their green is gone.', (
      tester,
    ) async {
      await _open(tester, backend, theme: Brightness.light, scale: 1.25);
      await tester.tap(boxOn('keep(1);'));
      await letPageSettle(tester);

      final colours = await groundsDown(
        tester,
        x: tester.getRect(reviewCodeView).right - 60,
        from: tester.getRect(codeLine('hold(1);')).top,
        to: tester.getRect(codeLine('hold(20);')).bottom,
      );

      final band = Color.alphaBlend(
        acceptedBand(Palette.light),
        CodeInks.light.ground,
      );
      expect(colours, {Color(band.toARGB32())});
    });
  });

  testWidgets(
    'Given a file of sixty new lines, whose still bars show until its lines come, '
    'when they have faded in and scroll to between two pixels of a screen at 125 %, '
    'then they stand on the one green of what came, with no line across it.',
    (tester) async {
      final held = Completer<void>();
      addTearDown(() => held.isCompleted ? null : held.complete());
      final backend = stagedReview(
        [
          addedFile('lib/keep.dart', 'k1', [
            for (var at = 1; at <= 60; at++) 'hold($at);',
          ], by: ReviewPage.second),
        ],
        commits: [
          stagesCommit(ReviewPage.second, 'feat: Keep the tide', ['k1']),
        ],
      )..reviewChangesWait.add(held.future);
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      windowAt(tester, 1.25);
      await tester.pump(onItsWayAfter);

      held.complete();
      await letPageSettle(tester);
      await letPageSettle(tester);
      final colours = await _scrolledTo(tester, [120.2, 141.5, 162.7]);

      expect(colours, {CodeInks.light.added});
    },
  );

  group('Given a new page with a code block and a table,', () {
    late FakeBackend backend;

    setUp(() => backend = _newPage(_cardsText));

    testWidgets(
      'when it shows on a screen at 125 %, '
      "then the code block's lines stand on one box, with no line across it.",
      (tester) async {
        await _open(tester, backend, theme: Brightness.light, scale: 1.25);

        final first = tester.getRect(textOnBlock('tar czf day.tgz data'));
        final last = tester.getRect(textOnBlock('rm day.tgz'));
        final colours = await groundsDown(
          tester,
          x: first.left - 6,
          from: first.top,
          to: last.bottom,
        );

        expect(colours, {Palette.light.surface});
      },
    );

    testWidgets('when it shows on a screen at 125 %, '
        "then the table's rows stand on one box, with no line at its edge.", (
      tester,
    ) async {
      await _open(tester, backend, theme: Brightness.light, scale: 1.25);

      final first = tester.getRect(
        find.textContaining('Hourly', findRichText: true),
      );
      final last = tester.getRect(
        find.textContaining('Daily', findRichText: true),
      );
      final colours = await groundsDown(
        tester,
        x: first.left - 6,
        from: first.top,
        to: last.bottom,
      );

      expect(colours, {Palette.light.surface});
    });
  });

  testWidgets('Given a line around a change, with the pointer on it, '
      'when the pointer leaves the code, '
      "then the line stands on the code's own ground again.", (tester) async {
    await startWithReview(tester, ReviewPage.backend());
    await openReviewExpanded(tester);
    final line = codeLine('  void pick(Model model) {');
    final mouse = await mouseIn(tester);
    await mouse.moveTo(tester.getCenter(line));
    await tester.pump();

    await mouse.moveTo(Offset.zero);
    await tester.pump();
    final row = tester.getRect(line);
    final colours = await groundsDown(
      tester,
      x: row.right - 60,
      from: row.top,
      to: row.bottom,
    );

    expect(colours, {CodeInks.light.ground});
  });
}
