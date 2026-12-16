import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;

import '../support/captures.dart';
import '../support/files_fixtures.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/state_page_fixtures.dart';
import '../support/system.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart' show startThreadedPhone;
import '../support/work_fixtures.dart';
import 'code_door_test.dart' show openCodeDoor, showDoorsFiles;
import 'page_one_margin_test.dart' show marginBackend, marginWeb;
import 'project_code_test.dart' show openCode;
import 'state_today_test.dart' show openToday;
import 'thread_hover_test.dart' show showThreads;

// Captures of the five places a panel's tabs stand, for the coordinator's
// check against page 59's section 5 (A222): a page's margin's filter, a
// chat's Threads', the Code door's switch, Code's switch, a review's keys
// and the timeline's zoom, and Threads' on the phone.

/// v1 given the window, its threads beside it.
Future<void> showMargin(WidgetTester tester) async {
  await startWithPage(tester, marginBackend(), marginWeb());
  await openPageExpanded(tester);
  await openThreads(tester);
}

/// Design pages, its Threads open in the panel.
Future<void> showChatThreads(WidgetTester tester) =>
    showThreads(tester, Threaded.backend());

/// kestrel's Optimizer, its Code door open on its Files.
Future<void> showDoorFiles(WidgetTester tester) async {
  await startOnKestrel(
    tester,
    CodeWork.backend(worktrees: CodeFiles.worktrees, files: CodeFiles.files),
  );
  await openCodeDoor(tester, CodeWork.optimizer.id);
  await showDoorsFiles(tester);
}

/// kestrel's Code, on its Work.
Future<void> showKestrelCode(WidgetTester tester) async {
  await startOnKestrel(
    tester,
    CodeWork.backend(worktrees: CodeFiles.worktrees, files: CodeFiles.files),
  );
  await openCode(tester);
}

/// The review given the window, your note on lines 42 to 43 with its
/// agent's reply unread.
Future<void> showReview(WidgetTester tester) async {
  await startWithReview(
    tester,
    ReviewPage.backend(
      view: ReviewPage.viewOf([ReviewPage.note, ReviewPage.reply]),
    ),
  );
  await openReviewExpanded(tester);
}

/// Sync v2's Today.
Future<void> showToday(WidgetTester tester) =>
    openToday(tester, StatePage.backend(state: StatePage.today));

/// Design pages on the phone, its Threads shown.
Future<void> showPhoneThreads(WidgetTester tester) async {
  await startThreadedPhone(tester, Threaded.backend());
  await goThrough(tester, PanelKind.threads);
  await settle(tester);
}

void main() {
  testWidgets(
    "Given v1 given the window, its threads beside it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showMargin(tester);

      final size = await captureWindow(tester, 'tabs-margin.light');

      expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
    },
  );

  testWidgets(
    "Given v1 given the window, its threads beside it, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showMargin(tester);

      final size = await captureWindow(tester, 'tabs-margin.dark');

      expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
    },
  );

  testWidgets(
    "Given Design pages, its Threads open in the panel, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showChatThreads(tester);

      final size = await captureWindow(tester, 'tabs-threads.light');

      expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
    },
  );

  testWidgets(
    "Given Design pages, its Threads open in the panel, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showChatThreads(tester);

      final size = await captureWindow(tester, 'tabs-threads.dark');

      expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
    },
  );

  testWidgets(
    "Given kestrel's Optimizer, its Code door open on its Files, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDoorFiles(tester);

      final size = await captureWindow(tester, 'tabs-door.light');

      expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
    },
  );

  testWidgets(
    "Given kestrel's Optimizer, its Code door open on its Files, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDoorFiles(tester);

      final size = await captureWindow(tester, 'tabs-door.dark');

      expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
    },
  );

  testWidgets("Given kestrel's Code, on its Work, in the light theme, "
      'when the window is captured, '
      'then the capture is the size of the window.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showKestrelCode(tester);

    final size = await captureWindow(tester, 'tabs-code.light');

    expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
  });

  testWidgets("Given kestrel's Code, on its Work, in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of the window.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showKestrelCode(tester);

    final size = await captureWindow(tester, 'tabs-code.dark');

    expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
  });

  testWidgets(
    "Given the review given the window, your note on lines 42 to 43 with its agent's reply unread, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showReview(tester);

      final size = await captureWindow(tester, 'tabs-review.light');

      expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
    },
  );

  testWidgets(
    "Given the review given the window, your note on lines 42 to 43 with its agent's reply unread, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showReview(tester);

      final size = await captureWindow(tester, 'tabs-review.dark');

      expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
    },
  );

  testWidgets("Given Sync v2's Today, in the light theme, "
      'when the window is captured, '
      'then the capture is the size of the window.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showToday(tester);

    final size = await captureWindow(tester, 'tabs-today.light');

    expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
  });

  testWidgets("Given Sync v2's Today, in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of the window.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showToday(tester);

    final size = await captureWindow(tester, 'tabs-today.dark');

    expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
  });

  testWidgets(
    "Given Design pages on the phone, its Threads shown, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneThreads(tester);

      final size = await captureWindow(tester, 'tabs-phone-threads.light');

      expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
    },
  );

  testWidgets(
    "Given Design pages on the phone, its Threads shown, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhoneThreads(tester);

      final size = await captureWindow(tester, 'tabs-phone-threads.dark');

      expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
    },
  );
}
