import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/change.dart';
import 'package:ruddr_flutter/src/model/scroll_stretch.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart' show PageDrew;
import 'package:ruddr_flutter/src/shell/scroll_frames.dart';
import 'package:ruddr_flutter/src/shell/whats_new.dart' show WhatsNewSheet;

import '../support/app.dart';
import '../support/captures.dart' show desktopDrawing;
import '../support/changes_fixtures.dart';
import '../support/drawn_frames.dart';
import '../support/fixtures.dart';
import '../support/long_rail.dart';
import '../support/motion.dart' show settle;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart' show setReducedMotion;
import 'page_margin_test.dart' show twoNotesBackend, webWith;
import 'scrollbar_test.dart' show daysOfMessages, takeTheThumb;

// The late frames of your scrolls on the desktop (A746), the wheel's and a
// page's. What's counted, and when it's told, is in
// ../phone/scroll_frames_test.dart.

/// Thirty changes, more than a short window's sheet shows.
final _thirty = [
  for (var n = 1; n <= 30; n++)
    Change(
      file: '20261112${1000 + n}00-U$n.md',
      kind: ChangeKind.added,
      text: 'The ${n}th thing it does now, and in which of its views.',
      at: DateTime.utc(2026, 11, 12, 10, n),
    ),
];

void main() {
  readsSemantics();

  testWidgets(
    "Given more chats than the rail shows, in a window on a screen that draws 60 times a second, "
    'when the wheel turns over them, and a minute passes, '
    "then the server is told of one scroll of your chats' list, none of its frames late.",
    (tester) async {
      final backend = FakeBackend(
        chats: LongRail.tasks(1, 60),
        projects: Projects.all,
        clock: drawingClock(),
      );
      final drawn = FakeFrames();
      setWindowSize(tester, desktopDrawing);
      setRefreshRate(tester, 60);
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(),
        overrides: [drawnFramesProvider.overrideWithValue(drawn)],
      );

      await turnWheel(tester, tester.getCenter(railList), 100);
      await drawFrames(tester, 20);
      drawn.tell();
      await letAMinutePass(tester);

      final told = scrollsTold(backend).single;
      expect(told.frames, greaterThan(1));
      expect(
        (view: told.view, sheet: told.sheet, late: told.late),
        (view: ScrolledView.home, sheet: null, late: 0),
      );
    },
  );

  testWidgets(
    "Given more chats than the rail shows, in a window on a screen that draws 60 times a second, the system's animations off, "
    'when the wheel turns a notch over them, its one frame built in 40 ms and drawn in 4, and a minute passes, '
    'then the server is told of a scroll of one frame, late, that took the 44 ms until it was drawn.',
    (tester) async {
      final backend = FakeBackend(
        chats: LongRail.tasks(1, 60),
        projects: Projects.all,
        clock: drawingClock(),
      );
      final drawn = FakeFrames();
      setWindowSize(tester, desktopDrawing);
      setRefreshRate(tester, 60);
      setReducedMotion(tester);
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(),
        overrides: [drawnFramesProvider.overrideWithValue(drawn)],
      );

      await turnWheel(tester, tester.getCenter(railList), 100);
      await drawFrames(tester, 5);
      drawn.tell([frameOf(1, build: 40, raster: 4)]);
      await letAMinutePass(tester);

      final told = backend.scrolled.single.stretches.single;
      expect(
        (frames: told.frames, late: told.late, took: told.took),
        (frames: 1, late: 1, took: const Duration(milliseconds: 44)),
      );
    },
  );

  testWidgets(
    "Given Search open beside more chats than the rail shows, in a window on a screen that draws 60 times a second, "
    "when you drag the thumb of Search's thread while the app scrolls the chats itself, let go, and a minute passes, "
    "then the server is told of one scroll of a chat's, and of none of your chats' list.",
    (tester) async {
      final backend = FakeBackend(
        chats: [...ChatState.atRest, ...LongRail.tasks(1, 60)],
        threads: {ChatState.search.id: daysOfMessages(12)},
        clock: drawingClock(),
      );
      final drawn = FakeFrames();
      setWindowSize(tester, desktopDrawing);
      setRefreshRate(tester, 60);
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(),
        overrides: [drawnFramesProvider.overrideWithValue(drawn)],
      );
      await showChat(tester, ChatState.search.id);
      await settle(tester);
      final chats = tester.state<ScrollableState>(railList).position;

      final mouse = await takeTheThumb(tester);
      for (var n = 1; n <= 4; n++) {
        await mouse.moveBy(const Offset(0, -10));
        chats.jumpTo(20.0 * n);
        await drawFrames(tester);
      }
      await mouse.up();
      await drawFrames(tester);
      drawn.tell();
      await letAMinutePass(tester);

      expect(
        (
          listAt: chats.pixels,
          told: scrollsTold(backend).map((told) => told.view.name).join(', '),
        ),
        (listAt: 80.0, told: 'chat'),
      );
    },
  );

  testWidgets(
    "Given What's new open over a short window with more changes than it shows, on a screen that draws 60 times a second, "
    'when the wheel turns over them, and a minute passes, '
    "then the server is told of one scroll of a sheet's own.",
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      final drawn = FakeFrames();
      setWindowSize(tester, const Size(1280, 480));
      setRefreshRate(tester, 60);
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(),
        overrides: [
          drawnFramesProvider.overrideWithValue(drawn),
          changesAtStartProvider.overrideWithValue(
            KnownChanges(
              build: PageChanges.running,
              own: _thirty,
              ran: PageChanges.ran,
              news: _thirty,
              heardServer: true,
            ),
          ),
        ],
      );
      await settle(tester);

      await turnWheel(
        tester,
        tester.getCenter(find.byType(WhatsNewSheet)),
        100,
      );
      await drawFrames(tester, 20);
      drawn.tell();
      await letAMinutePass(tester);

      expect(
        [
          for (final (:view, :sheet, frames: _, late: _) in scrollsTold(
            backend,
          ))
            (view, sheet),
        ],
        [(ScrolledView.sheet, SheetOver.under)],
      );
    },
  );

  testWidgets(
    'Given a review given the window, its file of 2,000 lines shown, on a screen that draws 60 times a second, '
    'when the wheel turns over its code, and a minute passes, '
    "then the server is told of one scroll of a review's code.",
    (tester) async {
      final backend = LongReview.backend();
      final drawn = FakeFrames();
      setRefreshRate(tester, 60);
      await startWithReview(
        tester,
        backend,
        overrides: [drawnFramesProvider.overrideWithValue(drawn)],
      );
      await openReviewOnFile(tester, 'long_list.dart');

      await turnWheel(tester, tester.getCenter(reviewCode), 100);
      await drawFrames(tester, 20);
      drawn.tell();
      await letAMinutePass(tester);

      expect(
        [
          for (final (:view, :sheet, frames: _, late: _) in scrollsTold(
            backend,
          ))
            (view, sheet),
        ],
        [(ScrolledView.reviewCode, null)],
      );
    },
  );

  testWidgets(
    'Given the decisions page given the window, on a screen that draws 120 times a second, '
    'when you scroll it over four frames, one of which stood for 17 ms, and a minute passes, '
    "then the server is told of one scroll of a page's, its four frames, one late.",
    (tester) async {
      final backend = twoNotesBackend();
      final web = webWith();
      setRefreshRate(tester, 120);
      await startWithPage(tester, backend, web);
      await openPageExpanded(tester, id: PagesPage.id);

      web.shown.tell(
        const PageDrew(stood: {8: 3, 17: 1}, took: Duration(milliseconds: 41)),
      );
      await letAMinutePass(tester);

      expect(scrollsTold(backend), [
        (view: ScrolledView.page, sheet: null, frames: 4, late: 1),
      ]);
    },
  );
}
