import 'dart:typed_data';
import 'dart:ui' show Color, Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/markdown_review.dart';
import '../support/pages.dart';
import '../support/pixels.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/selection.dart' show longPressAt;
import '../support/semantics.dart';
import 'review_note_card_test.dart' show inSheetNote;

// The pictures of a Markdown file's page in a review on the phone (A706;
// review.md, *A Markdown file reads as its page*). What's the same on both
// devices is in test/shell/review_markdown_pictures_test.dart.

const _pier = 'img/pier.png';

/// docs/backups.md, whose line 3, new, is [markdown].
MarkdownText _with(String markdown) => (
  path: BackupsPage.path,
  from: null,
  was: '# Backups\n',
  now: '# Backups\n\n$markdown\n',
);

/// The bytes of a picture [width] by [height] pixels, all of [color].
Uint8List _painted(int width, int height, Color color) => (Pixels(
  width,
  height,
)..fill(Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()), color)).png;

void main() {
  readsSemantics();

  final blue = _painted(800, 400, const Color(0xff2050a0));
  final red = _painted(120, 90, const Color(0xffa03020));

  group(
    "Given kestrel's review open on the phone, docs/backups.md with a picture alone on its line 3, new, wider than the screen and twice as wide as tall,",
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
          'then the picture ends inside the screen, in its shape.', (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);

        await openOnPhone(tester, 'backups.md');

        final drawn = pictureOnPage(tester, blue);
        expect(
          (
            inside: drawn.right <= tester.getRect(phoneCode).right,
            shape: (drawn.width / drawn.height).toStringAsFixed(1),
          ),
          (inside: true, shape: '2.0'),
        );
      });

      testWidgets('when the file is opened and the picture is held, '
          'then a new note opens on its line.', (tester) async {
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'backups.md');

        final touch = await longPressAt(
          tester,
          pictureOnPage(tester, blue).center,
        );
        await touch.up();
        await letPageSettle(tester);

        expect(
          inSheetNote(find.text('On “backups.md 3”')).evaluate().length,
          1,
        );
      });
    },
  );

  testWidgets(
    "Given kestrel's review open on the phone, the picture on line 3 of docs/backups.md now another file's, its name the same, "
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
      await openReviewOnPhone(tester, backend);

      await openOnPhone(tester, 'backups.md');

      expect(
        pictureOnPage(tester, red).bottom,
        lessThanOrEqualTo(pictureOnPage(tester, blue).top),
      );
    },
  );

  testWidgets(
    "Given kestrel's review open on the phone, a picture named The pier alone on line 3 of docs/backups.md, whose file isn't in the repository, "
    'when the file is opened, '
    'then its name stands there.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        markdownReview(_with('![The pier]($_pier)')),
      );

      await openOnPhone(tester, 'backups.md');

      expect(
        inPhoneCode(find.textContaining('The pier', findRichText: true)),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given kestrel's review open on the phone, a picture alone on line 3 of docs/backups.md that links docs/restore.md, "
    'when the file is opened and the picture is tapped, '
    "then docs/restore.md is looked for at the review's head.",
    (tester) async {
      final backend =
          markdownReview(_with('[![The pier]($_pier)](./restore.md)'))
            ..reviewPicturesGiven[(_pier, ReviewPage.second)] = pictureAt(
              _pier,
              'blue',
              blue,
            );
      await openReviewOnPhone(tester, backend);
      await openOnPhone(tester, 'backups.md');

      await tester.tapAt(pictureOnPage(tester, blue).center);
      await letPageSettle(tester);

      expect(backend.reviewLinksAsked, [
        '${BackupsPage.path} ./restore.md ${ReviewPage.second}',
      ]);
    },
  );
}
