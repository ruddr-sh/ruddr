import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/phone_shell.dart' show PhoneShell;
import 'package:ruddr_flutter/src/shell/review_code.dart' show CodeGutter;
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../shell/review_notes_test.dart' show line42, line43, noteBackend;
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart';
import '../support/read_page.dart';
import '../support/reviews.dart';
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/row_grounds.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'code_hold_test.dart' show dragOnTo, holdOn;

// Whatever runs over several rows is drawn once on the phone too (A803), as the
// desktop's test holds it: a code block's and a table's box, a quote's bar, the bar
// beside the lines of a thread, and the ring of those a finger takes for a note. Read
// on a screen of 2.625 pixels a point, a Pixel's, scrolled to between two of them, in
// the light theme and in the dark one.

/// A page holding a code block, a table and a quote of two paragraphs, among
/// berths enough to scroll.
final _page =
    '''
${berthsTo(3)}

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

/// Puts the phone on a screen of 2.625 pixels a point.
Future<void> _onPixels(WidgetTester tester) async {
  tester.view
    ..physicalSize = phoneDrawing * 2.625
    ..devicePixelRatio = 2.625;
  await tester.pump();
}

/// What [read] reads in each theme.
Future<Map<Brightness, Set<Color>>> _inBoth(
  Future<Set<Color>> Function(Brightness theme) read,
) async => {for (final theme in Brightness.values) theme: await read(theme)};

/// The colours of a shape that is [light] or [dark] alone.
Map<Brightness, Object> _each({required Object light, required Object dark}) =>
    {Brightness.light: light, Brightness.dark: dark};

/// The colours straight down [_page] in each theme, the phone's text at [text] of its
/// size, scrolled to between two of its pixels, from the block reading [first] to the
/// one reading [last], [past] points in from their words' edge.
Future<Map<Brightness, Set<Color>>> _reads(
  WidgetTester tester, {
  required double text,
  required String first,
  required String last,
  required double past,
}) => _inBoth((theme) async {
  await tester.pumpWidget(const SizedBox.shrink());
  setTextScale(tester, text);
  await readPage(
    tester,
    _page,
    width: phoneDrawing.width,
    height: phoneDrawing.height,
    theme: theme,
  );
  await _onPixels(tester);
  scrollRead(tester, 20.2);
  await tester.pump();
  return _downBlocks(tester, first, last, past: past);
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

/// Opens [backend]'s review on its picker, the phone's text at [text] of its size,
/// scrolled to between two pixels.
Future<void> _open(
  WidgetTester tester,
  FakeBackend backend, {
  required double text,
}) async {
  setTextScale(tester, text);
  await openReviewOnPhone(tester, backend);
  await openOnPhone(tester, 'picker.dart');
  await _onPixels(tester);
  final scroll = codeScrollIn(tester, phoneCode);
  scroll.jumpTo(scroll.pixels + .2);
  await tester.pump();
}

/// The colours straight down the picker's lines 42 to 43 in each theme, [at] of its
/// gutter's own pixels in, the phone's text at [text] of its size.
Future<Map<Brightness, Set<Color>>> _downLines(
  WidgetTester tester, {
  required double text,
  required double Function(CodeGutter gutter) at,
}) => _inBoth((theme) async {
  setSystemBrightness(tester, theme);
  await letPageSettle(tester);
  final first = tester.getRect(phoneLine(line42.trimLeft()));
  return groundsDown(
    tester,
    x: first.left + at(CodeGutter.phone.grownBy(text)) * PhoneShell.zoom,
    from: first.top,
    to: tester.getRect(phoneLine(line43.trimLeft())).bottom,
  );
});

/// The middle of the bar at the gutter, and the ring at the edge of its numbers, just
/// inside its outer side, which no digit reaches.
double _bar(CodeGutter gutter) =>
    gutter.textStart - gutter.barPast - gutter.barWide / 2;
double _ring(CodeGutter gutter) =>
    gutter.boxFrom + gutter.box + gutter.number - .5;

/// The colours of a shape with no break over [ground]: one, which isn't it.
Matcher _oneOver(Color ground) => allOf(hasLength(1), isNot(contains(ground)));

void main() {
  readsSemantics();

  group('Given a Markdown page you read on the phone,', () {
    testWidgets(
      'when it shows a code block, the text at 100 %, '
      'then its lines stand on one box in each theme, with no line across it.',
      (tester) async {
        final colours = await _reads(
          tester,
          text: 1,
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
      'when it shows a code block, the text at 110 %, '
      'then its lines stand on one box in each theme, with no line across it.',
      (tester) async {
        final colours = await _reads(
          tester,
          text: 1.1,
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
      'when it shows a code block, the text at 125 %, '
      'then its lines stand on one box in each theme, with no line across it.',
      (tester) async {
        final colours = await _reads(
          tester,
          text: 1.25,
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
      'when it shows a table, the text at 100 %, '
      'then its rows stand on one box in each theme, with no line at its edge.',
      (tester) async {
        final colours = await _reads(
          tester,
          text: 1,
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
      'when it shows a table, the text at 110 %, '
      'then its rows stand on one box in each theme, with no line at its edge.',
      (tester) async {
        final colours = await _reads(
          tester,
          text: 1.1,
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
      'when it shows a table, the text at 125 %, '
      'then its rows stand on one box in each theme, with no line at its edge.',
      (tester) async {
        final colours = await _reads(
          tester,
          text: 1.25,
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

    testWidgets('when it shows a quote of two paragraphs, the text at 100 %, '
        'then one bar runs down both in each theme.', (tester) async {
      final colours = await _reads(
        tester,
        text: 1,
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

    testWidgets('when it shows a quote of two paragraphs, the text at 110 %, '
        'then one bar runs down both in each theme.', (tester) async {
      final colours = await _reads(
        tester,
        text: 1.1,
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

    testWidgets('when it shows a quote of two paragraphs, the text at 125 %, '
        'then one bar runs down both in each theme.', (tester) async {
      final colours = await _reads(
        tester,
        text: 1.25,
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

  group("Given your note on a review's lines 42 to 43, on the phone,", () {
    late FakeBackend backend;

    setUp(() => backend = noteBackend());

    testWidgets('when their file shows, the text at 100 %, '
        'then one bar runs down both lines at the gutter in each theme.', (
      tester,
    ) async {
      await _open(tester, backend, text: 1);

      final colours = await _downLines(tester, text: 1, at: _bar);

      expect(
        colours,
        _each(
          light: _oneOver(CodeInks.light.added),
          dark: _oneOver(CodeInks.dark.added),
        ),
      );
    });

    testWidgets('when their file shows, the text at 110 %, '
        'then one bar runs down both lines at the gutter in each theme.', (
      tester,
    ) async {
      await _open(tester, backend, text: 1.1);

      final colours = await _downLines(tester, text: 1.1, at: _bar);

      expect(
        colours,
        _each(
          light: _oneOver(CodeInks.light.added),
          dark: _oneOver(CodeInks.dark.added),
        ),
      );
    });

    testWidgets('when their file shows, the text at 125 %, '
        'then one bar runs down both lines at the gutter in each theme.', (
      tester,
    ) async {
      await _open(tester, backend, text: 1.25);

      final colours = await _downLines(tester, text: 1.25, at: _bar);

      expect(
        colours,
        _each(
          light: _oneOver(CodeInks.light.added),
          dark: _oneOver(CodeInks.dark.added),
        ),
      );
    });
  });

  group('Given a review with no note, on the phone,', () {
    late FakeBackend backend;

    setUp(() => backend = ReviewPage.backend());

    testWidgets(
      'when a finger held on line 42 is dragged on to line 43, the text at 100 %, '
      'then one ring runs down both lines at the gutter in each theme.',
      (tester) async {
        await _open(tester, backend, text: 1);

        final finger = await holdOn(tester, phoneText(line42.trimLeft()));
        await dragOnTo(tester, finger, phoneText(line43.trimLeft()));
        final colours = await _downLines(tester, text: 1, at: _ring);

        expect(
          colours,
          _each(light: {Palette.light.kind3}, dark: {Palette.dark.kind3}),
        );
      },
    );

    testWidgets(
      'when a finger held on line 42 is dragged on to line 43, the text at 110 %, '
      'then one ring runs down both lines at the gutter in each theme.',
      (tester) async {
        await _open(tester, backend, text: 1.1);

        final finger = await holdOn(tester, phoneText(line42.trimLeft()));
        await dragOnTo(tester, finger, phoneText(line43.trimLeft()));
        final colours = await _downLines(tester, text: 1.1, at: _ring);

        expect(
          colours,
          _each(light: {Palette.light.kind3}, dark: {Palette.dark.kind3}),
        );
      },
    );

    testWidgets(
      'when a finger held on line 42 is dragged on to line 43, the text at 125 %, '
      'then one ring runs down both lines at the gutter in each theme.',
      (tester) async {
        await _open(tester, backend, text: 1.25);

        final finger = await holdOn(tester, phoneText(line42.trimLeft()));
        await dragOnTo(tester, finger, phoneText(line43.trimLeft()));
        final colours = await _downLines(tester, text: 1.25, at: _ring);

        expect(
          colours,
          _each(light: {Palette.light.kind3}, dark: {Palette.dark.kind3}),
        );
      },
    );
  });
}
