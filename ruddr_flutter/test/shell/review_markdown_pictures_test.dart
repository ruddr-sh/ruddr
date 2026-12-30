import 'dart:async';
import 'dart:convert' show utf8;
import 'dart:typed_data';
import 'dart:ui' show Color, Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/widgets/coming_picture.dart'
    show ComingPicture;

import '../support/diagrams.dart' show drawnDiagrams;
import '../support/gone.dart';
import '../support/markdown_review.dart';
import '../support/pages.dart';
import '../support/pictured_fixtures.dart' show decodePictures;
import '../support/pixels.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import '../support/selection.dart' show wordsRectIn;
import '../support/semantics.dart';

// The pictures of a Markdown file's page in a review (A706; review.md, *A
// Markdown file reads as its page*): one of the repository is drawn, the old over
// the new where it changed, or, among words, before it (A764); one on the web says
// its address. The phone's are in
// test/phone/review_markdown_pictures_test.dart.

const _pier = 'img/pier.png';

/// docs/backups.md, whose line 3, new, is [markdown].
MarkdownText _with(String markdown) => (
  path: BackupsPage.path,
  from: null,
  was: '# Backups\n',
  now: '# Backups\n\n$markdown\n',
);

/// docs/backups.md, a picture named The pier on its line 3 in both, and its last
/// line changed.
const MarkdownText _around = (
  path: BackupsPage.path,
  from: null,
  was: '# Backups\n\n![The pier](img/pier.png)\n\nKept a week.\n',
  now: '# Backups\n\n![The pier](img/pier.png)\n\nKept a month.\n',
);

/// docs/backups.md, whose line 3 is the words The deployment screen at one end,
/// and a picture they name at the other.
const _prose = '# Backups\n\nThe deployment screen\n';
const _shot = '# Backups\n\n![The deployment screen](img/pier.png)\n';

/// A commit after the review's third.
const _fourth = 'e4e4e4e4e4e4e4e4e4e4e4e4e4e4e4e4e4e4e4e4';

/// docs/backups.md, new, of ten pictures, img/1.png and on, ten paragraphs under
/// each.
final MarkdownText _tenPictures = (
  path: BackupsPage.path,
  from: null,
  was: null,
  now:
      '${[for (var n = 1; n <= 10; n++) '![Pier $n](img/$n.png)\n\n${_copies(10 * n - 9, 10 * n)}'].join('\n\n')}\n',
);

/// A picture of 4 MB, the [n]th's.
Uint8List _large(int n) =>
    Uint8List(4 << 20)
      ..setAll(0, _painted(200, 100, Color(0xff000000 + n * 0x101010)));

/// Has [backend] give [bytes] as img/[n].png at the review's head.
void _give(FakeBackend backend, int n, Uint8List bytes) =>
    backend.reviewPicturesGiven[('img/$n.png', ReviewPage.second)] = pictureAt(
      'img/$n.png',
      'pier $n',
      bytes,
    );

/// Has [backend] give img/1.png, of 4 MB, and points to its bytes alone.
WeakReference<Uint8List> _givesFirst(FakeBackend backend) {
  final bytes = _large(1);
  _give(backend, 1, bytes);
  return WeakReference(bytes);
}

/// The paragraphs numbered [from] to [to], a blank line between each two.
String _copies(int from, int to) =>
    [for (var n = from; n <= to; n++) copyStays(n)].join('\n\n');

/// Each picture the page draws.
Finder get _picturesDrawn => inReviewCode(find.byType(ComingPicture));

/// How many times the page says The deployment screen in words.
int _named() => inReviewCode(
  find.textContaining('The deployment screen', findRichText: true),
).evaluate().length;

/// The bytes of a picture [width] by [height] pixels, all of [color].
Uint8List _painted(int width, int height, Color color) => (Pixels(
  width,
  height,
)..fill(Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()), color)).png;

void main() {
  readsSemantics();

  final blue = _painted(200, 100, const Color(0xff2050a0));
  final red = _painted(120, 90, const Color(0xffa03020));

  group(
    "Given kestrel's review given the window, docs/backups.md with a picture named The pier, twice as wide as tall, alone on its line 3, new,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = markdownReview(_with('![The pier]($_pier)'))
          ..reviewPicturesGiven[(_pier, ReviewPage.second)] = pictureAt(
            _pier,
            'blue',
            blue,
          ),
      );

      testWidgets('when the file is opened, '
          'then the picture is drawn in its shape, and its name is not.', (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);

        await openReviewExpanded(tester);

        final Rect(:width, :height) = pictureOnPage(tester, blue);
        expect(
          (
            shape: (width / height).toStringAsFixed(1),
            name: inReviewCode(
              find.textContaining('The pier', findRichText: true),
            ).evaluate().length,
          ),
          (shape: '2.0', name: 0),
        );
      });

      testWidgets(
        'when the file is opened, '
        "then the picture is asked for as the review's head has it, and not at its base.",
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);

          await openReviewExpanded(tester);

          expect(backend.reviewPicturesAsked, ['$_pier ${ReviewPage.second}']);
        },
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/backups.md with a picture alone on its line 3, wider than its page and four times as wide as tall, "
    'when the file is opened, '
    'then the picture ends inside the code, in its shape.',
    (tester) async {
      final wide = _painted(1600, 400, const Color(0xff2050a0));
      final backend = markdownReview(_with('![The pier]($_pier)'))
        ..reviewPicturesGiven[(_pier, ReviewPage.second)] = pictureAt(
          _pier,
          'wide',
          wide,
        );
      await startWithReview(tester, backend, size: wideWindow);

      await openReviewExpanded(tester);

      final drawn = pictureOnPage(tester, wide);
      expect(
        (
          inside: drawn.right <= tester.getRect(reviewCode).right,
          shape: (drawn.width / drawn.height).toStringAsFixed(1),
        ),
        (inside: true, shape: '4.0'),
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, the picture on line 3 of docs/backups.md now another file's, its name the same, "
    'when the file is opened, '
    'then the old picture stands over the new one.',
    (tester) async {
      final backend =
          markdownReview((
              path: BackupsPage.path,
              from: null,
              was: '# Backups\n\n![The pier](img/old.png)\n',
              now: '# Backups\n\n![The pier]($_pier)\n',
            ))
            ..reviewPicturesGiven[('img/old.png', ReviewPage.base)] = pictureAt(
              'img/old.png',
              'red',
              red,
            )
            ..reviewPicturesGiven[(_pier, ReviewPage.second)] = pictureAt(
              _pier,
              'blue',
              blue,
            );
      await startWithReview(tester, backend, size: wideWindow);

      await openReviewExpanded(tester);

      expect(
        pictureOnPage(tester, red).bottom,
        lessThanOrEqualTo(pictureOnPage(tester, blue).top),
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, the picture on line 3 of docs/backups.md moved to another path, its name the same, "
    'when the file is opened, '
    'then the path it left and the one it has are written.',
    (tester) async {
      final backend =
          markdownReview((
              path: BackupsPage.path,
              from: null,
              was: '# Backups\n\n![The pier](img/old.png)\n',
              now: '# Backups\n\n![The pier]($_pier)\n',
            ))
            ..reviewPicturesGiven[('img/old.png', ReviewPage.base)] = pictureAt(
              'img/old.png',
              'blue',
              blue,
            )
            ..reviewPicturesGiven[(_pier, ReviewPage.second)] = pictureAt(
              _pier,
              'blue',
              blue,
            );
      await startWithReview(tester, backend, size: wideWindow);

      await openReviewExpanded(tester);

      expect(
        [
          for (final path in ['img/old.png', _pier])
            inReviewCode(
              find.textContaining(path, findRichText: true),
            ).evaluate().length,
        ],
        [1, 1],
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, a line of docs/backups.md under its picture changed, and the picture's own file changed too, "
    'when the file is opened, '
    'then the old picture stands over the new one.',
    (tester) async {
      final backend = markdownReview(_around)
        ..reviewPicturesGiven[(_pier, ReviewPage.base)] = pictureAt(
          _pier,
          'red',
          red,
        )
        ..reviewPicturesGiven[(_pier, ReviewPage.second)] = pictureAt(
          _pier,
          'blue',
          blue,
        );
      await startWithReview(tester, backend, size: wideWindow);

      await openReviewExpanded(tester);

      expect(
        pictureOnPage(tester, red).bottom,
        lessThanOrEqualTo(pictureOnPage(tester, blue).top),
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, a line of docs/backups.md under its picture changed, the picture's own file as it was, "
    'when the file is opened, '
    'then the picture stands once.',
    (tester) async {
      final backend = markdownReview(_around)
        ..reviewPicturesGiven[(_pier, ReviewPage.base)] = pictureAt(
          _pier,
          'blue',
          blue,
        )
        ..reviewPicturesGiven[(_pier, ReviewPage.second)] = pictureAt(
          _pier,
          'blue',
          blue,
        );
      await startWithReview(tester, backend, size: wideWindow);

      await openReviewExpanded(tester);

      expect(picturesOnPage(blue), 1);
    },
  );

  testWidgets(
    "Given kestrel's review given the window, a picture named The pier on the web alone on line 3 of docs/backups.md, "
    'when the file is opened, '
    'then its address stands there, and no picture is asked for.',
    (tester) async {
      final backend = markdownReview(
        _with('![The pier](https://example.com/pier.png)'),
      );
      await startWithReview(tester, backend, size: wideWindow);

      await openReviewExpanded(tester);

      expect(
        (
          address: pageBlock('https://example.com/pier.png').evaluate().length,
          asked: backend.reviewPicturesAsked.join(' / '),
        ),
        (address: 1, asked: ''),
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, a picture named The pier alone on line 3 of docs/backups.md, at //example.com/pier.png, on the web too, "
    'when the file is opened, '
    'then its address stands there, and no picture is asked for.',
    (tester) async {
      final backend = markdownReview(
        _with('![The pier](//example.com/pier.png)'),
      );
      await startWithReview(tester, backend, size: wideWindow);

      await openReviewExpanded(tester);

      expect(
        (
          address: pageBlock('//example.com/pier.png').evaluate().length,
          asked: backend.reviewPicturesAsked.join(' / '),
        ),
        (address: 1, asked: ''),
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, a picture named The pier alone on line 3 of docs/backups.md, too large for the server to give, "
    'when the file is opened and the name is clicked, '
    "then the picture's file is looked for at the review's head, as a link's.",
    (tester) async {
      final backend = markdownReview(_with('![The pier]($_pier)'))
        ..reviewPicturesGiven[(_pier, ReviewPage.second)] = pictureAt(
          _pier,
          'large',
          null,
        );
      await startWithReview(tester, backend, size: wideWindow);
      await openReviewExpanded(tester);

      await tapOnPage(tester, 'The pier');
      await letPageSettle(tester);

      expect(backend.reviewLinksAsked, [
        '${BackupsPage.path} $_pier ${ReviewPage.second}',
      ]);
    },
  );

  testWidgets(
    "Given kestrel's review given the window, a picture named The pier alone on line 3 of docs/backups.md, whose file isn't in the repository, "
    'when the file is opened, '
    'then its name stands there.',
    (tester) async {
      await startWithReview(
        tester,
        markdownReview(_with('![The pier]($_pier)')),
        size: wideWindow,
      );

      await openReviewExpanded(tester);

      expect(
        inReviewCode(
          find.textContaining('The pier', findRichText: true),
        ).evaluate().length,
        1,
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, an SVG named Tides alone on line 3 of docs/backups.md, "
    'when the file is opened, '
    'then it is drawn, twice as wide as tall, and its name is not.',
    (tester) async {
      final backend = markdownReview(_with('![Tides](img/tides.svg)'))
        ..reviewPicturesGiven[('img/tides.svg', ReviewPage.second)] = pictureAt(
          'img/tides.svg',
          'tides',
          utf8.encode(
            '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 100">'
            '<rect width="200" height="100" fill="#2050a0"/></svg>',
          ),
        );
      await startWithReview(tester, backend, size: wideWindow);

      await openReviewExpanded(tester);

      final Rect(:width, :height) = tester.getRect(_picturesDrawn);
      expect(
        (
          shape: (width / height).toStringAsFixed(1),
          name: inReviewCode(
            find.textContaining('Tides', findRichText: true),
          ).evaluate().length,
        ),
        (shape: '2.0', name: 0),
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, line 3 of docs/backups.md of words round a picture, another picture before, "
    'when the file is opened, '
    'then the old picture stands before the new one, between the words, neither address written.',
    (tester) async {
      final backend =
          markdownReview((
              path: BackupsPage.path,
              from: null,
              was: '# Backups\n\nMoor at ![the pier](img/old.png) first.\n',
              now: '# Backups\n\nMoor at ![the pier](img/pier.png) first.\n',
            ))
            ..reviewPicturesGiven[('img/old.png', ReviewPage.base)] = pictureAt(
              'img/old.png',
              'red',
              red,
            )
            ..reviewPicturesGiven[(_pier, ReviewPage.second)] = pictureAt(
              _pier,
              'blue',
              blue,
            );
      await startWithReview(tester, backend, size: wideWindow);

      await openReviewExpanded(tester);

      expect(
        pictureOnPage(tester, red).right,
        lessThan(pictureOnPage(tester, blue).left),
      );
      expect(
        inReviewCode(find.textContaining('.png', findRichText: true)),
        findsNothing,
      );
    },
  );

  group(
    "Given kestrel's review, line 3 of docs/backups.md of words round a picture named the pier, which was named the quay,",
    () {
      const MarkdownText renamed = (
        path: BackupsPage.path,
        from: null,
        was:
            '# Backups\n\nMoor at ![the quay]($_pier) before the tide turns.\n',
        now:
            '# Backups\n\nMoor at ![the pier]($_pier) before the tide turns.\n',
      );

      Finder says(String word) =>
          inReviewCode(find.textContaining(word, findRichText: true));

      testWidgets('when the file is opened, '
          'then the picture is drawn once, after both its names.', (
        tester,
      ) async {
        final backend = markdownReview(renamed)
          ..reviewPicturesGiven[(_pier, ReviewPage.second)] = pictureAt(
            _pier,
            'blue',
            blue,
          );
        await startWithReview(tester, backend, size: wideWindow);

        await openReviewExpanded(tester);

        final line = says('quay');
        expect(
          (
            drawn: picturesOnPage(blue),
            pier: says('pier').evaluate().length,
            after:
                pictureOnPage(tester, blue).left >
                wordsRectIn(tester, line, 'pier').right,
          ),
          (drawn: 1, pier: 1, after: true),
        );
      });

      testWidgets('when the file is opened with the change marked, '
          'then the picture is drawn once, and neither name is written.', (
        tester,
      ) async {
        final backend = markdownReview(renamed, marked: {'m1'})
          ..reviewPicturesGiven[(_pier, ReviewPage.second)] = pictureAt(
            _pier,
            'blue',
            blue,
          );
        await startWithReview(tester, backend, size: wideWindow);

        await openReviewExpanded(tester);

        expect(
          (
            drawn: picturesOnPage(blue),
            quay: says('quay').evaluate().length,
            pier: says('pier').evaluate().length,
          ),
          (drawn: 1, quay: 0, pier: 0),
        );
      });
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/backups.md of a Mermaid block that stands and one whose last line changed, "
    'when the file is opened and Whole file clicked, '
    'then the one that stands is a drawing, and the other its lines, the last with its old word and its new.',
    (tester) async {
      String blocks(String end) =>
          '```mermaid\nflowchart LR\n  disk --> copy\n```\n\n'
          'Then:\n\n'
          '```mermaid\nflowchart LR\n  copy --> $end\n```\n';
      final backend = markdownReview((
        path: BackupsPage.path,
        from: null,
        was: blocks('shelf'),
        now: blocks('cloud'),
      ));
      await startWithReview(tester, backend, size: wideWindow);

      await openReviewExpanded(tester);
      await tester.tap(wholeFileButton);
      await letPageSettle(tester);

      expect(
        {
          'drawn': inReviewCode(drawnDiagrams).evaluate().length,
          'written': [
            for (final line in ['disk --> copy', 'copy --> shelf cloud'])
              inReviewCode(
                find.textContaining(line, findRichText: true),
              ).evaluate().length,
          ],
        },
        {
          'drawn': 1,
          'written': [0, 1],
        },
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, a picture alone on line 3 of docs/backups.md that links docs/restore.md, "
    'when the file is opened and the picture is clicked, '
    "then docs/restore.md is looked for at the review's head.",
    (tester) async {
      final backend =
          markdownReview(_with('[![The pier]($_pier)](./restore.md)'))
            ..reviewPicturesGiven[(_pier, ReviewPage.second)] = pictureAt(
              _pier,
              'blue',
              blue,
            );
      await startWithReview(tester, backend, size: wideWindow);
      await openReviewExpanded(tester);

      await tester.tapAt(pictureOnPage(tester, blue).center);
      await letPageSettle(tester);

      expect(backend.reviewLinksAsked, [
        '${BackupsPage.path} ./restore.md ${ReviewPage.second}',
      ]);
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/backups.md of a picture and forty paragraphs, the server slow with the picture, "
    'when the code is scrolled to the thirtieth paragraph and the picture comes, '
    'then that paragraph stays where it stood, the page longer by the picture.',
    (tester) async {
      final comes = Completer<void>();
      final backend =
          markdownReview((
              path: BackupsPage.path,
              from: null,
              was: null,
              now: '![The pier]($_pier)\n\n${copiesText(40)}',
            ))
            ..reviewPicturesHeld['$_pier ${ReviewPage.second}'] = comes.future
            ..reviewPicturesGiven[(_pier, ReviewPage.second)] = pictureAt(
              _pier,
              'blue',
              blue,
            );
      await startWithReview(tester, backend, size: wideWindow);
      await openReviewExpanded(tester);
      await scrollToBlock(tester, copyStays(30));
      final stood = tester.getTopLeft(pageBlock(copyStays(30))).dy;
      final down = codeScrollOf(tester).pixels;

      comes.complete();
      await letPageSettle(tester);

      expect(
        (
          moved: (tester.getTopLeft(pageBlock(copyStays(30))).dy - stood)
              .round(),
          longer: codeScrollOf(tester).pixels > down,
        ),
        (moved: 0, longer: true),
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, the picture on line 3 of docs/backups.md drawn, "
    "when another commit moves the branch on, and the server hasn't said yet what the picture is there, "
    'then the picture stays drawn.',
    (tester) async {
      final text = _with('![The pier]($_pier)');
      final backend = markdownReview(text)
        ..reviewPicturesGiven[(_pier, ReviewPage.second)] = pictureAt(
          _pier,
          'blue',
          blue,
        );
      await startWithReview(tester, backend, size: wideWindow);
      await openReviewExpanded(tester);

      backend
        ..reviewPicturesHeld['$_pier ${ReviewPage.third}'] =
            Completer<void>().future
        ..tellReview(markdownReviewAt(ReviewPage.third, text));
      await letPageSettle(tester);

      expect(
        (drawn: picturesOnPage(blue), asked: backend.reviewPicturesAsked.last),
        (drawn: 1, asked: '$_pier ${ReviewPage.third}'),
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, the picture on line 3 of docs/backups.md drawn, "
    "when a third commit's picture is slow to come, a fourth commit's comes, and then the third's does, "
    "then the fourth commit's stays drawn, and is asked for once.",
    (tester) async {
      final text = _with('![The pier]($_pier)');
      final green = _painted(90, 90, const Color(0xff208040));
      final third = Completer<void>();
      final backend = markdownReview(text)
        ..reviewPicturesGiven[(_pier, ReviewPage.second)] = pictureAt(
          _pier,
          'blue',
          blue,
        )
        ..reviewPicturesGiven[(_pier, ReviewPage.third)] = pictureAt(
          _pier,
          'green',
          green,
        )
        ..reviewPicturesGiven[(_pier, _fourth)] = pictureAt(_pier, 'red', red)
        ..reviewPicturesHeld['$_pier ${ReviewPage.third}'] = third.future;
      await startWithReview(tester, backend, size: wideWindow);
      await openReviewExpanded(tester);

      backend.tellReview(markdownReviewAt(ReviewPage.third, text));
      await letPageSettle(tester);
      backend.tellReview(markdownReviewAt(_fourth, text));
      await letPageSettle(tester);
      third.complete();
      await letPageSettle(tester);

      expect(
        (
          red: picturesOnPage(red),
          green: picturesOnPage(green),
          asked: backend.reviewPicturesAsked.join(' / '),
        ),
        (
          red: 1,
          green: 0,
          asked:
              '$_pier ${ReviewPage.second} / $_pier ${ReviewPage.third} / $_pier $_fourth',
        ),
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/backups.md with one picture twice, thirty-five paragraphs between them, the server slow with it, "
    'when the picture comes and the code is scrolled to the paragraph under the second, '
    'then the second stands whole over that paragraph.',
    (tester) async {
      final comes = Completer<void>();
      final backend =
          markdownReview((
              path: BackupsPage.path,
              from: null,
              was: null,
              now:
                  '![The pier]($_pier)\n\n${_copies(1, 35)}\n\n![The pier]($_pier)\n\n${_copies(36, 70)}\n',
            ))
            ..reviewPicturesHeld['$_pier ${ReviewPage.second}'] = comes.future
            ..reviewPicturesGiven[(_pier, ReviewPage.second)] = pictureAt(
              _pier,
              'blue',
              blue,
            );
      await startWithReview(tester, backend, size: wideWindow);
      await openReviewExpanded(tester);

      comes.complete();
      await letPageSettle(tester);
      await scrollToBlock(tester, copyStays(36));

      expect(
        pictureOnPage(tester, blue).bottom,
        lessThanOrEqualTo(tester.getRect(pageBlock(copyStays(36))).top),
      );
    },
  );

  group(
    "Given kestrel's review given the window, docs/backups.md with ten pictures of 4 MB, ten paragraphs under each, read down to its last,",
    () {
      late FakeBackend backend;
      late Uint8List first;

      setUp(() {
        backend = markdownReview(_tenPictures);
        first = _large(1);
        _give(backend, 1, first);
        for (var n = 2; n <= 10; n++) {
          _give(backend, n, _large(n));
        }
      });

      /// How many times the first picture was asked for.
      int asks() => backend.reviewPicturesAsked
          .where((asked) => asked == 'img/1.png ${ReviewPage.second}')
          .length;

      testWidgets('when the code is scrolled back to its start, '
          'then the first picture is asked for again, and drawn.', (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);
        await scrollToBlock(tester, copyStays(100));

        codeScrollOf(tester).jumpTo(0);
        await letPageSettle(tester);

        expect(
          (asked: asks(), drawn: picturesOnPage(first)),
          (asked: 2, drawn: 1),
        );
      });

      testWidgets(
        "when the server can't be reached and the code is scrolled back to its start, "
        'then the first picture is asked for once more, however long that stands.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          await scrollToBlock(tester, copyStays(100));

          backend
            ..reviewPicturesFail = const Refused('Not reached')
            ..loseServer(after: const Duration(minutes: 1));
          codeScrollOf(tester).jumpTo(0);
          await letPageSettle(tester);
          await letPageSettle(tester);
          await letPageSettle(tester);

          expect(asks(), 2);
        },
      );

      testWidgets(
        "when the server can't be reached, the code is scrolled back to its start, and the server is back, "
        'then the first picture is drawn where it stood.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          final stood = pictureOnPage(tester, first);
          await scrollToBlock(tester, copyStays(100));

          backend
            ..reviewPicturesFail = const Refused('Not reached')
            ..loseServer(after: const Duration(minutes: 1));
          codeScrollOf(tester).jumpTo(0);
          await letPageSettle(tester);
          backend
            ..reviewPicturesFail = null
            ..reachServer();
          await letPageSettle(tester);

          expect(pictureOnPage(tester, first), stood);
        },
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/backups.md with ten pictures of 4 MB, ten paragraphs under each, the first drawn, "
    'when the code is read down to its last paragraph, '
    "then nothing in the app holds the first picture's bytes any more.",
    (tester) async {
      final backend = markdownReview(_tenPictures);
      final first = _givesFirst(backend);
      for (var n = 2; n <= 10; n++) {
        _give(backend, n, _large(n));
      }
      await startWithReview(tester, backend, size: wideWindow);
      await openReviewExpanded(tester);
      await decodePictures(tester);
      backend.reviewPicturesGiven.remove(('img/1.png', ReviewPage.second));

      await scrollToBlock(tester, copyStays(100));
      await tester.runAsync(() => untilGone(first));

      expect(first.target, isNull);
    },
  );

  testWidgets(
    "Given kestrel's review given the window, a picture named The pier alone on line 3 of docs/backups.md, whose file is cut short after its size, "
    'when the file is opened, the picture fails to be drawn, and its name is clicked, '
    "then the picture's file is looked for at the review's head, as a link's.",
    (tester) async {
      // A PNG's signature and its header, and nothing of its pixels.
      final cut = Uint8List.sublistView(blue, 0, 33);
      final backend = markdownReview(_with('![The pier]($_pier)'))
        ..reviewPicturesGiven[(_pier, ReviewPage.second)] = pictureAt(
          _pier,
          'cut',
          cut,
        );
      await startWithReview(tester, backend, size: wideWindow);

      // Its bytes are found to draw nothing as they're first drawn.
      await openReviewExpanded(tester);
      await tapOnPage(tester, 'The pier');
      await letPageSettle(tester);

      expect(backend.reviewLinksAsked, [
        '${BackupsPage.path} $_pier ${ReviewPage.second}',
      ]);
    },
  );

  group(
    "Given kestrel's review given the window, the words The deployment screen on line 3 of docs/backups.md now a picture they name,",
    () {
      const MarkdownText shown = (
        path: BackupsPage.path,
        from: null,
        was: _prose,
        now: _shot,
      );

      testWidgets('when the file is opened, '
          'then the words stand over the picture.', (tester) async {
        final backend = markdownReview(shown)
          ..reviewPicturesGiven[(_pier, ReviewPage.second)] = pictureAt(
            _pier,
            'blue',
            blue,
          );
        await startWithReview(tester, backend, size: wideWindow);

        await openReviewExpanded(tester);

        final words = tester.getRect(
          inReviewCode(
            find.textContaining('The deployment screen', findRichText: true),
          ),
        );
        expect(
          words.bottom,
          lessThanOrEqualTo(pictureOnPage(tester, blue).top),
        );
      });

      testWidgets('when the file is opened with the change marked, '
          'then the picture stands alone.', (tester) async {
        final backend = markdownReview(shown, marked: {'m1'})
          ..reviewPicturesGiven[(_pier, ReviewPage.second)] = pictureAt(
            _pier,
            'blue',
            blue,
          );
        await startWithReview(tester, backend, size: wideWindow);

        await openReviewExpanded(tester);

        expect(
          (picture: picturesOnPage(blue), words: _named()),
          (picture: 1, words: 0),
        );
      });
    },
  );

  group(
    "Given kestrel's review given the window, a picture named The deployment screen on line 3 of docs/backups.md now those words,",
    () {
      const MarkdownText written = (
        path: BackupsPage.path,
        from: null,
        was: _shot,
        now: _prose,
      );

      testWidgets('when the file is opened, '
          'then the picture that went stands over the words.', (tester) async {
        final backend = markdownReview(written)
          ..reviewPicturesGiven[(_pier, ReviewPage.base)] = pictureAt(
            _pier,
            'blue',
            blue,
          );
        await startWithReview(tester, backend, size: wideWindow);

        await openReviewExpanded(tester);

        final words = tester.getRect(
          inReviewCode(
            find.textContaining('The deployment screen', findRichText: true),
          ),
        );
        expect(
          pictureOnPage(tester, blue).bottom,
          lessThanOrEqualTo(words.top),
        );
      });

      testWidgets('when the file is opened with the change marked, '
          'then the words stand alone.', (tester) async {
        final backend = markdownReview(written, marked: {'m1'})
          ..reviewPicturesGiven[(_pier, ReviewPage.base)] = pictureAt(
            _pier,
            'blue',
            blue,
          );
        await startWithReview(tester, backend, size: wideWindow);

        await openReviewExpanded(tester);

        expect(
          (picture: picturesOnPage(blue), words: _named()),
          (picture: 0, words: 1),
        );
      });
    },
  );

  testWidgets(
    "Given History given the window, the review's second commit changing which file the picture on line 3 of docs/backups.md is, "
    'when docs/backups.md is clicked in its files, '
    'then the picture as the commit before had it stands over the one it wrote.',
    (tester) async {
      final backend =
          historyOfBackups(
              '',
              changed: {
                BackupsPage.path: (
                  was: '# Backups\n\n![The pier](img/old.png)\n',
                  now: '# Backups\n\n![The pier]($_pier)\n',
                ),
              },
            )
            ..reviewPicturesGiven[('img/old.png', ReviewPage.first)] =
                pictureAt('img/old.png', 'red', red)
            ..reviewPicturesGiven[(_pier, ReviewPage.second)] = pictureAt(
              _pier,
              'blue',
              blue,
            );
      await openHistoryExpanded(tester, backend);

      await tester.tap(historyFileRow(BackupsPage.path));
      await letPageSettle(tester);

      expect(
        pictureOnPage(tester, red).bottom,
        lessThanOrEqualTo(pictureOnPage(tester, blue).top),
      );
    },
  );
}
