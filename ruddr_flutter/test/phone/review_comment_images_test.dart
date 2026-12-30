import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show YourImage;
import 'package:ruddr_flutter/src/shell/composer_images.dart' show AttachButton;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show BoxSwitch;

import '../shell/review_comment_images_test.dart' show stayedOut;
import '../shell/review_notes_test.dart' show line44;
import '../support/images.dart';
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_github_comment_test.dart' show openSheetOn;
import 'review_github_threads_test.dart' show inSheetThread;
import 'review_note_card_test.dart' show inSheetNote;

// A review's box on Comment takes no image on the phone either (L735),
// where its keyboard inserts one. The desktop's is in
// test/shell/review_comment_images_test.dart.

/// Has the phone's keyboard insert a sticker in the box you're in, and waits
/// out what that moves.
Future<void> insertSticker(WidgetTester tester) async {
  await insertFromKeyboard(
    tester,
    mimeType: 'image/gif',
    bytes: gifDot,
    uri: 'content://com.google.android.inputmethod.latin/sticker.gif',
  );
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given PR #212's review open on the phone, and a new note on the picker's line 44 on its sheet, its box on Comment, "
    'when the keyboard inserts a sticker, '
    'then it stays out, and the box says that GitHub takes no images.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        PullReview.backend(github: PullReview.githubOf(threads: const [])),
      );
      await openOnPhone(tester, 'picker.dart');
      await tester.longPress(phoneText(line44.trimLeft()));
      await letPageSettle(tester);
      await tester.tap(inSheetNote(find.text(BoxSwitch.commentLabel)));
      await letPageSettle(tester);
      await tester.showKeyboard(inSheetNote(find.byType(EditableText)));

      await insertSticker(tester);

      expect(imagesIn(tester, reviewSheet), (waiting: '', said: stayedOut));
    },
  );

  testWidgets(
    "Given PR #212's review open on the phone, and tvaldez's thread on GitHub on its sheet, its box on Comment, "
    'when the keyboard inserts a sticker, '
    'then it stays out, and the box says that GitHub takes no images.',
    (tester) async {
      await openReviewOnPhone(tester, PullReview.backend());
      await openSheetOn(tester, 'Lines 42–43  picker.dart');
      await tester.tap(inSheetThread(find.text(BoxSwitch.commentLabel)));
      await letPageSettle(tester);
      await tester.showKeyboard(inSheetThread(find.byType(EditableText)));

      await insertSticker(tester);

      expect(imagesIn(tester, reviewSheet), (waiting: '', said: stayedOut));
    },
  );

  testWidgets(
    "Given PR #212's review open on the phone, and a new note on the picker's line 44 on its sheet, gauge.png attached to it on Note, "
    'when its box is turned to Comment and back to Note, '
    'then gauge.png still waits in it.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        PullReview.backend(github: PullReview.githubOf(threads: const [])),
        overrides: [
          GivenImages(
            files: [
              YourImage(
                name: 'gauge.png',
                bytes: searchScreen(width: 320, height: 160),
              ),
            ],
          ).override,
        ],
      );
      await openOnPhone(tester, 'picker.dart');
      await tester.longPress(phoneText(line44.trimLeft()));
      await letPageSettle(tester);
      await tester.tap(inSheetNote(find.byType(AttachButton)));
      await letPageSettle(tester);

      await tester.tap(inSheetNote(find.text(BoxSwitch.commentLabel)));
      await letPageSettle(tester);
      await tester.tap(inSheetNote(find.text(BoxSwitch.noteLabel)));
      await letPageSettle(tester);

      expect(imagesIn(tester, reviewSheet), (waiting: 'gauge.png', said: null));
    },
  );
}
