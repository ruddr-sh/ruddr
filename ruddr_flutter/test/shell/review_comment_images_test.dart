import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show YourImage;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show BoxSwitch, CardFoot;

import '../support/images.dart';
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system_drops.dart';
import 'review_github_threads_test.dart'
    show cardBox, gitHubCard, inGitHubCard, openGitHubThread, writeInCard;
import 'review_note_card_test.dart' show clickInNewNote, newNoteBox;
import 'review_notes_test.dart' show ctrlClick, line44, newNote;

// A review's box on Comment takes no image, as GitHub takes a comment's
// words alone (L735): one pasted or dropped stays out, and the box says so.
// One you put in on Note stays as you turn it. The phone's is in
// test/phone/review_comment_images_test.dart.

/// What the box says of one image that stayed out.
const stayedOut =
    "The image couldn't be attached · GitHub takes no images from here";

/// A screenshot, which the clipboard holds and gauge.png is.
final screen = searchScreen(width: 320, height: 160);

void main() {
  readsSemantics();

  late GivenDrops drops;

  setUp(() => drops = GivenDrops());

  /// Opens the picker in PR #212's review given the window, on [backend],
  /// the clipboard holding the screenshot, and gauge.png there to drop.
  Future<void> openPicker(WidgetTester tester, FakeBackend backend) async {
    await startWithReview(
      tester,
      backend,
      overrides: [
        drops.given,
        GivenImages(
          clipboard: screen,
          dropped: {
            '/home/ana/gauge.png': YourImage(name: 'gauge.png', bytes: screen),
          },
        ).override,
      ],
    );
    await openReviewOnFile(tester, 'picker.dart');
  }

  group(
    "Given PR #212's review given the window, and a new note on the picker's line 44, its box on Comment,",
    () {
      /// Begins the note, its box turned to Comment, with you in it.
      Future<void> begin(WidgetTester tester) async {
        await openPicker(
          tester,
          PullReview.backend(github: PullReview.githubOf(threads: const [])),
        );
        await ctrlClick(tester, line44);
        await clickInNewNote(tester, BoxSwitch.commentLabel);
        await tester.showKeyboard(newNoteBox);
      }

      testWidgets('when a screenshot is pasted with Ctrl+V, '
          'then it stays out, and the box says that GitHub takes no images.', (
        tester,
      ) async {
        await begin(tester);

        await pasteWithCtrlV(tester);
        await letPageSettle(tester);

        expect(imagesIn(tester, newNote), (waiting: '', said: stayedOut));
      });

      testWidgets('when gauge.png is dropped on it, '
          'then it stays out, and the box says that GitHub takes no images.', (
        tester,
      ) async {
        await begin(tester);

        await drops.drop(tester, newNoteBox, ['/home/ana/gauge.png']);
        await letPageSettle(tester);

        expect(imagesIn(tester, newNote), (waiting: '', said: stayedOut));
      });

      testWidgets(
        'when a screenshot is pasted with Ctrl+V, the box turned to Note and gauge.png dropped on it, '
        'then gauge.png waits in it, and it says nothing of the first.',
        (tester) async {
          await begin(tester);

          await pasteWithCtrlV(tester);
          await clickInNewNote(tester, BoxSwitch.noteLabel);
          await drops.drop(tester, newNoteBox, ['/home/ana/gauge.png']);
          await letPageSettle(tester);

          expect(imagesIn(tester, newNote), (waiting: 'gauge.png', said: null));
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, and tvaldez's thread on GitHub opened, its box on Comment,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PullReview.backend());

      /// Opens the thread, its box turned to Comment, with you in it.
      Future<void> open(WidgetTester tester) async {
        await openPicker(tester, backend);
        await openGitHubThread(tester);
        await tester.tap(inGitHubCard(find.text(BoxSwitch.commentLabel)));
        await letPageSettle(tester);
        await tester.showKeyboard(cardBox);
      }

      testWidgets('when a screenshot is pasted with Ctrl+V, '
          'then it stays out, and the box says that GitHub takes no images.', (
        tester,
      ) async {
        await open(tester);

        await pasteWithCtrlV(tester);
        await letPageSettle(tester);

        expect(imagesIn(tester, gitHubCard), (waiting: '', said: stayedOut));
      });

      testWidgets(
        'when "It returns early." is written, a screenshot pasted with Ctrl+V and Start a review clicked, '
        'then the words wait for Post review, and the box says nothing more of the screenshot.',
        (tester) async {
          await open(tester);

          await writeInCard(tester, 'It returns early.');
          await pasteWithCtrlV(tester);
          await letPageSettle(tester);
          await tester.tap(inGitHubCard(find.text(CardFoot.startLabel)));
          await letPageSettle(tester);

          expect(
            (
              drafts: [
                for (final (_, entry) in backend.reviewDrafts) entry.words,
              ].join(', '),
              images: imagesIn(tester, gitHubCard),
            ),
            (drafts: 'It returns early.', images: (waiting: '', said: null)),
          );
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, and a new note on the picker's line 44, gauge.png in its box on Note,",
    () {
      /// Begins the note, and drops gauge.png in its box.
      Future<void> begin(WidgetTester tester) async {
        await openPicker(
          tester,
          PullReview.backend(github: PullReview.githubOf(threads: const [])),
        );
        await ctrlClick(tester, line44);
        await drops.drop(tester, newNoteBox, ['/home/ana/gauge.png']);
        await letPageSettle(tester);
      }

      testWidgets('when the box is turned to Comment, '
          'then gauge.png still waits in it, and it says nothing of it.', (
        tester,
      ) async {
        await begin(tester);

        await clickInNewNote(tester, BoxSwitch.commentLabel);

        expect(imagesIn(tester, newNote), (waiting: 'gauge.png', said: null));
      });

      testWidgets('when the box is turned to Comment and back to Note, '
          'then gauge.png still waits in it.', (tester) async {
        await begin(tester);

        await clickInNewNote(tester, BoxSwitch.commentLabel);
        await clickInNewNote(tester, BoxSwitch.noteLabel);

        expect(imagesIn(tester, newNote), (waiting: 'gauge.png', said: null));
      });
    },
  );
}
