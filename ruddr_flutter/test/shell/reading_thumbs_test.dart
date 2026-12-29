import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/widgets/quiet_scrollbar.dart'
    show ScrollThumbPainter;

import '../phone/files_test.dart' show fileScreen, showFilesOnPhone;
import '../support/app.dart';
import '../support/bar_lines.dart';
import '../support/files_fixtures.dart';
import '../support/long_rail.dart' show LongRail, homeList;
import '../support/motion.dart';
import '../support/nested_code.dart';
import '../support/phone.dart';
import '../support/reviews.dart';
import '../support/work_fixtures.dart';
import 'code_ground_test.dart' show holdDragged;
import 'files_cursor_test.dart' show showNestedFile;
import 'live_terminal_test.dart'
    show numberedLines, retryFixShowing, screenView, wheelOverTerminal;
import 'review_cursor_test.dart' show showNested;
import 'screen_view_test.dart' show openRetryFixScreen;

// Where you read at length shows the thumb as you scroll, and a list of rows
// shows none, on both devices (polish.md, *8*); and Home's head draws its
// line while its rows go on under it (*13*).

/// How whole the thumbs of what scrolls down in [within] are drawn, each
/// from 0, unseen, to 1.
List<double> thumbsDownIn(WidgetTester tester, Finder within) => [
  for (final band in tester.widgetList<CustomPaint>(
    find.descendant(of: within, matching: find.byType(CustomPaint)),
  ))
    if (band.painter case final ScrollThumbPainter thumb when thumb.down)
      thumb.shown,
];

void main() {
  testWidgets(
    "Given a change longer than its room in a review, on the desktop, "
    'when a trackpad scrolls its code, '
    "then the code's one thumb shows at its edge.",
    (tester) async {
      await showNested(tester, NestedCode.reviewBackend());

      final fingers = await holdDragged(tester, reviewCode, 300);
      addTearDown(fingers.panZoomEnd);
      await tester.pump(motionLimit);

      expect(thumbsDownIn(tester, reviewCode), [1]);
    },
  );

  testWidgets('Given a file longer than its room in Files, on the desktop, '
      'when a trackpad scrolls its code, '
      "then the code's one thumb shows at its edge.", (tester) async {
    await showNestedFile(tester, NestedCode.filesBackend());

    final fingers = await holdDragged(tester, filesCode, 300);
    addTearDown(fingers.panZoomEnd);
    await tester.pump(motionLimit);

    expect(thumbsDownIn(tester, filesCode), [1]);
  });

  testWidgets(
    "Given Retry fix's screen open on 120 lines its agent printed, on the desktop, "
    'when the wheel turns up over it, '
    "then the terminal's one thumb shows at its edge.",
    (tester) async {
      await openRetryFixScreen(tester, retryFixShowing(numberedLines(120)));

      await wheelOverTerminal(tester, -400);

      expect(thumbsDownIn(tester, screenView), [1]);
    },
  );

  testWidgets('Given a file of 100 lines open in Files on the phone, '
      'when a finger scrolls its code, '
      "then the code's one thumb shows at its edge.", (tester) async {
    await showFilesOnPhone(
      tester,
      CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: [
          CodeFiles.dart(
            'lib/long.dart',
            [
              for (var line = 1; line <= 100; line++)
                'final value$line = $line;',
            ].join('\n'),
          ),
        ],
      ),
    );
    await openInTree(tester, ['lib', 'long.dart']);

    await tester.drag(fileScreen, const Offset(0, -300));
    await tester.pump();
    await tester.pump(motionLimit);

    expect(thumbsDownIn(tester, fileScreen), [1]);
  });

  group('Given Home on the phone, its chats more than its list holds,', () {
    late FakeBackend backend;

    setUp(() => backend = FakeBackend(chats: LongRail.tasks(1, 20)));

    testWidgets('when a finger scrolls the list, '
        'then no thumb shows at its edge.', (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: backend);

      await tester.drag(homeList, const Offset(0, -200));
      await settle(tester);

      expect(thumbsDownIn(tester, find.byType(Home)), isEmpty);
    });

    testWidgets('when the list stands at its top, '
        'then no line shows under its head.', (tester) async {
      setPhoneDrawingSize(tester);

      await pumpApp(tester, backend: backend);
      await settle(tester);

      expect(lineShown(tester, barLinesIn(find.byType(Home))), 0);
    });

    testWidgets('when a finger scrolls the list, '
        'then a line shows under the head its rows go under.', (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: backend);

      await tester.drag(homeList, const Offset(0, -200));
      await settle(tester);

      expect(lineShown(tester, barLinesIn(find.byType(Home))), 1);
    });
  });
}
