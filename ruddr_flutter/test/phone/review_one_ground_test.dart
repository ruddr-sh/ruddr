import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/markdown_review.dart';
import '../support/phone.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/row_grounds.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// What changed together stands on one ground on the phone too (A802), its page's
// blocks and its code's lines, at any size of its text, as the desktop's test
// holds it: read on a screen of 2.625 pixels a point, a Pixel's.

/// docs/backups.md, new: a list, and a paragraph after it, thirty times over.
final _text = [
  '# Backups',
  for (var at = 1; at <= 30; at++) ...['', '- Copy $at', '', 'For $at days.'],
].join('\n');

/// Opens [backend]'s review on the phone, on its file [name], in [theme], its
/// text at [text] of its size.
Future<void> _open(
  WidgetTester tester,
  FakeBackend backend,
  String name, {
  required Brightness theme,
  required double text,
}) async {
  setSystemBrightness(tester, theme);
  setTextScale(tester, text);
  await openReviewOnPhone(tester, backend);
  await openOnPhone(tester, name);
  tester.view
    ..physicalSize = phoneDrawing * 2.625
    ..devicePixelRatio = 2.625;
  await tester.pump();
}

/// Scrolls the code to each of [stops] in turn, and reads the colours down it
/// there, near its right edge, past every row's words.
Future<Set<Color>> _scrolledTo(WidgetTester tester, List<double> stops) async {
  final view = tester.getRect(phoneCode);
  final colours = <Color>{};
  for (final stop in stops) {
    codeScrollIn(tester, phoneCode).jumpTo(stop);
    await tester.pump();
    colours.addAll(
      await groundsDown(
        tester,
        x: view.right - 30,
        from: view.top + 150,
        to: view.bottom - 150,
      ),
    );
  }
  return colours;
}

void main() {
  readsSemantics();

  group('Given a Markdown file new to a review on the phone, read as its page,', () {
    late FakeBackend backend;

    setUp(
      () => backend = markdownReview((
        path: 'docs/backups.md',
        from: null,
        was: null,
        now: _text,
      ), onGitHub: const []),
    );

    testWidgets(
      'when its blocks scroll to between two of the pixels, '
      'then they stand on the one green of what came, with no line across it.',
      (tester) async {
        await _open(
          tester,
          backend,
          'backups.md',
          theme: Brightness.light,
          text: 1,
        );

        final colours = await _scrolledTo(tester, [300.2, 341.5, 382.7]);

        expect(colours, {CodeInks.light.added});
      },
    );

    testWidgets(
      'when its blocks scroll to between two of the pixels, the text at 110 %, '
      'then they stand on the one green of what came, with no line across it.',
      (tester) async {
        await _open(
          tester,
          backend,
          'backups.md',
          theme: Brightness.light,
          text: 1.1,
        );

        final colours = await _scrolledTo(tester, [300.2, 341.5, 382.7]);

        expect(colours, {CodeInks.light.added});
      },
    );

    testWidgets(
      'when its blocks scroll to between two of the pixels, the text at 125 % in the dark theme, '
      'then they stand on the one green of what came, with no line across it.',
      (tester) async {
        await _open(
          tester,
          backend,
          'backups.md',
          theme: Brightness.dark,
          text: 1.25,
        );

        final colours = await _scrolledTo(tester, [300.2, 341.5, 382.7]);

        expect(colours, {CodeInks.dark.added});
      },
    );
  });

  group('Given a file of sixty new lines in a review on the phone,', () {
    late FakeBackend backend;

    setUp(
      () => backend = stagedReview(
        [
          addedFile('lib/keep.dart', 'k1', [
            for (var at = 1; at <= 60; at++) 'hold($at);',
          ], by: ReviewPage.second),
        ],
        commits: [
          stagesCommit(ReviewPage.second, 'feat: Keep the tide', ['k1']),
        ],
      ),
    );

    testWidgets(
      'when its lines scroll to between two of the pixels, '
      'then they stand on the one green of what came, with no line across it.',
      (tester) async {
        await _open(
          tester,
          backend,
          'keep.dart',
          theme: Brightness.light,
          text: 1,
        );

        final colours = await _scrolledTo(tester, [120.2, 141.5, 162.7]);

        expect(colours, {CodeInks.light.added});
      },
    );

    testWidgets(
      'when its lines scroll to between two of the pixels, the text at 110 %, '
      'then they stand on the one green of what came, with no line across it.',
      (tester) async {
        await _open(
          tester,
          backend,
          'keep.dart',
          theme: Brightness.light,
          text: 1.1,
        );

        final colours = await _scrolledTo(tester, [120.2, 141.5, 162.7]);

        expect(colours, {CodeInks.light.added});
      },
    );

    testWidgets(
      'when its lines scroll to between two of the pixels, the text at 125 % in the dark theme, '
      'then they stand on the one green of what came, with no line across it.',
      (tester) async {
        await _open(
          tester,
          backend,
          'keep.dart',
          theme: Brightness.dark,
          text: 1.25,
        );

        final colours = await _scrolledTo(tester, [120.2, 141.5, 162.7]);

        expect(colours, {CodeInks.dark.added});
      },
    );
  });
}
