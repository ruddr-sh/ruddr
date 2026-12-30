import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show PostReplyButton;
import 'package:ruddr_flutter/src/shell/issue_phone.dart' show BoxAtRest;

import '../support/captures.dart';
import '../support/long_lists.dart' show takeListToFoot;
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show phoneDrawing;
import '../support/phone_issues.dart' show boxSheet;
import '../support/pull_comment.dart';
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';

// Your comment on a pull request from its Conversation (A784), for the
// coordinator to hold to design page 153: its box at rest, as you write, what
// you posted, with a review begun, Post review's card with nothing drafted, and
// the phone's line and its sheet.

const _words =
    "Yes, both do. It goes to 2.4 and 2.3 this week, and #5702 stays open until they're out.";

/// Your pull request in page 153's words, and what tvaldez asks on it.
final _asked = ReviewGitHub(
  login: 'you-there',
  talk: [
    ReviewTalk(
      kind: ReviewTalkKind.description,
      who: 'you-there',
      at: DateTime.utc(2026, 11, 6, 9),
      body:
          'A table with an hour missing read as low tide at that hour. It '
          'stays empty now, and the chart leaves a gap.',
    ),
    ReviewTalk(
      kind: ReviewTalkKind.review,
      who: 'tvaldez',
      at: DateTime.utc(2026, 11, 6, 11),
      body:
          'Reads well. Do the two older releases read such a table the same '
          'way? If they do, would you bring this there too?',
    ),
  ],
);

/// Its Conversation given the window, in [brightness], with [thread] as its
/// page's thread.
Future<FakeBackend> _shows(
  WidgetTester tester,
  Brightness brightness, {
  List<PageEntry> thread = const [],
}) async {
  setSystemBrightness(tester, brightness);
  final backend = PullReview.backend(github: _asked, thread: thread);
  await startWithReview(tester, backend);
  await openReviewExpanded(tester);
  await openConversation(tester);
  return backend;
}

/// The same on the phone.
Future<void> _showsOnPhone(
  WidgetTester tester,
  Brightness brightness, {
  List<PageEntry> thread = const [],
}) async {
  setSystemBrightness(tester, brightness);
  await openReviewOnPhone(
    tester,
    PullReview.backend(github: _asked, thread: thread),
  );
  await openConversation(tester);
}

/// Your comment written, kept and posted.
Future<void> _posts(WidgetTester tester) async {
  await writeInPullBox(tester, _words);
  await clickInPullBox(tester, PostReplyButton.label);
  await sendReply(tester);
  await letPageSettle(tester);
}

void main() {
  testWidgets(
    "Given your pull request's Conversation open, tvaldez's question last, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _shows(tester, Brightness.light);

      final size = await captureWindow(tester, 'pull-comment-rest.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given your pull request's Conversation open, in the light theme, "
    'when your answer is written in the box and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _shows(tester, Brightness.light);

      await writeInPullBox(tester, _words);

      final size = await captureWindow(tester, 'pull-comment-writing.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given your pull request's Conversation open, in the light theme, "
    'when your answer is posted from its box and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _shows(tester, Brightness.light);

      await _posts(tester);

      final size = await captureWindow(tester, 'pull-comment-posted.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given your pull request's Conversation open, a comment of your review drafted on its lines, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _shows(
        tester,
        Brightness.light,
        thread: [ReviewPage.note, PullReview.lineDrafted],
      );

      final size = await captureWindow(
        tester,
        'pull-comment-review-begun.light',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given fxschwartz's pull request given the window, nothing drafted, in the light theme, "
    'when Post review is clicked and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(tester, answering());
      await openReviewExpanded(tester);
      await openConversation(tester);

      await openPostSheet(tester);

      final size = await captureWindow(
        tester,
        'post-review-nothing-drafted.light',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given your pull request's Conversation open on the phone, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showsOnPhone(tester, Brightness.light);

      final size = await captureWindow(tester, 'pull-comment-phone-rest.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given your pull request's Conversation open on the phone, in the light theme, "
    'when its box is tapped, your answer written in it, and the window captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showsOnPhone(tester, Brightness.light);

      await tester.tap(find.byType(BoxAtRest));
      await letPageSettle(tester);
      await tester.enterText(
        find.descendant(of: boxSheet, matching: find.byType(EditableText)),
        _words,
      );
      await letPageSettle(tester);

      final size = await captureWindow(
        tester,
        'pull-comment-phone-writing.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given your pull request's Conversation open, tvaldez's question last, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _shows(tester, Brightness.dark);

      final size = await captureWindow(tester, 'pull-comment-rest.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given your pull request's Conversation open, in the dark theme, "
      'when your answer is written in the box and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await _shows(tester, Brightness.dark);

    await writeInPullBox(tester, _words);

    final size = await captureWindow(tester, 'pull-comment-writing.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given your pull request's Conversation open, in the dark theme, "
      'when your answer is posted from its box and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await _shows(tester, Brightness.dark);

    await _posts(tester);

    final size = await captureWindow(tester, 'pull-comment-posted.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given your pull request's Conversation open, a comment of your review drafted on its lines, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _shows(
        tester,
        Brightness.dark,
        thread: [ReviewPage.note, PullReview.lineDrafted],
      );

      final size = await captureWindow(
        tester,
        'pull-comment-review-begun.dark',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given fxschwartz's pull request given the window, nothing drafted, in the dark theme, "
    'when Post review is clicked and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(tester, answering());
      await openReviewExpanded(tester);
      await openConversation(tester);

      await openPostSheet(tester);

      final size = await captureWindow(
        tester,
        'post-review-nothing-drafted.dark',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given your pull request's Conversation open on the phone, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showsOnPhone(tester, Brightness.dark);

      final size = await captureWindow(tester, 'pull-comment-phone-rest.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given your pull request's Conversation open on the phone, in the dark theme, "
    'when its box is tapped, your answer written in it, and the window captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showsOnPhone(tester, Brightness.dark);

      await tester.tap(find.byType(BoxAtRest));
      await letPageSettle(tester);
      await tester.enterText(
        find.descendant(of: boxSheet, matching: find.byType(EditableText)),
        _words,
      );
      await letPageSettle(tester);

      final size = await captureWindow(
        tester,
        'pull-comment-phone-writing.dark',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given your pull request's Conversation open on the phone, a comment of your review drafted on its lines, in the light theme, "
    'when it is read to its foot and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showsOnPhone(
        tester,
        Brightness.light,
        thread: [ReviewPage.note, PullReview.lineDrafted],
      );
      await takeListToFoot(tester, conversation);

      final size = await captureWindow(
        tester,
        'pull-comment-phone-review-begun.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given your pull request's Conversation open on the phone, a comment of your review drafted on its lines, in the dark theme, "
    'when it is read to its foot and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showsOnPhone(
        tester,
        Brightness.dark,
        thread: [ReviewPage.note, PullReview.lineDrafted],
      );
      await takeListToFoot(tester, conversation);

      final size = await captureWindow(
        tester,
        'pull-comment-phone-review-begun.dark',
      );

      expect(size, phoneDrawing);
    },
  );
}
