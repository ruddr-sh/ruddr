import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;

import '../support/app.dart' show FakeFrame;
import '../support/captures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import 'review_github_threads_test.dart' show gitHubCard, writeInCard;
import 'review_notes_test.dart' show dragGutter, line42, line43;

// Captures of a PR's thread on GitHub inline (A197), for the coordinator to
// hold to round 4's `.th-card` and `.th-draft`, and to round 2's `.acts
// .chip2`: tvaldez's thread on the picker's lines 42 to 43 open whole, your
// question and its agent's answer here only under its comment, the reply
// its agent drafted, and Draft comment under its box; the same standing
// open as every thread not resolved does, you out of it (review-threads/p1
// A); and tvaldez's thread outdated, open in the picker's pile, quoting its
// lines as they were (A223); and for page 88 (A339; gh-reply/p1 A), the
// thread's box on Comment with your reply written in it, and your reply in
// your review standing Pending under tvaldez's comment; and for its head
// short of room (L551), the thread docked in the side panel at its least
// and as wide as it's drawn, and a new note's at its least. The phone's are in
// test/phone/review_github_threads_captures_test.dart.

/// Your question in tvaldez's thread, and its agent's answer.
final talk = [
  PageEntry(
    kind: PageEntryKind.note,
    at: DateTime(2026, 11, 23, 11),
    id: 'n4',
    note: 'n4',
    words: 'Why return before keeping it?',
    path: '${ReviewPage.picker}:42-43',
    github: 501,
  ),
  PageEntry(
    kind: PageEntryKind.reply,
    at: DateTime(2026, 11, 23, 11, 2),
    id: 'n5',
    note: 'n4',
    words:
        'So that a second pick of the same model keeps nothing: `_keep` '
        'writes the settings file each time.',
  ),
];

/// PR #212's review, your question in tvaldez's thread, its agent's answer
/// and the reply it drafted there.
FakeBackend talkedOver() => PullReview.backend(
  thread: [
    ...talk,
    PageEntry(
      kind: PageEntryKind.draft,
      at: DateTime(2026, 11, 23, 11, 4),
      id: 'n6',
      note: 'n4',
      words:
          'It returns so that a second pick of the same model keeps '
          'nothing, as the settings file is written on each keep.',
    ),
  ],
);

/// Your reply to tvaldez, as page 88 writes it.
const yourReply =
    'It returns so a second pick of the same model keeps nothing: `_keep` '
    'writes the settings file each time.';

/// PR #212's review, gh signed in as you-there, your question in tvaldez's
/// thread and its agent's answer, its box on Comment (A339).
Future<FakeBackend> onComment() async {
  final backend = PullReview.backend(
    github: ReviewGitHub(
      talk: PullReview.githubOf().talk,
      threads: [PullReview.thread],
      login: 'you-there',
    ),
    thread: talk,
  );
  await backend.setReviewBox(ReviewPage.id, ReviewBox.comment);
  return backend;
}

/// PR #212's review, gh signed in as you-there, your question in tvaldez's
/// thread, its agent's answer, and your reply in your review there
/// (A339).
FakeBackend yourReplyPending() => PullReview.backend(
  github: ReviewGitHub(
    talk: PullReview.githubOf().talk,
    threads: [PullReview.thread],
    login: 'you-there',
  ),
  thread: [
    ...talk,
    PageEntry(
      kind: PageEntryKind.draft,
      at: DateTime(2026, 11, 23, 11, 6),
      id: 'n6',
      note: 'n4',
      words: yourReply,
      byYou: true,
    ),
  ],
);

/// PR #212's review, tvaldez's thread on GitHub outdated, written on the
/// picker's lines 12 to 13 at the first commit, which the second changed
/// since, as the server read them then.
FakeBackend outdatedOnGitHub() => PullReview.backend(
  github: ReviewGitHub(
    threads: [
      ReviewGitHubThread(
        id: 501,
        path: ReviewPage.picker,
        originalLine: 13,
        originalStartLine: 12,
        side: CodeSide.head,
        commit: ReviewPage.first,
        text:
            '    final chosen = ref.watch(chosenProvider);\n'
            '    return ModelList(models, chosen: chosen);',
        outdated: true,
        comments: PullReview.thread.comments,
      ),
    ],
  ),
);

/// Takes the review's code to its foot, then clicks the picker's pile
/// there and opens the thread standing in it whole, waiting out what each
/// moves.
Future<void> openFromPile(WidgetTester tester) async {
  await takeCodeToFoot(tester);
  await tester.tap(
    inReviewCode(find.text('1 outdated thread: its lines have changed')),
  );
  await letPageSettle(tester);
  await openWhole(tester, gitHubCard);
}

void main() {
  testWidgets(
    "Given PR #212's review given the window, tvaldez's thread on GitHub open whole with your talk and a draft, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(tester, talkedOver());
      await openReviewOnFile(tester, 'picker.dart');
      await openWhole(tester, gitHubCard);

      final size = await captureWindow(tester, 'review-github-thread.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review given the window, tvaldez's thread on GitHub open whole with your talk and a draft, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(tester, talkedOver());
      await openReviewOnFile(tester, 'picker.dart');
      await openWhole(tester, gitHubCard);

      final size = await captureWindow(tester, 'review-github-thread.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review given the window, tvaldez's thread on GitHub with a draft, standing open, you out of it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(tester, talkedOver());
      await openReviewExpanded(tester);

      final size = await captureWindow(tester, 'review-github-stands.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review given the window, tvaldez's thread on GitHub outdated and open in the picker's pile, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(tester, outdatedOnGitHub());
      await openReviewOnFile(tester, 'picker.dart');
      await openFromPile(tester);

      final size = await captureWindow(tester, 'review-github-outdated.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review given the window, tvaldez's thread on GitHub outdated and open in the picker's pile, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(tester, outdatedOnGitHub());
      await openReviewOnFile(tester, 'picker.dart');
      await openFromPile(tester);

      final size = await captureWindow(tester, 'review-github-outdated.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review given the window, its box on Comment, tvaldez's thread on GitHub open whole, your reply written in its box, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(tester, await onComment());
      await openReviewOnFile(tester, 'picker.dart');
      await openWhole(tester, gitHubCard);
      await writeInCard(tester, yourReply);
      // The card grows to its box's second line over a few frames.
      await letPageSettle(tester);
      await letPageSettle(tester);
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'review-github-comment.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review given the window, its box on Comment, tvaldez's thread on GitHub open whole, your reply written in its box, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(tester, await onComment());
      await openReviewOnFile(tester, 'picker.dart');
      await openWhole(tester, gitHubCard);
      await writeInCard(tester, yourReply);
      // The card grows to its box's second line over a few frames.
      await letPageSettle(tester);
      await letPageSettle(tester);
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'review-github-comment.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review given the window, tvaldez's thread on GitHub open whole with your reply in your review, Pending, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(tester, yourReplyPending());
      await openReviewOnFile(tester, 'picker.dart');
      await openWhole(tester, gitHubCard);

      final size = await captureWindow(tester, 'review-github-pending.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review given the window, tvaldez's thread on GitHub open whole with your reply in your review, Pending, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(tester, yourReplyPending());
      await openReviewOnFile(tester, 'picker.dart');
      await openWhole(tester, gitHubCard);

      final size = await captureWindow(tester, 'review-github-pending.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review docked in the side panel at its least, tvaldez's thread on GitHub standing open, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(
        tester,
        PullReview.backend(),
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.panelLeast),
        ),
      );
      await openReviewDockedOnFile(tester, 'picker.dart');

      final size = await captureWindow(
        tester,
        'review-github-head-least.light',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review docked in the side panel at its least, tvaldez's thread on GitHub standing open, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(
        tester,
        PullReview.backend(),
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.panelLeast),
        ),
      );
      await openReviewDockedOnFile(tester, 'picker.dart');

      final size = await captureWindow(tester, 'review-github-head-least.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review docked in the side panel as wide as it's drawn, tvaldez's thread on GitHub standing open, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(
        tester,
        PullReview.backend(),
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.drawnPanel),
        ),
      );
      await openReviewDockedOnFile(tester, 'picker.dart');

      final size = await captureWindow(
        tester,
        'review-github-head-drawn.light',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review docked in the side panel as wide as it's drawn, tvaldez's thread on GitHub standing open, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(
        tester,
        PullReview.backend(),
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.drawnPanel),
        ),
      );
      await openReviewDockedOnFile(tester, 'picker.dart');

      final size = await captureWindow(tester, 'review-github-head-drawn.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review docked in the side panel at its least, a new note begun on the picker's lines 42 to 43, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(
        tester,
        PullReview.backend(github: PullReview.githubOf(threads: const [])),
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.panelLeast),
        ),
      );
      await openReviewDockedOnFile(tester, 'picker.dart');
      await dragGutter(tester, line42, line43);

      final size = await captureWindow(
        tester,
        'review-new-note-head-least.light',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review docked in the side panel at its least, a new note begun on the picker's lines 42 to 43, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(
        tester,
        PullReview.backend(github: PullReview.githubOf(threads: const [])),
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.panelLeast),
        ),
      );
      await openReviewDockedOnFile(tester, 'picker.dart');
      await dragGutter(tester, line42, line43);

      final size = await captureWindow(
        tester,
        'review-new-note-head-least.dark',
      );

      expect(size, desktopDrawing);
    },
  );
}
