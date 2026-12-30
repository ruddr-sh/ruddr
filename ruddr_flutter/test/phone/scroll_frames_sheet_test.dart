import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/scroll_stretch.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart' show PageDrew;
import 'package:ruddr_flutter/src/shell/scroll_frames.dart';

import '../shell/page_margin_test.dart' show webWith;
import '../support/drawn_frames.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'page_screen_test.dart' show n1OnPhone, n4OnPhone, openFromCard;
import 'page_sheet_test.dart' show sheetGrab;
import 'sheet_pulls_down_test.dart' show fortyNotesBackend;
import 'sheet_pulls_up_test.dart' show pullAndLet, theList, toTheTop;

// A page's scroll and its sheet's on the phone, in the count of their late
// frames (A746): the page's, told by its own script, says that the sheet stands
// over it, and the sheet's own that it's the sheet's.

void main() {
  readsSemantics();

  group(
    'Given the decisions page full screen on a phone whose screen draws 60 times a second, your forty notes in the sheet over its lower half,',
    () {
      late FakeBackend backend;
      late FakeFrames drawn;
      late FakePageWeb web;

      setUp(() {
        backend = fortyNotesBackend();
        drawn = FakeFrames();
        web = webWith(n4: n4OnPhone, n1: n1OnPhone);
      });

      Future<void> show(WidgetTester tester) async {
        setRefreshRate(tester, 60);
        await openFromCard(
          tester,
          web,
          backend: backend,
          overrides: [drawnFramesProvider.overrideWithValue(drawn)],
        );
      }

      testWidgets(
        'when a finger scrolls the page over five frames, one of which stood for 50 ms, and a minute passes, '
        "then the server is told of one scroll of a page's under a sheet, its five frames, one late.",
        (tester) async {
          await show(tester);

          web.shown.tell(
            const PageDrew(
              stood: {17: 4, 50: 1},
              took: Duration(milliseconds: 118),
            ),
          );
          await letAMinutePass(tester);

          expect(scrollsTold(backend), [
            (
              view: ScrolledView.page,
              sheet: SheetOver.over,
              frames: 5,
              late: 1,
            ),
          ]);
        },
      );

      testWidgets(
        "when the sheet is pulled up, a finger scrolls its list over four frames, and a minute passes, "
        "then the server is told of one scroll of the sheet's own, its four frames.",
        (tester) async {
          await show(tester);
          await pullAndLet(tester, sheetGrab, toTheTop(tester));
          await settle(tester);

          await dragOver(tester, theList, frames: 4, by: -20);
          drawn.tell();
          await letAMinutePass(tester);

          expect(scrollsTold(backend), [
            (
              view: ScrolledView.sheet,
              sheet: SheetOver.under,
              frames: 4,
              late: 0,
            ),
          ]);
        },
      );
    },
  );
}
