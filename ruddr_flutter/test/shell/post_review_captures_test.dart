import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/fixtures.dart' show MadeUp;
import '../support/issues.dart' show startOnIssues;
import '../support/post_cards.dart';
import '../support/pull_reviews.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import '../support/unposted.dart';

// Captures of Post's card (A725), for the coordinator to hold to design page
// 145's state A and `#docked`: five comments with one picked, the review given
// the window and docked; one that can't go; and Post reply…'s, from Unposted. The phone's are
// in test/phone/post_review_captures_test.dart.

/// The review given the window on harbor.dart, its card open on five comments,
/// line 150's picked.
Future<void> _inWindow(WidgetTester tester) async {
  await startWithReview(tester, harborBackend(comments: fiveComments));
  await openReviewOnFile(tester, 'harbor.dart');
  await openPostSheet(tester);
  await pressPostLine(tester, 'Close it on every way out.');
}

/// The review docked beside its chat, its card over the code, line 150's
/// comment picked before.
Future<void> _docked(WidgetTester tester) async {
  await startWithReview(tester, harborBackend(comments: fiveComments));
  await openReviewDockedOnFile(tester, 'harbor.dart');
  await openPostSheet(tester);
  await pressPostLine(tester, 'Close it on every way out.');
  await openPostSheet(tester);
}

/// The card with tide.dart's comment on lines that changed since.
Future<void> _cantGo(WidgetTester tester) async {
  await startWithReview(
    tester,
    harborBackend(
      comments: [
        ...fiveComments.take(4),
        commentOn(
          tideFile,
          30,
          30,
          'Name the tide it reads.',
          note: 'n3',
          moved: true,
        ),
      ],
      past: 2,
    ),
  );
  await openReviewOnFile(tester, 'harbor.dart');
  await openPostSheet(tester);
}

/// harbor's Unposted, Post reply…'s card open on your reply to #5921.
Future<void> _reply(WidgetTester tester) async {
  final backend = HarborUnposted.backend();
  await backend.replyToIssue(MadeUp.harbor.id, 5921, 'It happens once in ten.');
  await startOnIssues(tester, backend);
  await chooseTab(tester, 'Unposted');
  await clickInHover(tester, 5921, 'Post reply…');
}

void main() {
  testWidgets(
    'Given the review given the window, five comments drafted, one picked on its Post card, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _inWindow(tester);

      final size = await captureWindow(tester, 'a725/window.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the review given the window, five comments drafted, one picked on its Post card, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _inWindow(tester);

      final size = await captureWindow(tester, 'a725/window.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the review docked beside its chat, five comments drafted, one picked before on its Post card, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _docked(tester);

      final size = await captureWindow(tester, 'a725/docked.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the review docked beside its chat, five comments drafted, one picked before on its Post card, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _docked(tester);

      final size = await captureWindow(tester, 'a725/docked.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a comment whose lines changed since on the review's Post card, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _cantGo(tester);

      final size = await captureWindow(tester, 'a725/cant-go.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a comment whose lines changed since on the review's Post card, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _cantGo(tester);

      final size = await captureWindow(tester, 'a725/cant-go.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's Unposted, Post reply…'s card open on your reply to #5921, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _reply(tester);

      final size = await captureWindow(tester, 'a725/reply.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's Unposted, Post reply…'s card open on your reply to #5921, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _reply(tester);

      final size = await captureWindow(tester, 'a725/reply.dark');

      expect(size, desktopDrawing);
    },
  );
}
