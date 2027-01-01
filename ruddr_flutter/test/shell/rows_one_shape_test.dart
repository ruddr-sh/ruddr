import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/code_marks.dart' show CodeGuideDrawn;
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show CodeGutter, codeScale;
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/app.dart' show mouseIn;
import '../support/code_cursor.dart';
import '../support/markdown_review.dart';
import '../support/nested_code.dart';
import '../support/page_field.dart';
import '../support/page_typing.dart';
import '../support/pages.dart';
import '../support/read_page.dart';
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/reviews.dart';
import '../support/row_grounds.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'box_list_still_test.dart' show windowAt;
import 'review_notes_test.dart' show n1Card, noteBackend;

// Whatever runs over several rows is drawn once, with no break between them
// (A803; review.md, *A Markdown file reads as its page*): a code block's and a
// table's box and a quote's bar in a page you read, and beside code the bar of the
// change in front of you, a note's ring, the guides and what's selected. The
// screen's pixels are read straight down each, scrolled to between two of them, in
// the light theme and in the dark one.

/// A page holding a code block, a table and a quote of two paragraphs, among
/// berths enough to scroll.
final _page =
    '''
${berthsTo(4)}

```sh
tar czf day.tgz data
scp day.tgz box:
rm day.tgz
```

| Kept | For |
| --- | --- |
| Hourly | A day |
| Daily | A month |

> A restore signs you out.
>
> Then sign in again.

${berthsTo(30)}
''';

/// [_page] with your caret at the end of its code's second line, and in the last cell
/// of its table.
final _code = _page.replaceFirst('box:', 'box:¦');
final _table = _page.replaceFirst('A month', 'A month¦');

/// More than a line of that cell holds.
const _more =
    ' and a week over, then another month of days, each of them kept for as long as '
    'the one before it, until the disk they all stand on has no more room for one';

/// What [read] reads in each theme.
Future<Map<Brightness, Set<Color>>> _inBoth(
  Future<Set<Color>> Function(Brightness theme) read,
) async => {for (final theme in Brightness.values) theme: await read(theme)};

/// The colours of a shape that is [light] or [dark] alone.
Map<Brightness, Object> _each({required Object light, required Object dark}) =>
    {Brightness.light: light, Brightness.dark: dark};

/// The colours straight down [_page] in each theme, on a screen at [scale],
/// scrolled to between two of its pixels, from the block reading [first] to the one
/// reading [last], [past] points in from their words' edge.
Future<Map<Brightness, Set<Color>>> _reads(
  WidgetTester tester, {
  required double scale,
  required String first,
  required String last,
  required double past,
}) => _inBoth((theme) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await readPage(tester, _page, theme: theme);
  windowAt(tester, scale);
  await letPageSettle(tester);
  scrollRead(tester, 40.4);
  await tester.pump();
  return _downBlocks(tester, first, last, past: past);
});

/// Types [letters] where the `¦` of [written] is, in each theme, on a screen at
/// [scale], scrolled to between two of its pixels, and once the page rests, reads
/// the colours straight down it as [_reads] does.
Future<Map<Brightness, Set<Color>>> _types(
  WidgetTester tester,
  String letters, {
  required String written,
  required double scale,
  required String first,
  required String last,
}) => _inBoth((theme) async {
  await tester.pumpWidget(const SizedBox.shrink());
  final scroll = await showPageField(tester, typingIn(written), theme: theme);
  windowAt(tester, scale);
  await letPageSettle(tester);
  scroll.jumpTo(40.4);
  await tester.pump();
  await SystemKeyboard(tester).type(letters);
  await letPageSettle(tester);
  return _downBlocks(tester, first, last, past: 6);
});

/// Opens [backend]'s review given the window, on its file [name], on a screen at
/// [scale], scrolled to between two of its pixels.
Future<void> _open(
  WidgetTester tester,
  FakeBackend backend, {
  required String name,
  required double scale,
}) async {
  await startWithReview(tester, backend);
  await openReviewExpanded(tester);
  await tester.tap(inReviewList(find.text(name)).first);
  windowAt(tester, scale);
  await letPageSettle(tester);
  final scroll = codeScrollOf(tester);
  scroll.jumpTo(scroll.pixels + .4);
  await tester.pump();
}

/// What [read] reads of the review as it stands, in each theme.
Future<Map<Brightness, Set<Color>>> _inThemes(
  WidgetTester tester,
  Future<Set<Color>> Function() read,
) => _inBoth((theme) async {
  setSystemBrightness(tester, theme);
  await letPageSettle(tester);
  return read();
});

/// The colours straight down the page from the block reading [first] to the one
/// reading [last], [past] points in from their words' edge, from the middle of the
/// one to that of the other.
Future<Set<Color>> _downBlocks(
  WidgetTester tester,
  String first,
  String last, {
  required double past,
}) {
  final top = tester.getRect(readBlock(first));
  return groundsDown(
    tester,
    x: top.left + past,
    from: top.center.dy,
    to: tester.getRect(readBlock(last)).center.dy,
  );
}

/// The colours straight down the ring at the gutter, over the picker's lines 42 to
/// 43.
Future<Set<Color>> _downRing(WidgetTester tester) {
  final first = tester.getRect(codeLineAt(ReviewPage.picker, 42));
  const gutter = CodeGutter.desktop;
  return groundsDown(
    tester,
    x:
        first.left +
        (gutter.boxFrom + gutter.box + gutter.number - 1) * codeScale,
    from: first.top,
    to: tester.getRect(codeLineAt(ReviewPage.picker, 43)).bottom,
  );
}

/// The colours straight down the guide of the block the cursor is in, over note's
/// lines [from] to [to].
Future<Set<Color>> _downGuide(
  WidgetTester tester, {
  required int from,
  required int to,
}) {
  final CodeGuideDrawn(:colour) = guidesOn(
    tester,
    reviewCode,
    NestedCode.noteLine(from),
  ).reduce((one, other) => other.colour.a > one.colour.a ? other : one);
  Rect guideOn(int line) => guidePaintedOn(
    tester,
    reviewCode,
    NestedCode.noteLine(line),
    painted(colour),
  ).down!;
  return groundsDown(
    tester,
    x: guideOn(from).center.dx,
    from: guideOn(from).top,
    to: guideOn(to).bottom,
  );
}

/// Drags the mouse from note's line [from] to its line [to], and lets go.
Future<void> _selects(
  WidgetTester tester, {
  required int from,
  required int to,
}) => dragWords(
  tester,
  reviewCode,
  text: NestedCode.noteLine(from),
  word: 'noted',
  toText: NestedCode.noteLine(to),
  toWord: 'noted',
);

/// The colours straight down note's lines [from] to [to], in their indent.
Future<Set<Color>> _downIndent(
  WidgetTester tester, {
  required int from,
  required int to,
}) => groundsDown(
  tester,
  x: tester.getRect(codeTextOf(NestedCode.noteLine(from))).left + 4,
  from: tester.getRect(codeLine(NestedCode.noteLine(from))).top,
  to: tester.getRect(codeLine(NestedCode.noteLine(to))).bottom,
);

/// The colours straight down the bar beside the change in front of you, over the
/// blocks reading [first] to [last].
Future<Set<Color>> _downBar(WidgetTester tester, String first, String last) {
  final top = tester.getRect(pageBlock(first));
  const gutter = CodeGutter.page;
  return groundsDown(
    tester,
    x:
        top.left +
        (gutter.textStart - gutter.barPast - gutter.barWide / 2) * codeScale,
    from: top.top,
    to: tester.getRect(pageBlock(last)).bottom,
  );
}

/// The colours of a shape with no break over [ground]: one, which isn't it.
Matcher _oneOver(Color ground) => allOf(hasLength(1), isNot(contains(ground)));

void main() {
  readsSemantics();

  group('Given a Markdown page you read, scrolled to between two pixels,', () {
    testWidgets(
      'when it shows a code block on a screen at 100 %, '
      'then its lines stand on one box in each theme, with no line across it.',
      (tester) async {
        final colours = await _reads(
          tester,
          scale: 1,
          first: 'tar czf day.tgz data',
          last: 'rm day.tgz',
          past: 6,
        );

        expect(
          colours,
          _each(light: {Palette.light.surface}, dark: {Palette.dark.surface}),
        );
      },
    );

    testWidgets(
      'when it shows a code block on a screen at 110 %, '
      'then its lines stand on one box in each theme, with no line across it.',
      (tester) async {
        final colours = await _reads(
          tester,
          scale: 1.1,
          first: 'tar czf day.tgz data',
          last: 'rm day.tgz',
          past: 6,
        );

        expect(
          colours,
          _each(light: {Palette.light.surface}, dark: {Palette.dark.surface}),
        );
      },
    );

    testWidgets(
      'when it shows a code block on a screen at 125 %, '
      'then its lines stand on one box in each theme, with no line across it.',
      (tester) async {
        final colours = await _reads(
          tester,
          scale: 1.25,
          first: 'tar czf day.tgz data',
          last: 'rm day.tgz',
          past: 6,
        );

        expect(
          colours,
          _each(light: {Palette.light.surface}, dark: {Palette.dark.surface}),
        );
      },
    );

    testWidgets(
      'when it shows a table on a screen at 100 %, '
      'then its rows stand on one box in each theme, with no line at its edge.',
      (tester) async {
        final colours = await _reads(
          tester,
          scale: 1,
          first: 'Kept For',
          last: 'Daily A month',
          past: 6,
        );

        expect(
          colours,
          _each(light: {Palette.light.surface}, dark: {Palette.dark.surface}),
        );
      },
    );

    testWidgets(
      'when it shows a table on a screen at 110 %, '
      'then its rows stand on one box in each theme, with no line at its edge.',
      (tester) async {
        final colours = await _reads(
          tester,
          scale: 1.1,
          first: 'Kept For',
          last: 'Daily A month',
          past: 6,
        );

        expect(
          colours,
          _each(light: {Palette.light.surface}, dark: {Palette.dark.surface}),
        );
      },
    );

    testWidgets(
      'when it shows a table on a screen at 125 %, '
      'then its rows stand on one box in each theme, with no line at its edge.',
      (tester) async {
        final colours = await _reads(
          tester,
          scale: 1.25,
          first: 'Kept For',
          last: 'Daily A month',
          past: 6,
        );

        expect(
          colours,
          _each(light: {Palette.light.surface}, dark: {Palette.dark.surface}),
        );
      },
    );

    testWidgets('when it shows a quote of two paragraphs on a screen at 100 %, '
        'then one bar runs down both in each theme.', (tester) async {
      final colours = await _reads(
        tester,
        scale: 1,
        first: 'A restore signs you out.',
        last: 'Then sign in again.',
        past: 1,
      );

      expect(
        colours,
        _each(
          light: _oneOver(Palette.light.page),
          dark: _oneOver(Palette.dark.page),
        ),
      );
    });

    testWidgets('when it shows a quote of two paragraphs on a screen at 110 %, '
        'then one bar runs down both in each theme.', (tester) async {
      final colours = await _reads(
        tester,
        scale: 1.1,
        first: 'A restore signs you out.',
        last: 'Then sign in again.',
        past: 1,
      );

      expect(
        colours,
        _each(
          light: _oneOver(Palette.light.page),
          dark: _oneOver(Palette.dark.page),
        ),
      );
    });

    testWidgets('when it shows a quote of two paragraphs on a screen at 125 %, '
        'then one bar runs down both in each theme.', (tester) async {
      final colours = await _reads(
        tester,
        scale: 1.25,
        first: 'A restore signs you out.',
        last: 'Then sign in again.',
        past: 1,
      );

      expect(
        colours,
        _each(
          light: _oneOver(Palette.light.page),
          dark: _oneOver(Palette.dark.page),
        ),
      );
    });
  });

  group('Given a Markdown page you type in, scrolled to between two pixels,', () {
    testWidgets(
      'when Enter and a line are typed in its code block, on a screen at 100 %, '
      'then its lines stand on one box in each theme, with no line across it.',
      (tester) async {
        final colours = await _types(
          tester,
          '\nls data',
          written: _code,
          scale: 1,
          first: 'tar czf day.tgz data',
          last: 'rm day.tgz',
        );

        expect(
          colours,
          _each(light: {Palette.light.surface}, dark: {Palette.dark.surface}),
        );
      },
    );

    testWidgets(
      'when Enter and a line are typed in its code block, on a screen at 110 %, '
      'then its lines stand on one box in each theme, with no line across it.',
      (tester) async {
        final colours = await _types(
          tester,
          '\nls data',
          written: _code,
          scale: 1.1,
          first: 'tar czf day.tgz data',
          last: 'rm day.tgz',
        );

        expect(
          colours,
          _each(light: {Palette.light.surface}, dark: {Palette.dark.surface}),
        );
      },
    );

    testWidgets(
      'when Enter and a line are typed in its code block, on a screen at 125 %, '
      'then its lines stand on one box in each theme, with no line across it.',
      (tester) async {
        final colours = await _types(
          tester,
          '\nls data',
          written: _code,
          scale: 1.25,
          first: 'tar czf day.tgz data',
          last: 'rm day.tgz',
        );

        expect(
          colours,
          _each(light: {Palette.light.surface}, dark: {Palette.dark.surface}),
        );
      },
    );

    testWidgets(
      'when a cell of its table is typed in until it takes another line, on a screen at 100 %, '
      'then its rows stand on one box in each theme, with no line at its edge.',
      (tester) async {
        final colours = await _types(
          tester,
          _more,
          written: _table,
          scale: 1,
          first: 'Kept For',
          last: 'Daily A month$_more',
        );

        expect(
          colours,
          _each(light: {Palette.light.surface}, dark: {Palette.dark.surface}),
        );
      },
    );

    testWidgets(
      'when a cell of its table is typed in until it takes another line, on a screen at 110 %, '
      'then its rows stand on one box in each theme, with no line at its edge.',
      (tester) async {
        final colours = await _types(
          tester,
          _more,
          written: _table,
          scale: 1.1,
          first: 'Kept For',
          last: 'Daily A month$_more',
        );

        expect(
          colours,
          _each(light: {Palette.light.surface}, dark: {Palette.dark.surface}),
        );
      },
    );

    testWidgets(
      'when a cell of its table is typed in until it takes another line, on a screen at 125 %, '
      'then its rows stand on one box in each theme, with no line at its edge.',
      (tester) async {
        final colours = await _types(
          tester,
          _more,
          written: _table,
          scale: 1.25,
          first: 'Kept For',
          last: 'Daily A month$_more',
        );

        expect(
          colours,
          _each(light: {Palette.light.surface}, dark: {Palette.dark.surface}),
        );
      },
    );
  });

  group(
    "Given a note on a review's lines 42 to 43, scrolled to between two pixels,",
    () {
      late FakeBackend backend;

      setUp(() => backend = noteBackend());

      testWidgets('when the pointer rests on its card, on a screen at 100 %, '
          'then one ring runs down both lines in each theme.', (tester) async {
        await _open(tester, backend, name: 'picker.dart', scale: 1);
        final mouse = await mouseIn(tester);

        await mouse.moveTo(tester.getCenter(n1Card));
        final colours = await _inThemes(tester, () => _downRing(tester));

        expect(
          colours,
          _each(
            light: _oneOver(CodeInks.light.added),
            dark: _oneOver(CodeInks.dark.added),
          ),
        );
      });

      testWidgets('when the pointer rests on its card, on a screen at 110 %, '
          'then one ring runs down both lines in each theme.', (tester) async {
        await _open(tester, backend, name: 'picker.dart', scale: 1.1);
        final mouse = await mouseIn(tester);

        await mouse.moveTo(tester.getCenter(n1Card));
        final colours = await _inThemes(tester, () => _downRing(tester));

        expect(
          colours,
          _each(
            light: _oneOver(CodeInks.light.added),
            dark: _oneOver(CodeInks.dark.added),
          ),
        );
      });

      testWidgets('when the pointer rests on its card, on a screen at 125 %, '
          'then one ring runs down both lines in each theme.', (tester) async {
        await _open(tester, backend, name: 'picker.dart', scale: 1.25);
        final mouse = await mouseIn(tester);

        await mouse.moveTo(tester.getCenter(n1Card));
        final colours = await _inThemes(tester, () => _downRing(tester));

        expect(
          colours,
          _each(
            light: _oneOver(CodeInks.light.added),
            dark: _oneOver(CodeInks.dark.added),
          ),
        );
      });
    },
  );

  group(
    "Given a review of a function in a function in a class's method, scrolled to between two pixels,",
    () {
      late FakeBackend backend;

      setUp(() => backend = NestedCode.reviewBackend());

      testWidgets(
        'when a click puts the cursor in the inner one, on a screen at 100 %, '
        'then its guide runs down its lines in one in each theme.',
        (tester) async {
          await _open(tester, backend, name: 'picker.dart', scale: 1);

          await clickWord(tester, reviewCode, NestedCode.noteLine(10), 'noted');
          final colours = await _inThemes(
            tester,
            () => _downGuide(tester, from: 12, to: 20),
          );

          expect(
            colours,
            _each(
              light: _oneOver(CodeInks.light.added),
              dark: _oneOver(CodeInks.dark.added),
            ),
          );
        },
      );

      testWidgets(
        'when a click puts the cursor in the inner one, on a screen at 110 %, '
        'then its guide runs down its lines in one in each theme.',
        (tester) async {
          await _open(tester, backend, name: 'picker.dart', scale: 1.1);

          await clickWord(tester, reviewCode, NestedCode.noteLine(10), 'noted');
          final colours = await _inThemes(
            tester,
            () => _downGuide(tester, from: 12, to: 20),
          );

          expect(
            colours,
            _each(
              light: _oneOver(CodeInks.light.added),
              dark: _oneOver(CodeInks.dark.added),
            ),
          );
        },
      );

      testWidgets(
        'when a click puts the cursor in the inner one, on a screen at 125 %, '
        'then its guide runs down its lines in one in each theme.',
        (tester) async {
          await _open(tester, backend, name: 'picker.dart', scale: 1.25);

          await clickWord(tester, reviewCode, NestedCode.noteLine(10), 'noted');
          final colours = await _inThemes(
            tester,
            () => _downGuide(tester, from: 12, to: 20),
          );

          expect(
            colours,
            _each(
              light: _oneOver(CodeInks.light.added),
              dark: _oneOver(CodeInks.dark.added),
            ),
          );
        },
      );

      testWidgets(
        'when a drag selects ten of its lines, on a screen at 100 %, '
        "then what's selected is one shape, with no line across it, in either theme.",
        (tester) async {
          await _open(tester, backend, name: 'picker.dart', scale: 1);

          await _selects(tester, from: 7, to: 17);
          final colours = await _inThemes(
            tester,
            () => _downIndent(tester, from: 8, to: 16),
          );

          expect(
            colours,
            _each(
              light: {CodeInks.light.selection},
              dark: {CodeInks.dark.selection},
            ),
          );
        },
      );

      testWidgets(
        'when a drag selects ten of its lines, on a screen at 110 %, '
        "then what's selected is one shape, with no line across it, in either theme.",
        (tester) async {
          await _open(tester, backend, name: 'picker.dart', scale: 1.1);

          await _selects(tester, from: 7, to: 17);
          final colours = await _inThemes(
            tester,
            () => _downIndent(tester, from: 8, to: 16),
          );

          expect(
            colours,
            _each(
              light: {CodeInks.light.selection},
              dark: {CodeInks.dark.selection},
            ),
          );
        },
      );

      testWidgets(
        'when a drag selects ten of its lines, on a screen at 125 %, '
        "then what's selected is one shape, with no line across it, in either theme.",
        (tester) async {
          await _open(tester, backend, name: 'picker.dart', scale: 1.25);

          await _selects(tester, from: 7, to: 17);
          final colours = await _inThemes(
            tester,
            () => _downIndent(tester, from: 8, to: 16),
          );

          expect(
            colours,
            _each(
              light: {CodeInks.light.selection},
              dark: {CodeInks.dark.selection},
            ),
          );
        },
      );
    },
  );

  group(
    'Given a page whose paragraph and list one change rewrites, scrolled to between two pixels,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = markdownReview((
          path: 'docs/backups.md',
          from: null,
          was: '# Backups\n\nEvery day.\n\n- One\n- Two\n\n${berthsTo(30)}\n',
          now:
              '# Backups\n\nEvery hour.\n\n- One copy\n- Two copies\n\n${berthsTo(30)}\n',
        )),
      );

      testWidgets(
        'when the change stands in front of you, on a screen at 100 %, '
        'then its bar runs down its blocks in one in each theme.',
        (tester) async {
          await _open(tester, backend, name: 'backups.md', scale: 1);

          final colours = await _inThemes(
            tester,
            () => _downBar(tester, 'Every hour.', 'Two copies'),
          );

          expect(
            colours,
            _each(
              light: _oneOver(CodeInks.light.ground),
              dark: _oneOver(CodeInks.dark.ground),
            ),
          );
        },
      );

      testWidgets(
        'when the change stands in front of you, on a screen at 110 %, '
        'then its bar runs down its blocks in one in each theme.',
        (tester) async {
          await _open(tester, backend, name: 'backups.md', scale: 1.1);

          final colours = await _inThemes(
            tester,
            () => _downBar(tester, 'Every hour.', 'Two copies'),
          );

          expect(
            colours,
            _each(
              light: _oneOver(CodeInks.light.ground),
              dark: _oneOver(CodeInks.dark.ground),
            ),
          );
        },
      );

      testWidgets(
        'when the change stands in front of you, on a screen at 125 %, '
        'then its bar runs down its blocks in one in each theme.',
        (tester) async {
          await _open(tester, backend, name: 'backups.md', scale: 1.25);

          final colours = await _inThemes(
            tester,
            () => _downBar(tester, 'Every hour.', 'Two copies'),
          );

          expect(
            colours,
            _each(
              light: _oneOver(CodeInks.light.ground),
              dark: _oneOver(CodeInks.dark.ground),
            ),
          );
        },
      );
    },
  );
}
