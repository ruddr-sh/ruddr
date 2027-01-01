import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:ruddr_flutter/src/shell/side_widths.dart';

import '../support/app.dart' show FakeFrame;
import '../support/captures.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_requests.dart';
import '../support/review_steps.dart';
import '../support/sent_notes.dart' show restOn;
import '../support/system.dart';

// A PR's review as it comes, captured (A662; design page 138), for the
// coordinator to hold to the page: at the click, with its conversation in and
// its code on its way, its files in and its packages going, and a code that
// couldn't be read, in a window that holds the list beside the conversation
// and in one that folds it away; and why packages of it couldn't be prepared
// (L725), or their folder made (S933).

/// The page's `#open`: the list beside the conversation.
const _wide = Size(1920, 1000);

/// The page's `#narrow`: the steps over the conversation.
const _narrow = Size(1280, 800);

/// harbor's PRs in [window], its panel [panel] wide, in [theme], PR #5602's
/// row clicked.
Future<ComingReview> _opened(
  WidgetTester tester, {
  required Size window,
  required Brightness theme,
  double panel = SideWidths.drawnPanel,
  double list = SideWidths.drawnReviewList,
}) async {
  setSystemBrightness(tester, theme);
  final review = ComingReview();
  await startOnHarbor(
    tester,
    review.backend,
    window: window,
    frame: FakeFrame(
      sideWidths: SideWidths(panel: panel, reviewList: list),
    ),
  );
  await openComing(tester);
  return review;
}

void main() {
  testWidgets("Given harbor's PRs in a wide window in the light theme, "
      "when PR #5602's row is clicked, its page not yet known, and the window is captured, "
      "then the capture is the window's size (A662).", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    final review = ComingReview();
    review.backend.pullOpensAfter = Completer<void>().future;
    await startOnHarbor(
      tester,
      review.backend,
      window: _wide,
      frame: FakeFrame(sideWidths: const SideWidths(panel: besidePanel)),
    );
    await openComing(tester);
    // Past what stands still for the first half second.
    await after(tester, onItsWayAfter);
    await waitOutMotion(tester);

    final size = await captureWindow(tester, 'review-steps-first.light');

    expect(size, _wide);
  });

  testWidgets("Given harbor's PRs in a wide window in the light theme, "
      "when PR #5602's conversation comes while its code is fetched and the window is captured, "
      "then the capture is the window's size (A662).", (tester) async {
    final review = await _opened(
      tester,
      window: _wide,
      panel: besidePanel,
      theme: Brightness.light,
    );
    await comeAsDrawn(tester, review);

    final size = await captureWindow(tester, 'review-steps-talk.light');

    expect(size, _wide);
  });

  testWidgets("Given harbor's PRs in a wide window in the dark theme, "
      "when PR #5602's conversation comes while its code is fetched and the window is captured, "
      "then the capture is the window's size (A662).", (tester) async {
    final review = await _opened(
      tester,
      window: _wide,
      panel: besidePanel,
      theme: Brightness.dark,
    );
    await comeAsDrawn(tester, review);

    final size = await captureWindow(tester, 'review-steps-talk.dark');

    expect(size, _wide);
  });

  testWidgets("Given harbor's PRs in a wide window in the light theme, "
      "when PR #5602's files come with three of its packages prepared and the window is captured, "
      "then the capture is the window's size (A662).", (tester) async {
    final review = await _opened(
      tester,
      window: _wide,
      panel: besidePanel,
      theme: Brightness.light,
    );
    await comeAsDrawn(tester, review);
    review
      ..tells(coming: packagesAt(3))
      ..comes();
    await waitOutMotion(tester);
    await waitOutMotion(tester);

    final size = await captureWindow(tester, 'review-steps-code.light');

    expect(size, _wide);
  });

  testWidgets("Given harbor's PRs in a wide window in the dark theme, "
      "when PR #5602's files come with three of its packages prepared and the window is captured, "
      "then the capture is the window's size (A662).", (tester) async {
    final review = await _opened(
      tester,
      window: _wide,
      panel: besidePanel,
      theme: Brightness.dark,
    );
    await comeAsDrawn(tester, review);
    review
      ..tells(coming: packagesAt(3))
      ..comes();
    await waitOutMotion(tester);
    await waitOutMotion(tester);

    final size = await captureWindow(tester, 'review-steps-code.dark');

    expect(size, _wide);
  });

  testWidgets("Given harbor's PRs in a wide window in the light theme, "
      "when PR #5602's code can't be read after its conversation came and the window is captured, "
      "then the capture is the window's size (A662).", (tester) async {
    final review = await _opened(
      tester,
      window: _wide,
      panel: besidePanel,
      theme: Brightness.light,
    );
    await comeAsDrawn(tester, review);
    review.fails(const Refused("GitHub didn't send its code.", passes: true));
    await waitOutMotion(tester);

    final size = await captureWindow(tester, 'review-steps-fail.light');

    expect(size, _wide);
  });

  testWidgets("Given harbor's PRs in a wide window in the dark theme, "
      "when PR #5602's code can't be read after its conversation came and the window is captured, "
      "then the capture is the window's size (A662).", (tester) async {
    final review = await _opened(
      tester,
      window: _wide,
      panel: besidePanel,
      theme: Brightness.dark,
    );
    await comeAsDrawn(tester, review);
    review.fails(const Refused("GitHub didn't send its code.", passes: true));
    await waitOutMotion(tester);

    final size = await captureWindow(tester, 'review-steps-fail.dark');

    expect(size, _wide);
  });

  testWidgets(
    "Given harbor's PRs in a window whose panel folds a review's list away, in the light theme, "
    "when PR #5602's conversation comes while its code is fetched and the window is captured, "
    "then the capture is the window's size (A662).",
    (tester) async {
      final review = await _opened(
        tester,
        window: _narrow,
        theme: Brightness.light,
      );
      await comeAsDrawn(tester, review);

      final size = await captureWindow(
        tester,
        'review-steps-narrow-talk.light',
      );

      expect(size, _narrow);
    },
  );

  testWidgets(
    "Given harbor's PRs in a window whose panel folds a review's list away, in the dark theme, "
    "when PR #5602's conversation comes while its code is fetched and the window is captured, "
    "then the capture is the window's size (A662).",
    (tester) async {
      final review = await _opened(
        tester,
        window: _narrow,
        theme: Brightness.dark,
      );
      await comeAsDrawn(tester, review);

      final size = await captureWindow(tester, 'review-steps-narrow-talk.dark');

      expect(size, _narrow);
    },
  );

  testWidgets(
    "Given harbor's PRs in a window whose panel folds a review's list away, in the light theme, "
    "when PR #5602's files come and the window is captured, "
    "then the capture is the window's size (A662).",
    (tester) async {
      final review = await _opened(
        tester,
        window: _narrow,
        theme: Brightness.light,
      );
      await comeAsDrawn(tester, review);
      review.comes();
      await waitOutMotion(tester);
      await waitOutMotion(tester);

      final size = await captureWindow(
        tester,
        'review-steps-narrow-code.light',
      );

      expect(size, _narrow);
    },
  );

  testWidgets(
    "Given harbor's PRs in a window whose panel folds a review's list away, in the dark theme, "
    "when PR #5602's files come and the window is captured, "
    "then the capture is the window's size (A662).",
    (tester) async {
      final review = await _opened(
        tester,
        window: _narrow,
        theme: Brightness.dark,
      );
      await comeAsDrawn(tester, review);
      review.comes();
      await waitOutMotion(tester);
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'review-steps-narrow-code.dark');

      expect(size, _narrow);
    },
  );

  testWidgets("Given harbor's PRs in a wide window in the light theme, "
      "when one of PR #5602's packages couldn't be prepared, the pointer rests on their line and the window is captured, "
      "then the capture is the window's size (L725).", (tester) async {
    final review = await _opened(
      tester,
      window: _wide,
      panel: besidePanel,
      list: SideWidths.railLeast,
      theme: Brightness.light,
    );
    review
      ..talks()
      ..comes()
      ..tells(
        coming: packagesFailed(const {
          'packages/harbor_cli':
              "harbor_cli depends on rope 4.2.0, which doesn't match any versions on this PC.",
        }),
      );
    await waitOutMotion(tester);
    await waitOutMotion(tester);
    await restOn(tester, find.text('Code navigation is partial'));

    final size = await captureWindow(tester, 'review-packages-one.light');

    expect(size, _wide);
  });

  testWidgets("Given harbor's PRs in a wide window in the dark theme, "
      "when seven of PR #5602's packages couldn't be prepared, the pointer rests on their line and the window is captured, "
      "then the capture is the window's size (L725).", (tester) async {
    final review = await _opened(
      tester,
      window: _wide,
      panel: besidePanel,
      list: SideWidths.railLeast,
      theme: Brightness.dark,
    );
    review
      ..talks()
      ..comes()
      ..tells(
        coming: packagesFailed(const {
          'packages/anchor': 'It took longer than 2 minutes.',
          'packages/bow': 'bow asks for Dart ^9.0.0, and Ruddr uses 3.12.2.',
          'packages/cleat': 'cleat depends on both rope ^1.0.0 and mast any.',
          'packages/dock': 'dock depends on both rope ^1.0.0 and mast any.',
          'packages/eddy': 'eddy depends on both rope ^1.0.0 and mast any.',
          'packages/fender': 'No version of rope fits.',
          'packages/gale': 'No version of rope fits.',
        }),
      );
    await waitOutMotion(tester);
    await waitOutMotion(tester);
    await restOn(tester, find.text('Code navigation is partial'));

    final size = await captureWindow(tester, 'review-packages-several.dark');

    expect(size, _wide);
  });

  testWidgets("Given harbor's PRs in a wide window in the light theme, "
      "when the folder of PR #5602's packages couldn't be made, the pointer rests on its line and the window is captured, "
      "then the capture is the window's size (S933).", (tester) async {
    final review = await _opened(
      tester,
      window: _wide,
      panel: besidePanel,
      theme: Brightness.light,
    );
    review
      ..talks()
      ..comes()
      ..tells(coming: folderFailed("There's no room left for it on this PC."));
    await waitOutMotion(tester);
    await waitOutMotion(tester);
    await restOn(tester, find.text("Its folder couldn't be made"));

    final size = await captureWindow(tester, 'review-folder.light');

    expect(size, _wide);
  });
}
