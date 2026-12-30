import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/acts.dart' show Acts;
import 'package:ruddr_flutter/src/shell/composer.dart' show SendButton;
import 'package:ruddr_flutter/src/theme/motion.dart' show Motion;

import '../phone/staged_test.dart' show openSearchOnThePhone;
import '../shell/answer_lost_test.dart' show builds, loseNextAnswer;
import '../shell/copy_test.dart' show aMouse;
import '../shell/post_issue_test.dart'
    show
        fidelityCard,
        kestrelOnGitHub,
        kestrelsNotes,
        openNotes,
        openPost,
        post;
import '../shell/staged_test.dart'
    show efforts, openSearch, pressCtrlS, searchStaging, stack;
import '../support/app.dart' show deliver;
import '../support/captures.dart';
import '../support/long_lists.dart' show takeListToFoot;
import '../support/motion.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show phoneDrawing;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/reviews.dart';
import '../support/system.dart';

// What a send whose answer was lost says while it waits (A509): On its way
// in a staged message's row, in its time's place on the desktop and under
// its words on the phone, and beside Draft comment on your review; and what
// Post as an issue says, which never goes again by itself.

/// Search in [brightness], a message staged and its answer lost past its
/// wait, its tab's list open.
Future<void> showStagedOnItsWay(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  final backend = searchStaging();
  loseNextAnswer(backend);
  await openSearch(
    tester,
    backend,
    words: efforts,
    overrides: builds(backend, app: 1300, server: 1300),
  );
  await pressCtrlS(tester);
  await tester.pump(Acts.wait);
  final mouse = await aMouse(tester);
  await mouse.moveTo(tester.getCenter(stack));
  await tester.pump(Motion.hoverDelay);
  await settle(tester);
}

/// Search on the phone in [brightness], a message staged and its answer
/// lost past its wait, its tab's sheet up.
Future<void> showStagedOnThePhone(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  final backend = searchStaging();
  loseNextAnswer(backend);
  await openSearchOnThePhone(
    tester,
    backend,
    words: efforts,
    overrides: builds(backend, app: 1300, server: 1300),
  );
  await tester.longPress(find.byType(SendButton));
  await tester.pump(Acts.wait);
  await tester.longPress(stack);
  await settle(tester);
}

/// PR #212's Conversation at its foot in [brightness], a comment of your review
/// drafted, Draft comment's answer lost past its wait.
Future<void> showDraftOnItsWay(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  final backend = PullReview.backend(
    thread: [ReviewPage.note, PullReview.lineDrafted],
  );
  loseNextAnswer(backend);
  await startWithReview(
    tester,
    backend,
    overrides: builds(backend, app: 1300, server: 1300),
  );
  await openReviewExpanded(tester);
  await openConversation(tester);
  await takeListToFoot(tester, conversation);
  await tester.tap(inConversation(find.text('Draft comment')));
  await tester.pump(Acts.wait);
  await letPageSettle(tester);
}

/// Your first note's Post as an issue in [brightness], its answer lost.
Future<void> showPostLost(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final backend = kestrelsNotes(kestrelOnGitHub);
  await openNotes(
    tester,
    backend,
    overrides: builds(backend, app: 1300, server: 1300),
  );
  await openPost(tester, fidelityCard);
  loseNextAnswer(backend);
  await tester.tap(post);
  await deliver(tester);
  await settle(tester);
  tester.takeException();
}

void main() {
  testWidgets('Given Search open on the desktop in the light theme, '
      'when a message is staged, its answer lost, 10 s pass, the pointer rests on the tab and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await showStagedOnItsWay(tester, Brightness.light);

    final size = await captureWindow(tester, 'on-its-way-staged.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Search open on the desktop in the dark theme, '
      'when a message is staged, its answer lost, 10 s pass, the pointer rests on the tab and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await showStagedOnItsWay(tester, Brightness.dark);

    final size = await captureWindow(tester, 'on-its-way-staged.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Search open on the phone in the light theme, '
      'when a message is staged, its answer lost, 10 s pass, the tab is pressed long and the window is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    await showStagedOnThePhone(tester, Brightness.light);

    final size = await captureWindow(tester, 'on-its-way-staged-phone.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given Search open on the phone in the dark theme, '
      'when a message is staged, its answer lost, 10 s pass, the tab is pressed long and the window is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    await showStagedOnThePhone(tester, Brightness.dark);

    final size = await captureWindow(tester, 'on-its-way-staged-phone.dark');

    expect(size, phoneDrawing);
  });

  testWidgets(
    "Given PR #212's Conversation open at its foot in the light theme, a comment of your review drafted, "
    'when Draft comment is clicked, its answer lost, 10 s pass and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showDraftOnItsWay(tester, Brightness.light);

      final size = await captureWindow(
        tester,
        'on-its-way-draft-comment.light',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's Conversation open at its foot in the dark theme, a comment of your review drafted, "
    'when Draft comment is clicked, its answer lost, 10 s pass and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showDraftOnItsWay(tester, Brightness.dark);

      final size = await captureWindow(tester, 'on-its-way-draft-comment.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given your first note's Post as an issue open in the light theme, "
    'when Post is clicked, its answer lost, and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showPostLost(tester, Brightness.light);

      final size = await captureWindow(tester, 'no-answer-to-post.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given your first note's Post as an issue open in the dark theme, "
    'when Post is clicked, its answer lost, and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showPostLost(tester, Brightness.dark);

      final size = await captureWindow(tester, 'no-answer-to-post.dark');

      expect(size, desktopDrawing);
    },
  );
}
